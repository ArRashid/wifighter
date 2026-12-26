class_name MovesPanel
extends Dialog
## How to fight: the buttons, and the moves of each fighter.

const KEYS: Dictionary[int, String] = {
	Move.Id.SPECIAL: "Special",
	Move.Id.SPECIAL_FORWARD: "Forward + Special",
	Move.Id.SPECIAL_DOWN: "Down + Special",
	Move.Id.SPECIAL_BACK: "Back + Special",
	Move.Id.SPECIAL_CROWD: "Back + Special, Hate full",
	Move.Id.SUPER: "Super",
}
const NOTES: Dictionary[StringName, Dictionary] = {
	Fighters.MODI: {
		Move.Id.SPECIAL: "Throws a wave of sound across the studio.",
		Move.Id.SPECIAL_FORWARD: "Runs in and hugs. Cannot be blocked.",
		Move.Id.SPECIAL_DOWN: "Takes blows without stopping, then strikes.",
		Move.Id.SPECIAL_BACK: "Reporters and flashing cameras hold the opponent.",
		Move.Id.SPECIAL_CROWD: "A blindfolded fan crowd storms the studio.",
		Move.Id.SUPER: "The plane lands on the opponent. Watch the red mark.",
	},
	Fighters.GANDHI: {
		Move.Id.SPECIAL: "Throws salt along the floor.",
		Move.Id.SPECIAL_FORWARD: "Long, low sweep with the lathi.",
		Move.Id.SPECIAL_DOWN: "Catches a hit and answers it. Sends shots back.",
		Move.Id.SUPER: "The whole march runs over the opponent.",
	},
	Fighters.RAHUL: {
		Move.Id.SPECIAL: "Throws a potato that turns to gold.",
		Move.Id.SPECIAL_FORWARD: "Runs across the studio, shoulder first.",
		Move.Id.SPECIAL_DOWN: "Shoots up. Best against jumps.",
		Move.Id.SUPER: "Potatoes go in, gold comes out. Fast.",
	},
	Fighters.KEJRIWAL: {
		Move.Id.SPECIAL: "A slow cloud of cough fills the way.",
		Move.Id.SPECIAL_FORWARD: "Long, low sweep with the broom.",
		Move.Id.SPECIAL_DOWN: "Sits down, takes five hits, then jumps up.",
		Move.Id.SUPER: "Free electricity for the opponent.",
	},
	Fighters.MAMATA: {
		Move.Id.SPECIAL: "Kicks a football across the studio.",
		Move.Id.SPECIAL_FORWARD: "Rides in on her scooter.",
		Move.Id.SPECIAL_DOWN: "Her hand stops a hit, then pushes.",
		Move.Id.SUPER: "The game is on: a giant football.",
	},
}
const BASICS: Array[Array] = [
	["Block", "Hold Block: stops everything but a grab. Press it just before the hit: perfect block, you hit back first."],
	["Combo", "Punch, Punch, Kick, Kick, Special, Super."],
	["Air combo", "Punch, Punch, Punch, hold up, Punch, Kick."],
	["Dash", "Dash button, or push the stick twice. Then Punch, Kick or jump."],
	["Grab", "Beats blocking. Press Grab to break free."],
	["Small bars", "Each opens one power. Full: ready. After use it turns grey and the power is locked until it is full again."],
	["Super", "Opens when all three bars are full or grey. It empties all of them."],
]
## What fills a bar.
const FILLS: Dictionary[PowerBar.Source, String] = {
	PowerBar.Source.HIT: "land hits",
	PowerBar.Source.HURT: "get attacked again and again",
	PowerBar.Source.PRESSURE: "attack without a pause",
	PowerBar.Source.BLOCK: "block",
	PowerBar.Source.PUNISH: "hit back right after a block",
	PowerBar.Source.RUN: "run and dash forward",
	PowerBar.Source.COMBO: "land combos",
	PowerBar.Source.TIME: "wait, it fills by itself",
	PowerBar.Source.LOW: "land kicks and low hits",
	PowerBar.Source.KICK: "land kicks",
	PowerBar.Source.CHARGE: "dash and attack",
}

var _list: GridContainer = GridContainer.new()


func _init(first: StringName = Fighters.MODI) -> void:
	super("Moves", 940.0, UiTheme.BLUE)
	var tabs: HBoxContainer = UiTheme.row()
	content.add_child(tabs)
	var names: Array = Fighters.ALL.map(func(id: StringName) -> String: return Fighters.get_def(id).title) + ["Basics"]
	SettingsPanel.add_group(tabs, names, Fighters.ALL.find(first), _show_tab)
	_list.columns = 3
	_list.add_theme_constant_override("h_separation", 26)
	_list.add_theme_constant_override("v_separation", 10)
	_list.custom_minimum_size.y = 230
	content.add_child(_list)
	content.add_child(UiTheme.button("Done", close, true))
	_show_tab(Fighters.ALL.find(first))


func _show_tab(at: int) -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if at >= Fighters.ALL.size():
		for basic: Array in BASICS:
			_add_line(basic[0], "", basic[1])
		return
	var id: StringName = Fighters.ALL[at]
	for move: int in KEYS:
		if not Fighters.get_def(id).moves.has(move):
			continue
		var note: String = NOTES[id][move]
		var bar: int = Fighters.get_def(id).bar_of(move)
		if bar >= 0:
			note += " %s bar: %s." % [Fighters.get_def(id).bars[bar].title, FILLS[Fighters.get_def(id).bars[bar].source]]
		_add_line(Fighters.get_def(id).moves[move].title, KEYS[move], note)


func _add_line(title: String, keys: String, note: String) -> void:
	_list.add_child(UiTheme.label(title, 30, UiTheme.YELLOW))
	_list.add_child(UiTheme.label(keys, 26, UiTheme.BLUE))
	var words: Label = UiTheme.text(note, 21)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	_list.add_child(words)
