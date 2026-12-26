class_name Menu
extends Control
## First screen. Shows one page at a time over the living studio: start, home, choice of fighters.

const SCENE: String = "res://ui/menu.tscn"
const FIGHT: String = "res://match/fight.tscn"

## Said when a fighter is chosen, in his own voice.
const GREETINGS: Dictionary[StringName, Array] = {
	Fighters.MODI: [&"modi/bhaiyon_behnon", &"modi/sab_changa"],
	Fighters.GANDHI: [&"gandhi/satya_ki_raah", &"gandhi/daro_mat"],
	Fighters.RAHUL: [&"rahul/namaskar", &"rahul/daro_mat"],
	Fighters.KEJRIWAL: [&"kejriwal/gazab", &"kejriwal/karo_na_bhai"],
	Fighters.MAMATA: [&"mamata/khela_hobe_2", &"mamata/street_fighter"],
}
const MUSIC_VOLUME: float = -13.0

## The title is shown once per start of the app; later the menu opens at once.
static var _started: bool = false
## Set before opening the menu to land at the choice of fighters for the same mode.
static var open_choice: bool = false

var stage: MenuStage = MenuStage.new()
var page: MenuPage
var dialog: Dialog

var _frame: SafeFrame = SafeFrame.new()
var _voice: AudioStreamPlayer = AudioStreamPlayer.new()
var _music: AudioStreamPlayer = AudioStreamPlayer.new()
var _greeted: int = 0
var _shade: TextureRect = TextureRect.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	PlaySettings.load_once()
	MatchSetup.lesson = false
	add_child(stage)
	_voice.bus = SoundSettings.bus(SoundSettings.VOICE)
	_voice.volume_db = Voices.VOICE_VOLUME
	add_child(_voice)
	_music.bus = SoundSettings.bus(SoundSettings.MUSIC)
	_music.stream = load(Voices.MUSIC)
	(_music.stream as AudioStreamOggVorbis).loop = true
	_music.volume_db = MUSIC_VOLUME
	add_child(_music)
	_music.play()
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_shade)
	add_child(_frame)
	if open_choice:
		open_choice = false
		show_page(MenuSelect.new())
	elif _started or DisplayServer.get_name() == "headless":
		show_home()
	else:
		show_page(MenuTitle.new())
	_started = true


func show_page(next: MenuPage) -> void:
	if page != null:
		page.queue_free()
	page = next
	page.menu = self
	_shade.texture = page.shade()
	stage.aside = page.aside
	stage.low = page.low
	_frame.add_child(page)


func show_home() -> void:
	show_page(MenuHome.new())
	if not PlaySettings.disclaimer_read and PlaySettings.remember and dialog == null:
		open_dialog(DisclaimerPanel.new())


func choose_fighters(mode: MatchSetup.Mode) -> void:
	MatchSetup.mode = mode
	show_page(MenuSelect.new())


## Another choice stops the greeting before it; the two lines take turns.
func greet(id: StringName) -> void:
	_greeted += 1
	_voice.stream = Voices.stream_of(GREETINGS[id][_greeted % 2])
	_voice.play()


func open_dialog(next: Dialog) -> void:
	dialog = next
	dialog.closed.connect(func() -> void:
		dialog = null
		page.focus_first())
	add_child(dialog)


func open_update() -> void:
	if dialog != null:
		dialog.close()
	open_dialog(UpdatePanel.new(Updater.shared(get_tree())))


func open_training() -> void:
	open_dialog(TrainingPanel.new(start_lesson, func() -> void:
		dialog.close()
		choose_fighters(MatchSetup.Mode.PRACTICE)))


func start_lesson() -> void:
	MatchSetup.mode = MatchSetup.Mode.PRACTICE
	MatchSetup.lesson = true
	ScreenWipe.to(FIGHT)


func open_friends() -> void:
	ScreenWipe.to(FriendScreen.SCENE)


func fight() -> void:
	match MatchSetup.mode:
		MatchSetup.Mode.PRACTICE:
			ScreenWipe.to(FIGHT)
		MatchSetup.Mode.COMPUTER:
			VersusCard.open(FIGHT, ["You", "Rival"], "Level: " + Computer.NAMES[MatchSetup.level])
		_:
			VersusCard.open(FIGHT, ["Player 1", "Player 2"], "Best of 3")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _input(event: InputEvent) -> void:
	if dialog == null and page is not MenuTitle:
		PadFocus.wake(event, page, page.focus_first)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _go_back() -> void:
	if dialog != null:
		dialog.go_back()
	else:
		page.back()
