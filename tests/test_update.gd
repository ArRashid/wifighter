extends TestCase
## The updater: which releases it accepts, which it offers, and that it notices damaged files.

const HASH: String = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" # Of "abc".


func _updater() -> Updater:
	PlaySettings.remember = false
	return Updater.shared(tree)


func after_each() -> void:
	if tree.current_scene != null:
		tree.current_scene.queue_free()
		tree.current_scene = null
	await tree.process_frame


func _answer(version: String = "9.1.0", change: Dictionary = {}, file_change: Dictionary = {}) -> String:
	var file: Dictionary = {"name": "WiFighter-%s.apk" % version, "size": 3, "digest": "sha256:" + HASH,
			"browser_download_url": "https://github.com/%s/releases/download/v%s/WiFighter-%s.apk"
			% [ReleaseInfo.REPOSITORY, version, version]}
	file.merge(file_change, true)
	var data: Dictionary = {"tag_name": "v" + version, "draft": false, "prerelease": false, "body": "News",
			"assets": [{"name": "notes.txt"}, file]}
	data.merge(change, true)
	return JSON.stringify(data)


func test_reads_a_release() -> void:
	var info: ReleaseInfo = ReleaseInfo.parse(_answer())
	equal(info.version, "9.1.0", "version")
	equal(info.size, 3, "size")
	equal(info.sha256, HASH, "fingerprint")


func test_refuses_anything_else() -> void:
	for text: String in ["", "[]", "{}", "null", "<html>", _answer("9.1"), _answer("x.y.z"), _answer("9.1.0", {"prerelease": true}),
			_answer("9.1.0", {"draft": true}), _answer("9.1.0", {"assets": []}), _answer("9.1.0", {"assets": 5}),
			_answer("9.1.0", {}, {"browser_download_url": "https://example.com/WiFighter-9.1.0.apk"}),
			_answer("9.1.0", {}, {"browser_download_url": "http://github.com/x"}), _answer("9.1.0", {}, {"digest": null}),
			_answer("9.1.0", {}, {"digest": "sha256:12"}), _answer("9.1.0", {}, {"size": 0}),
			_answer("9.1.0", {}, {"size": 99999999999}), _answer("9.1.0", {}, {"name": "other.apk"})]:
		check(ReleaseInfo.parse(text) == null, "refuses " + text.left(200))


## The version with recordings: a number, and a folder to open.
func test_number_and_folder() -> void:
	for text: String in ["", "[]", "{}", "<html>", '{"version": "9.1"}', '{"version": 9}']:
		check(ReleaseInfo.parse_number(text) == null, "refuses " + text)
	var updater: Updater = _updater()
	Updater.by_folder = {"check": "https://example.com", "folder": "https://example.com"}
	check(Updater.is_offered(), "offered")
	updater.take_answer(200, '{"version": "%s"}' % Updater.own_version())
	equal(updater.state, Updater.State.CURRENT, "same version")
	updater.take_answer(200, '{"version": "9.1.0", "notes": "News"}')
	equal(updater.state, Updater.State.AVAILABLE, "newer")
	var panel: UpdatePanel = UpdatePanel.new(updater)
	tree.root.add_child(panel)
	check(panel._main.text == "Open folder" and panel._status.text.contains("9.1.0") and panel._notes.text == "News", "says it")
	panel.free()
	Updater.by_folder = {}
	updater.take_answer(404, "")


func test_compares_versions_as_numbers() -> void:
	var info: ReleaseInfo = ReleaseInfo.new()
	for row: Array in [["0.12.1", "0.12.0", true], ["0.12.0", "0.12.0", false], ["0.9.9", "0.12.0", false],
			["1.0.0", "0.99.99", true], ["0.12.10", "0.12.9", true], ["1.0.0", "", false]]:
		info.version = row[0]
		equal(info.is_newer_than(row[1]), row[2], "%s after %s" % [row[0], row[1]])


func test_offers_only_newer_versions() -> void:
	var updater: Updater = _updater()
	updater.take_answer(200, _answer(Updater.own_version()))
	equal(updater.state, Updater.State.CURRENT, "same version")
	updater.take_answer(404, "")
	equal(updater.state, Updater.State.CURRENT, "no release yet")
	updater.take_answer(200, _answer())
	equal(updater.state, Updater.State.AVAILABLE, "newer version")
	tree.change_scene_to_file(Menu.SCENE)
	await until(func() -> bool: return tree.current_scene is Menu and tree.current_scene.is_node_ready(), "menu opens")
	var menu: Menu = tree.current_scene
	menu.show_home()
	var home: MenuHome = menu.page
	check(home._update.visible and home._update.text.contains("9.1.0"), "home shows it")
	menu.open_dialog(SettingsPanel.new(menu.open_update))
	menu.open_update()
	check(menu.dialog is UpdatePanel, "the panel takes the place of the settings")
	var panel: UpdatePanel = menu.dialog
	check(panel._status.text.contains("9.1.0") and panel._notes.text == "News", "tells what is new")
	equal(panel._main.text, "Download", "button")
	panel.close()
	check(menu.dialog == null, "closed")
	updater.take_answer(200, _answer(Updater.own_version()))
	check(not home._update.visible, "hidden when nothing is new")
	updater.take_answer(200, _answer())
	updater.install()
	equal(updater.state, Updater.State.AVAILABLE, "nothing to install yet")


func test_notices_a_damaged_file() -> void:
	var updater: Updater = _updater()
	updater.take_answer(200, _answer())
	DirAccess.make_dir_recursive_absolute(Updater.FOLDER)
	for text: String in ["abc", "abd", "abcd"]:
		FileAccess.open(Updater.FILE, FileAccess.WRITE).store_string(text)
		await updater.test_file()
		equal(updater.state, Updater.State.READY if text == "abc" else Updater.State.FAILED, text)
		equal(FileAccess.file_exists(Updater.FILE), text == "abc", "keeps only a good file")


## The public version updates itself; the private one with recordings must never offer to
## replace itself, and never becomes public.
func test_export_presets() -> void:
	var presets: ConfigFile = ConfigFile.new()
	equal(presets.load("res://export_presets.cfg"), OK, "presets")
	for row: Array in [["preset.0", "Private", false], ["preset.1", "GitHub", true]]:
		equal(presets.get_value(row[0], "name"), row[1], "order")
		equal(str(presets.get_value(row[0], "custom_features", "")).contains("updater"), row[2], row[1] + " updater")
		equal(str(presets.get_value(row[0], "exclude_filter")).contains("assets/audio/memes/*"), row[2], row[1] + " leaves out recordings")
		var options: String = row[0] + ".options"
		equal(str(presets.get_value(options, "permissions/custom_permissions", "")).contains("REQUEST_INSTALL_PACKAGES"),
				row[2], row[1] + " permission")
		equal(presets.get_value(options, "version/name"), Updater.own_version(), row[1] + " version")
		equal(presets.get_value(options, "version/code"), presets.get_value("preset.0.options", "version/code"), "same code")
	check(not Updater.is_offered(), "off without the feature")
