class_name Updater
extends Node
## Finds the newest release on GitHub, downloads it when the player asks, checks it and hands it
## to Android. Android asks the player once more, and only takes an app signed with the same key.
## Only in builds with the feature "updater". The version with recordings cannot do that, because
## they are not public: it only reads the newest version number and opens the folder with the app.

signal changed

enum State { IDLE, CHECKING, CURRENT, AVAILABLE, DOWNLOADING, TESTING, READY, FAILED }

const FOLDER: String = "user://update"
const FILE: String = FOLDER + "/wifighter.apk"
## {"check": address of {"version", "notes"}, "folder": page with the app}; only lies beside the recordings.
const FOLDER_FILE: String = "res://assets/audio/memes/game/updates.json"
const DAY: int = 24 * 60 * 60
const CHUNK: int = 4 * 1024 * 1024
## Fixed Android value: the installer may read the file.
const GRANT_READ: int = 1
const NAME: String = "User-Agent: WiFighter"

var state: State = State.IDLE
var release: ReleaseInfo
## What went wrong, in words for the player.
var problem: String = ""

## For pictures and tries on a PC.
static var pretend: bool = false

static var _shared: Updater
## What FOLDER_FILE says; empty in the public version.
static var by_folder: Dictionary = _read_folder()

var _by_hand: bool = false
var _question: HTTPRequest = HTTPRequest.new()
var _download: HTTPRequest


## One for the whole game, so that a download goes on in every menu and fight.
static func shared(tree: SceneTree) -> Updater:
	if _shared == null:
		_shared = Updater.new()
		tree.root.add_child.call_deferred(_shared) # The root is busy while a scene opens.
	return _shared


static func is_offered() -> bool:
	return pretend or OS.has_feature("updater") or not by_folder.is_empty()


static func _read_folder() -> Dictionary:
	if not OS.has_feature("android") or not FileAccess.file_exists(FOLDER_FILE):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER_FILE))
	return data if data is Dictionary and data.has_all(["check", "folder"]) else {}


static func own_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


func _ready() -> void:
	_question.timeout = 15.0
	_question.body_size_limit = 1024 * 1024
	_question.request_completed.connect(_on_answer)
	add_child(_question)
	_remove_file() # From an update that is installed by now.


## Once a day, if the player wants it.
func check_if_due() -> void:
	var now: int = int(Time.get_unix_time_from_system())
	if is_offered() and PlaySettings.look_for_updates and state == State.IDLE \
			and absi(now - PlaySettings.last_update_check) > DAY:
		check(false)


## By hand also tells about problems. Without internet the game stays quiet otherwise.
func check(by_hand: bool) -> void:
	if state in [State.CHECKING, State.DOWNLOADING, State.TESTING]:
		return
	_by_hand = by_hand
	_set_state(State.CHECKING)
	if _question.request(by_folder.get("check", ReleaseInfo.api_address()), [NAME, "Accept: application/vnd.github+json"]) != OK:
		_fail("GitHub cannot be reached.")


func _on_answer(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_fail("GitHub cannot be reached. Is this phone online?")
		return
	take_answer(code, body.get_string_from_utf8())


func take_answer(code: int, text: String) -> void:
	if code == 403 or code == 429:
		_fail("GitHub is busy. Try again in an hour.")
		return
	if code != 200 and code != 404: # 404: nothing was released yet.
		_fail("GitHub gave no useful answer (%d)." % code)
		return
	PlaySettings.last_update_check = int(Time.get_unix_time_from_system())
	PlaySettings.save()
	release = null
	if code == 200:
		release = ReleaseInfo.parse_number(text) if by_folder else ReleaseInfo.parse(text)
	_set_state(State.AVAILABLE if release and release.is_newer_than(own_version()) else State.CURRENT)


func download() -> void:
	if state != State.AVAILABLE and (state != State.FAILED or release == null):
		return
	if by_folder:
		if OS.shell_open(str(by_folder["folder"])) != OK:
			_fail("The folder could not be opened.")
		return
	_remove_file()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_download = HTTPRequest.new()
	_download.use_threads = true
	_download.download_file = FILE
	_download.body_size_limit = release.size
	_download.request_completed.connect(_on_downloaded)
	add_child(_download)
	_set_state(State.DOWNLOADING)
	if _download.request(release.url, [NAME]) != OK:
		_end_download()
		_fail("The download did not start.")


## From 0 to 1.
func progress() -> float:
	return clampf(float(_download.get_downloaded_bytes()) / release.size, 0.0, 1.0) if _download else 0.0


func cancel() -> void:
	if state == State.DOWNLOADING:
		_download.cancel_request()
		_end_download()
		_remove_file()
		_set_state(State.AVAILABLE)


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_end_download()
	if result == HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN or result == HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
		_fail("There is not enough free space on this phone.")
	elif result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("The download stopped. Try again.")
	else:
		test_file()


## Compares the file with the fingerprint on GitHub, a piece per frame so the menu keeps moving.
func test_file() -> void:
	_set_state(State.TESTING)
	var file: FileAccess = FileAccess.open(FILE, FileAccess.READ)
	var hashing: HashingContext = HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	while file and file.get_position() < file.get_length():
		hashing.update(file.get_buffer(CHUNK))
		await get_tree().process_frame
	var good: bool = file != null and file.get_length() == release.size and hashing.finish().hex_encode() == release.sha256
	file = null # Closed, so that it can be deleted.
	if not good:
		_remove_file()
		_fail("The file arrived damaged. Try again.")
		return
	_set_state(State.READY)


## Android takes over from here.
func install() -> void:
	if state != State.READY:
		return
	problem = _open_file(ProjectSettings.globalize_path(FILE))
	changed.emit()


## Returns an error text, or nothing.
static func _open_file(path: String) -> String:
	if not OS.has_feature("android"):
		OS.shell_show_in_file_manager(path)
		return ""
	const PROBLEM: String = "Android could not open the file."
	var runtime: Object = Engine.get_singleton("AndroidRuntime")
	var file_class: Variant = JavaClassWrapper.wrap("java.io.File")
	var provider: Variant = JavaClassWrapper.wrap("androidx.core.content.FileProvider")
	if runtime == null or runtime.getActivity() == null or file_class == null or provider == null:
		return PROBLEM
	var activity: Variant = runtime.getActivity()
	# Godot's export template declares this provider for the app's own files.
	var uri: Variant = provider.getUriForFile(activity, str(activity.getPackageName()) + ".fileprovider", file_class.File(path))
	if JavaClassWrapper.get_exception() or uri == null:
		return PROBLEM
	var intent: Variant = JavaClassWrapper.wrap("android.content.Intent").Intent("android.intent.action.VIEW")
	intent.setDataAndType(uri, "application/vnd.android.package-archive")
	intent.addFlags(GRANT_READ)
	activity.startActivity(intent)
	return PROBLEM if JavaClassWrapper.get_exception() else ""


func _fail(text: String) -> void:
	problem = text
	_set_state(State.FAILED if _by_hand or release else State.IDLE)


func _set_state(new_state: State) -> void:
	state = new_state
	if state != State.FAILED:
		problem = ""
	changed.emit()


func _end_download() -> void:
	if _download:
		_download.queue_free()
		_download = null


func _remove_file() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
