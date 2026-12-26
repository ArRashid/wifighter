class_name MenuSelect
extends MenuPage
## Both fighters, the level of the rival, and the button that starts the fight.

const TITLES: Dictionary[MatchSetup.Mode, String] = {
	MatchSetup.Mode.COMPUTER: "Solo",
	MatchSetup.Mode.PRACTICE: "Free Practice",
	MatchSetup.Mode.TWO_PLAYERS: "Two Players",
}

var _cards: Array[FighterCard] = []
var _fight: GameButton


func _init() -> void:
	super()
	aside = 0.0
	low = 0.5


func _ready() -> void:
	var top: HBoxContainer = UiTheme.row(24)
	top.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	add_child(top)
	var leave: GameButton = UiTheme.button("Back", back)
	leave.custom_minimum_size = Vector2(130, 54)
	leave.font_size = 28
	top.add_child(leave)
	top.add_child(UiTheme.label(TITLES[MatchSetup.mode].to_upper(), 46, UiTheme.YELLOW))
	for i: int in 2:
		var card: FighterCard = FighterCard.new(_role(i), i == 1)
		card.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE if i == 0 else PRESET_RIGHT_WIDE)
		card.offset_top = 78
		card.offset_right = 344 if i == 0 else 0
		card.offset_left = 0 if i == 0 else -344
		card.grow_horizontal = GROW_DIRECTION_END if i == 0 else GROW_DIRECTION_BEGIN
		card.picked.connect(_pick.bind(i))
		add_child(card)
		card.show_fighter(MatchSetup.fighters[i])
		_cards.append(card)
	var middle: VBoxContainer = UiTheme.column(14)
	middle.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	middle.grow_vertical = GROW_DIRECTION_BEGIN
	middle.offset_left = 384
	middle.offset_right = -384
	add_child(middle)
	if MatchSetup.mode == MatchSetup.Mode.COMPUTER:
		var levels: HBoxContainer = UiTheme.row(10)
		middle.add_child(levels)
		SettingsPanel.add_group(levels, Computer.NAMES,
				MatchSetup.level, func(at: int) -> void: MatchSetup.level = at as Computer.Level, 30)
	_fight = UiTheme.button("Start practice" if MatchSetup.mode == MatchSetup.Mode.PRACTICE else "Fight!", menu.fight, true)
	_fight.custom_minimum_size.y = 84
	_fight.font_size = 52
	middle.add_child(_fight)
	UiTheme.enter([_cards[0]], Vector2(-360, 0), 0.05)
	UiTheme.enter([_cards[1]], Vector2(360, 0), 0.05)
	UiTheme.enter(middle.get_children(), Vector2(0, 160), 0.15)
	focus_first()


func _role(i: int) -> String:
	if MatchSetup.mode == MatchSetup.Mode.TWO_PLAYERS:
		return "Player %d" % (i + 1)
	return "You" if i == 0 else "Rival"


func _pick(id: StringName, i: int) -> void:
	MatchSetup.fighters[i] = id
	_cards[i].show_fighter(id)
	menu.stage.show_fighters(MatchSetup.fighters)
	menu.stage.pose(i)
	menu.greet(id)


func shade() -> Texture2D:
	return fade(Vector2(0, 0), Vector2(1, 0), [Color(UiTheme.NIGHT, 0.92), Color(UiTheme.NIGHT, 0.12), Color(UiTheme.NIGHT, 0.12), Color(UiTheme.NIGHT, 0.92)])


func focus_first() -> void:
	if PadFocus.is_wanted():
		_fight.grab_focus()


func back() -> void:
	UiSound.play(&"back")
	menu.show_home()
