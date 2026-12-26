class_name Lesson
extends Control
## Learn to Fight: one thing at a time, against an opponent who does exactly what is needed.

signal done

## [title, what to do, how often, what the opponent does]
const STEPS: Array[Array] = [
	["Move", "Push the stick LEFT and RIGHT.", 2, Dummy.Task.STAND],
	["Punch", "Come close and press PUNCH three times quickly.", 3, Dummy.Task.STAND],
	["Block", "The rival attacks! Hold BLOCK. It stops all but grabs.", 3, Dummy.Task.FIGHTER],
	["Grab", "The rival blocks everything. A GRAB beats a block!", 1, Dummy.Task.GUARD],
	["Escape", "The rival grabs you! Press GRAB at once.", 1, Dummy.Task.GRABBER],
	["First power", "Your %s bar is full. Press SPECIAL!", 1, Dummy.Task.STAND],
	["Second power", "Used bars turn grey. Now %s: hold DOWN, press SPECIAL!", 1, Dummy.Task.STAND],
	["Super", "All three bars are full or grey. Press SUPER!", 1, Dummy.Task.STAND],
]

## Step -> the move whose bar it is about.
const OPENS: Dictionary[int, Move.Id] = {5: Move.Id.SPECIAL, 6: Move.Id.SPECIAL_DOWN}

const NAMES: Dictionary[String, int] = {
	"PUNCH": FightInput.PUNCH, "BLOCK": FightInput.BLOCK, "GRAB": FightInput.GRAB, "SPECIAL": FightInput.SPECIAL, "SUPER": FightInput.SUPER,
}

var sim: FightSim
var dummy: Dummy

var _at: int = -1
var _words: String = ""
var _count: int = 0
var _seen: Dictionary[int, bool] = {}
var _wait: float = 0.0
var _clock: float = 0.0
var _good: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_next()


func skip() -> void:
	_next()


## Button that helps now, for the touch pad.
func wanted() -> int:
	if _wait > 0.0 or _at >= STEPS.size():
		return 0
	return [0, FightInput.PUNCH, FightInput.BLOCK, FightInput.GRAB, FightInput.GRAB, FightInput.SPECIAL, FightInput.SPECIAL, FightInput.SUPER][_at]


## Without a touch screen it also says which key or gamepad button that is.
static func with_keys(words: String) -> String:
	if DisplayServer.is_touchscreen_available():
		return words
	var pads: Array[int] = Input.get_connected_joypads()
	for name_: String in NAMES:
		var on: String = ""
		if pads.is_empty():
			on = OS.get_keycode_string(PlayerKeys.FIRST.find_key(NAMES[name_]))
		elif PlaySettings.pad.find_key(NAMES[name_]) != null:
			on = PlayerKeys.pad_name(PlaySettings.pad.find_key(NAMES[name_]), pads[0])
		if on != "":
			words = words.replace(name_, "%s (%s)" % [name_, on])
	return words


func _next() -> void:
	_at += 1
	_count = 0
	_wait = 0.0
	_seen.clear()
	if _at >= STEPS.size():
		dummy.task = Dummy.Task.STAND
		done.emit()
		return
	dummy.task = STEPS[_at][3] as Dummy.Task
	_good = 0.0
	_words = STEPS[_at][1]
	if OPENS.has(_at):
		_words = _words % sim.defs[0].bars[sim.defs[0].bar_of(OPENS[_at])].title
	_words = with_keys(_words)


## The bar that is needed now is always full, also after a wrong try.
func _fill_bar() -> void:
	if sim.fighters[0].act == FighterState.Act.MOVE:
		return
	if OPENS.has(_at):
		sim.fighters[0].set_bar(sim.defs[0].bar_of(OPENS[_at]), FightSim.BAR_FULL)
	elif _at == 7 and not sim.super_ready(0):
		sim.fill_bars(0)


## Call after every step of the fight.
func watch(input: int) -> void:
	if _at >= STEPS.size() or _wait > 0.0:
		return
	_fill_bar()
	if _at == 0:
		for way: int in [FightInput.LEFT, FightInput.RIGHT]:
			if input & way:
				_once(way)
	for event: Array in sim.events:
		var who: int = event[1]
		match event[0]:
			FightSim.Event.HIT:
				if _at == 1 and who == 0 and event[6] in [Move.Id.PUNCH, Move.Id.PUNCH_2, Move.Id.PUNCH_3, Move.Id.LOW_PUNCH]:
					_step()
			FightSim.Event.BLOCK:
				if _at == 2 and who == 1:
					_step()
			FightSim.Event.THROW:
				if _at == 3 and who == 0:
					_step()
			FightSim.Event.ESCAPE:
				if _at == 4:
					_step()
			FightSim.Event.POWER:
				if who == 0 and OPENS.get(_at, Move.Id.NONE) == event[2]:
					_step()
			FightSim.Event.SUPER:
				if _at == 7 and who == 0:
					_step()


func _once(what: int) -> void:
	if not _seen.has(what):
		_seen[what] = true
		_step()


func _step() -> void:
	_count += 1
	_good = 1.0
	if _count >= STEPS[_at][2]:
		_wait = 2.6 if _at == 7 else 1.1
		UiSound.play(&"confirm")


func _process(delta: float) -> void:
	_clock += delta
	_good = maxf(0.0, _good - delta * 1.6)
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_next()
	queue_redraw()


func _draw() -> void:
	if _at < 0 or _at >= STEPS.size():
		return
	var step: Array = STEPS[_at]
	var wide: float = 860.0
	var box: Rect2 = Rect2((size.x - wide) / 2.0, 158, wide, 96)
	draw_rect(box, Color(UiTheme.NIGHT, 0.86))
	draw_rect(Rect2(box.position, Vector2(wide, 4)), UiTheme.YELLOW)
	var font: Font = UiTheme.heading()
	draw_string(font, box.position + Vector2(22, 40), "%d/%d   %s" % [_at + 1, STEPS.size(), (step[0] as String).to_upper()], HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UiTheme.YELLOW)
	var words: String = "SHABASH!" if _wait > 0.0 else _words
	draw_string(font, box.position + Vector2(22, 78), words, HORIZONTAL_ALIGNMENT_LEFT, wide - 40.0, 30, Color.WHITE.lerp(UiTheme.YELLOW, _good))
	for k: int in step[2]:
		UiTheme.draw_star(self, box.position + Vector2(wide - 28.0 - (step[2] - 1 - k) * 34.0, 30), 14.0, UiTheme.YELLOW if k < _count else Color("2b3564"))
