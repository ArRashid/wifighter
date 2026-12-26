class_name Hud
extends Control
## Bars, clock, comic words and the news ticker over the fight.

const BAR_TOP: float = 34.0
const FACE: float = 84.0
const BAR: float = 28.0
## The bars lean towards the clock.
const LEAN: float = 0.5
const COMBO_WORDS: Dictionary[int, String] = {3: "BADHIYA!", 5: "ZABARDAST!", 7: "GAZAB!"}
const LIGHT_WORDS: Array[String] = ["THAP!", "TUK!", "PAT!"]
const KICK_WORDS: Array[String] = ["DHISHUM!", "THAPP!", "PHATAAK!"]
const HEAVY_WORDS: Array[String] = ["DHAAM!", "BHADAAM!", "DHADAAM!"]
const LOW_HEALTH: int = 250
const LAST_SECONDS: int = 10
## How a word over a fighter is drawn: PLAIN letters, a comic BURST, or a round SHIELD.
enum Look { PLAIN, BURST, SHIELD }
const NEWS_START: String = "MAHA-SANGRAM LIVE"
const NEWS: Dictionary[int, Array] = {
	FightSim.Event.THROW: ["%s ne utha ke patka!", "EXCLUSIVE: %s ka jhatka!"],
	FightSim.Event.SHOT: ["BREAKING: %s ka naya hamla!"],
	FightSim.Event.REFLECT: ["%s ne waapas bhej diya!"],
	FightSim.Event.COUNTER: ["%s ka charkha chal gaya!"],
	FightSim.Event.SUPER: ["SABSE BADI KHABAR: %s ka SUPER!"],
	FightSim.Event.ARMOR: ["%s ko kuch nahi hua!"],
	FightSim.Event.ESCAPE: ["%s bach nikle!"],
}

## When a blow does not stop him.
const ARMOR_WORDS: Dictionary[StringName, String] = {
	Fighters.MODI: "56 INCH!", Fighters.GANDHI: "AHIMSA!", Fighters.RAHUL: "NAHIN RUKUNGA!", Fighters.KEJRIWAL: "DHARNA!", Fighters.MAMATA: "CHOLBE NA!",
}
## Under the finisher when nobody speaks: at first, and later.
const FINISHER_LINES: Dictionary[StringName, Array] = {
	Fighters.MODI: ["\"Aaj raat barah baje se... yeh HEALTH BAR valid nahi rahega!\"", "\"Aaj raat barah baje se... yeh HEALTH BAR valid nahi rahega!\""],
	Fighters.GANDHI: ["Gandhi Ji ne ladne se mana kar diya...", "\"Maaf kar do Bapu! Ab kabhi nahi ladunga!\""],
	Fighters.RAHUL: ["Rahul Ji ne aankh maari...", "\"Khatam! Tata! Bye bye!\""],
	Fighters.KEJRIWAL: ["Kejriwal Ji ne muffler kas liya...", "\"Sab mile hue hain ji!\""],
	Fighters.MAMATA: ["Mamata Ji ne kavita shuru kar di...", "\"Hamba hamba! Ramba ramba!\""],
}

## Moves whose name is shown to both players when they come.
const POWERS: Array[int] = [Move.Id.SPECIAL, Move.Id.SPECIAL_FORWARD, Move.Id.SPECIAL_DOWN, Move.Id.SPECIAL_BACK, Move.Id.SPECIAL_CROWD]
## What to do against what comes: [big word, small word, colour]
const HELP: Dictionary[FightSim.Danger, Array] = {
	FightSim.Danger.BLOCK: ["BLOCK!", "hold Block", Color("38bdf8")],
	FightSim.Danger.GRAB: ["GRAB!", "press Grab or jump", Color("b07cff")],
	FightSim.Danger.RUN_GRAB: ["JUMP!", "this cannot be blocked", Color("ff7a1a")],
	FightSim.Danger.HELD: ["PRESS GRAB!", "to break free", Color("b07cff")],
}
const CALL_TIME: float = 1.3
## First, second and third bar of everybody.
const BAR_COLORS: Array[Color] = [Color("ff7a2a"), Color("38bdf8"), Color("c07cff")]

var sim: FightSim
var camera: Camera3D
var names: Array[String] = []
## Who plays a fighter, if that has to be said: "You", the friend's name, the level.
var tags: Array[String] = ["", ""]
## Fighters that people at this device play; only they get warnings.
var helped: Array[int] = []
## Warnings stay below this height; the lesson has its words above.
var help_top: float = 210.0

var _danger: Array[FightSim.Danger] = [FightSim.Danger.NONE, FightSim.Danger.NONE]
var _danger_time: Array[float] = [0.0, 0.0]
var _call: Array[String] = ["", ""]
var _call_time: Array[float] = [0.0, 0.0]
## The bar whose move was asked for too early, it shakes.
var _refused: Array[int] = [-1, -1]
var _refused_time: Array[float] = [0.0, 0.0]
## Since when each bar is full, INF while it is not: first fighter, then second.
var _full_since: Array[float] = [INF, INF, INF, INF, INF, INF]

## Bars follow the real value slowly, so the loss can be seen.
var _shown_health: Array[float] = [1000.0, 1000.0]
var _pops: Array[Dictionary] = []
var _combo: Array[int] = [0, 0]
var _combo_damage: Array[int] = [0, 0]
var _combo_time: Array[float] = [0.0, 0.0]
## Seconds since the number grew: it jumps a little each time.
var _combo_age: Array[float] = [9.0, 9.0]
## What a voice is saying: text, speaker, seconds left.
var _line: String = ""
var _line_who: int = 2
var _line_time: float = 0.0
## Height of the words during close-ups.
const LOW: float = 0.7
## Knows where the camera hole is.
var _frame: SafeFrame = SafeFrame.new()
var _banner: String = ""
var _banner_small: String = ""
var _banner_height: float = 0.27
var _banner_time: float = 0.0
var _banner_age: float = 0.0
var _news: String = NEWS_START
var _news_x: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_frame)
	for voices: Node in get_tree().get_nodes_in_group(&"voices"):
		(voices as Voices).said.connect(show_line)


## A subtitle under the fight.
func show_line(text: String, who: int, seconds: float) -> void:
	_line = text
	_line_who = who
	_line_time = seconds + 0.25


func _process(delta: float) -> void:
	_clock += delta
	_banner_time -= delta
	_banner_age += delta
	_line_time -= delta
	_news_x -= delta * 150.0
	for i: int in 2:
		_look_for_danger(i, delta)
		_call_time[i] -= delta
		_refused_time[i] -= delta
		_combo_time[i] -= delta
		_combo_age[i] += delta
		_shown_health[i] = move_toward(_shown_health[i], sim.fighters[i].health, delta * 420.0)
	for k: int in range(_pops.size() - 1, -1, -1):
		_pops[k]["age"] += delta
		if _pops[k]["age"] > 0.55:
			_pops.remove_at(k)
	queue_redraw()


func on_event(event: Array) -> void:
	var who: int = event[1]
	match event[0]:
		FightSim.Event.ROUND:
			_say("ROUND %d" % event[2], "", 1.1, LOW)
		FightSim.Event.FIGHT:
			_say("SHURU KARO!", "", 0.8)
		FightSim.Event.HIT:
			_count_combo(who, 1 - who)
			_pop_hit(1 - who, event[4], event[5] == 1)
		FightSim.Event.THROW:
			_count_combo(who, 1 - who)
			_pop("PATAK!", 1 - who, UiTheme.RED, 1.4)
		FightSim.Event.BLOCK:
			if event[4] == 1:
				_pop("PERFECT!", 1 - who, UiTheme.YELLOW, 1.2, Look.SHIELD)
			else:
				_pop("ROKA!", 1 - who, UiTheme.BLUE, 0.62, Look.SHIELD)
		FightSim.Event.SWING:
			if event[2] in POWERS:
				_call[who] = sim.defs[who].moves[event[2]].title.to_upper()
				_call_time[who] = CALL_TIME
		FightSim.Event.ARMOR:
			_pop(ARMOR_WORDS[sim.defs[who].id], who, UiTheme.YELLOW, 1.05, Look.SHIELD)
		FightSim.Event.COUNTER:
			_count_combo(who, 1 - who)
			_pop("PAKDA GAYA!", 1 - who, Color("8b3fe0"), 1.35)
		FightSim.Event.REFLECT:
			_pop("WAAPAS!", who, Color("8b3fe0"), 1.1, Look.SHIELD)
		FightSim.Event.LOCKED:
			_refused[who] = event[2]
			_refused_time[who] = 0.35
		FightSim.Event.ESCAPE:
			_pop("CHHOOT GAYE!", who, Color.WHITE, 1.25, Look.PLAIN)
		FightSim.Event.SUPER:
			_say(sim.defs[who].moves[event[2]].title.to_upper().trim_suffix("!") + "!", "", 1.0, LOW)
		FightSim.Event.KNOCK_OUT:
			_say("K.O.!", "Khel khatam!", 1.6)
		FightSim.Event.TIME_UP:
			_say("TIME UP!", "", 1.2)
		FightSim.Event.FINISH_HIM:
			_say("KHATAM KARO!", "Press SUPER for the finisher", 4.5)
		FightSim.Event.FINISHER:
			_say(sim.defs[who].finisher, "", 1.5, LOW)
		FightSim.Event.ROUND_WON:
			if who == 2:
				_say("DRAW", "", 1.6)
	if NEWS.has(event[0]):
		_tell_news((NEWS[event[0]].pick_random() as String) % names[who])


## A warning stays a moment, or nobody could read it.
func _look_for_danger(i: int, delta: float) -> void:
	_danger_time[i] -= delta
	if not PlaySettings.warnings or i not in helped or sim.phase != FightSim.Phase.FIGHT:
		_danger[i] = FightSim.Danger.NONE
		return
	var now: FightSim.Danger = sim.danger_for(i)
	if now != FightSim.Danger.NONE:
		_danger[i] = now
		_danger_time[i] = 0.22
	elif _danger_time[i] <= 0.0:
		_danger[i] = FightSim.Danger.NONE


## The button that beats what comes at fighter i now, or 0.
func answer(i: int) -> int:
	match _danger[i]:
		FightSim.Danger.BLOCK:
			return FightInput.BLOCK
		FightSim.Danger.GRAB, FightSim.Danger.HELD:
			return FightInput.GRAB
	return 0


## Close-ups of the camera show a face where the words usually are; LOW keeps it free.
func _say(text: String, small: String, seconds: float, height: float = 0.27) -> void:
	_banner = text
	_banner_height = height
	_banner_small = small
	_banner_time = seconds
	_banner_age = 0.0


func _tell_news(text: String) -> void:
	_news = text
	_news_x = 0.0


func _count_combo(from: int, to: int) -> void:
	_combo[from] = maxi(1, sim.fighters[to].combo)
	_combo_damage[from] = sim.fighters[to].combo_damage
	_combo_time[from] = 1.6
	_combo_age[from] = 0.0


## Ranks: 1 and 2 are punches, 3 kicks, 4 specials, 5 Supers; attacks in the air have 0.
func _pop_hit(at_player: int, rank: int, surprised: bool) -> void:
	if surprised:
		_pop("COUNTER!", at_player, UiTheme.RED, 1.3)
	elif rank in [1, 2]:
		_pop(LIGHT_WORDS.pick_random(), at_player, UiTheme.YELLOW, 0.9, Look.PLAIN)
	elif rank < 4:
		_pop(KICK_WORDS.pick_random(), at_player, UiTheme.ORANGE, 1.0)
	else:
		_pop(HEAVY_WORDS.pick_random(), at_player, UiTheme.RED, 1.4)


func _pop(text: String, at_player: int, color: Color, scale_: float, look: Look = Look.BURST) -> void:
	var fighter: FighterState = sim.fighters[at_player]
	# Behind the shoulder, so that faces and the blow itself stay visible.
	var away: float = 1.0 if fighter.x >= sim.fighters[1 - at_player].x else -1.0
	var at: Vector3 = Vector3(fighter.x / 1000.0 + away * randf_range(0.7, 0.85), fighter.y / 1000.0 + randf_range(1.45, 1.75), 0.0)
	_pops.append({text = text, at = at, color = color, scale = scale_, look = look, age = 0.0, turn = randf_range(-0.25, 0.25)})


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	for i: int in 2:
		_draw_danger(i)
	for pop: Dictionary in _pops:
		_draw_pop(pop)
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 150), Vector2(0, 150)],
			[Color(UiTheme.NIGHT, 0.6), Color(UiTheme.NIGHT, 0.6), Color(UiTheme.NIGHT, 0.0), Color(UiTheme.NIGHT, 0.0)])
	_draw_player(0)
	_draw_player(1)
	_draw_clock()
	for i: int in 2:
		_draw_call(i)
		_draw_guard(i)
		_draw_help(i)
	_draw_news()
	if sim.phase == FightSim.Phase.FINISHER:
		_draw_finisher()
	elif _line_time > 0.0:
		_draw_line()
	if _banner_time > 0.0:
		_draw_banner()


## The name of a power under the bars of who does it.
func _draw_call(i: int) -> void:
	if _call_time[i] <= 0.0:
		return
	var font: Font = UiTheme.heading()
	var come: float = clampf((CALL_TIME - _call_time[i]) / 0.12, 0.0, 1.0) * clampf(_call_time[i] / 0.2, 0.0, 1.0)
	var wide: float = font.get_string_size(_call[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	var from: float = _edge(i) + (come - 1.0) * 160.0
	var left: float = from if i == 0 else size.x - from - wide - 44.0
	UiTheme.slab(self, Rect2(left, 132, wide + 44.0, 44), Color(Portraits.COLORS[sim.defs[i].id].darkened(0.25), 0.92 * come))
	draw_string(font, Vector2(left + 26.0, 165), _call[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 1, 1, come))


## A shield in front of whoever holds Block, so both see that only a grab helps now.
func _draw_guard(i: int) -> void:
	var fighter: FighterState = sim.fighters[i]
	if fighter.act != FighterState.Act.GUARD and not (fighter.act == FighterState.Act.BLOCK and fighter.input & FightInput.BLOCK != 0):
		return
	var at: Vector2 = camera.unproject_position(Vector3((fighter.x + fighter.face * 420) / 1000.0, fighter.y / 1000.0 + 1.25, 0.0))
	var fresh: bool = fighter.guard_age > 0 and fighter.guard_age <= FightSim.PERFECT_TICKS
	UiTheme.draw_shield(self, at, 54.0, Color(UiTheme.YELLOW if fresh else UiTheme.BLUE, 0.7 if fresh else 0.5))


## Above the head of the one in danger: what to do.
func _draw_help(i: int) -> void:
	if _danger[i] == FightSim.Danger.NONE:
		return
	var fighter: FighterState = sim.fighters[i]
	var help: Array = HELP[_danger[i]]
	var at: Vector2 = camera.unproject_position(Vector3(fighter.x / 1000.0, fighter.y / 1000.0 + 2.05, 0.0))
	at = at.clamp(Vector2(130, help_top), Vector2(size.x - 130.0, size.y - 160.0))
	var guards: bool = _danger[i] == FightSim.Danger.BLOCK and fighter.input & FightInput.BLOCK != 0
	var beat: float = 1.0 if guards else 1.0 + 0.1 * sin(_clock * 22.0)
	draw_set_transform(at, 0.0, Vector2.ONE * beat)
	if guards:
		UiTheme.draw_shield(self, Vector2(0, -10), 38.0, Toon.INK)
		UiTheme.draw_shield(self, Vector2(0, -10), 31.0, Color.WHITE)
	else:
		UiTheme.slab(self, Rect2(-122, -34, 244, 92), help[2], 0.1)
		UiTheme.slab(self, Rect2(-118, -30, 236, 84), Color(UiTheme.NIGHT, 0.94), 0.1)
		UiTheme.draw_comic(self, help[0], Vector2(0, 16), 44, help[2])
		UiTheme.draw_comic(self, help[1], Vector2(0, 42), 22, Color.WHITE, UiTheme.heading())
	draw_set_transform(Vector2.ZERO)


func _draw_clock() -> void:
	var at: Vector2 = Vector2(size.x / 2.0, BAR_TOP + 20)
	var seconds: int = ceili(sim.time_left / float(FightSim.TICKS))
	var hurry: bool = seconds <= LAST_SECONDS and not sim.practice and sim.phase == FightSim.Phase.FIGHT
	# Swells at the start of each of the last seconds.
	var beat: float = maxf(0.0, fposmod(sim.time_left / float(FightSim.TICKS), 1.0) - 0.6) * 2.5 if hurry else 0.0
	var plate: PackedVector2Array = []
	for way: Vector2 in [Vector2(-52, -34), Vector2(52, -34), Vector2(34, 36), Vector2(-34, 36)]:
		plate.append(at + way * (1.0 + beat * 0.15))
	draw_colored_polygon(plate, UiTheme.RED if hurry else UiTheme.NIGHT)
	plate.append(plate[0])
	draw_polyline(plate, UiTheme.YELLOW, 3.0, true)
	UiTheme.draw_comic(self, "∞" if sim.practice else str(seconds), at + Vector2(0, 2), 58 + int(beat * 12.0), Color.WHITE, UiTheme.heading())


## A dark band with the word, which slams down and leaves to the side.
func _draw_banner() -> void:
	var at: Vector2 = Vector2(size.x / 2.0, size.y * _banner_height)
	var come: float = clampf(_banner_age / 0.14, 0.0, 1.0)
	var fade: float = clampf(_banner_time / 0.15, 0.0, 1.0)
	var half: float = 62.0 * come * fade
	UiTheme.slab(self, Rect2(-60, at.y - half, size.x + 80, half * 2.0), Color(UiTheme.NIGHT, 0.62))
	for side: float in [-1.0, 1.0]:
		UiTheme.slab(self, Rect2(-60, at.y + side * half - 3.0, (size.x + 80) * come, 6), UiTheme.RED)
	var grow: float = lerpf(2.4, 1.0, ease(come, 0.4)) + _banner_age * 0.02
	draw_set_transform(at + Vector2((1.0 - fade) * 300.0, 0), 0.0, Vector2.ONE * grow)
	UiTheme.draw_comic(self, _banner, Vector2.ZERO, 104, Color(UiTheme.YELLOW, come * fade))
	draw_set_transform(Vector2.ZERO)
	if _banner_small != "":
		UiTheme.draw_comic(self, _banner_small, at + Vector2(0, 92), 40, Color(1, 1, 1, fade), UiTheme.heading())


## Everything is laid out for the left side; the right one is its mirror picture.
func _draw_player(i: int) -> void:
	var fighter: FighterState = sim.fighters[i]
	var edge: float = _edge(i)
	var low: bool = fighter.health <= LOW_HEALTH
	var color: Color = Portraits.COLORS[sim.defs[i].id]
	# Face
	var face: Rect2 = Rect2(edge if i == 0 else size.x - edge - FACE, BAR_TOP - 10, FACE, FACE)
	draw_rect(face.grow(4), Toon.INK)
	draw_rect(face, color.darkened(0.3))
	var mirrored: Rect2 = Rect2(face.position, Vector2(-FACE, FACE)) # Flips in its place.
	draw_texture_rect(Portraits.of(sim.defs[i].id, Portraits.FACE), face if i == 0 else mirrored, false,
			Color.WHITE.lerp(Color(1, 0.4, 0.4), _pulse() if low and fighter.health > 0 else 0.0))
	draw_rect(face, UiTheme.RED if low else Color.WHITE, false, 3.0)
	# Health, empties away from the clock
	var from: float = edge + FACE + 8.0
	var width: float = size.x / 2.0 - 58.0 - from
	_draw_bar(i, from, BAR_TOP - 6, width, BAR, 1.0, Toon.INK, Toon.INK, 4.0)
	_draw_bar(i, from, BAR_TOP - 6, width, BAR, 1.0, Color("40101f"), Color("250a14"))
	_draw_bar(i, from, BAR_TOP - 6, width, BAR, _shown_health[i] / 1000.0, Color.WHITE, Color("ffd9d9"))
	var bright: Color = Color("ff5a4a").lerp(Color.WHITE, _pulse() * 0.5) if low else Color("ffe45c")
	_draw_bar(i, from, BAR_TOP - 6, width, BAR, fighter.health / 1000.0, bright, UiTheme.RED if low else Color("ff9d1a"))
	_draw_small_bars(i, from, width)
	# Name, who plays, danger
	var x_text: float = from + 4.0
	x_text = _write(i, names[i].to_upper(), x_text, 32, Color.WHITE) + 12.0
	if low and fighter.health > 0 and sim.phase == FightSim.Phase.FIGHT:
		_write(i, "KHATRA!", x_text, 28, UiTheme.RED.lerp(UiTheme.YELLOW, _pulse()))
	elif tags[i] != "":
		_write(i, tags[i], x_text, 26, UiTheme.BLUE)
	# Won rounds beside the clock
	for k: int in FightSim.ROUNDS_TO_WIN:
		var middle: Vector2 = Vector2(_side(i, from + width - 24.0 - k * 30.0), BAR_TOP + 40)
		for ring: Array in [[13.0, Toon.INK], [9.0, UiTheme.YELLOW if fighter.wins > k else Color("333c66")]]:
			var r: float = ring[0]
			draw_colored_polygon([middle + Vector2(0, -r), middle + Vector2(r, 0), middle + Vector2(0, r), middle + Vector2(-r, 0)], ring[1])
	if _combo_time[i] > 0.0 and _combo[i] >= 2:
		_draw_combo(i, edge)


## The three bars of the fighter below the health. Full: it shines and its move is ready. Grey: its move
## was used; it fills again over the grey.
func _draw_small_bars(i: int, from: float, width: float) -> void:
	var fighter: FighterState = sim.fighters[i]
	var wide: float = (width * 0.78 - 20.0) / 3.0
	var y: float = BAR_TOP + 57
	for k: int in 3:
		var bar: PowerBar = sim.defs[i].bars[k]
		var value: float = fighter.bar(k) / float(FightSim.BAR_FULL)
		var full: bool = value >= 1.0
		var refused: bool = _refused[i] == k and _refused_time[i] > 0.0
		var x: float = from + k * (wide + 10.0) + (sin(_clock * 60.0) * 4.0 if refused else 0.0)
		var color: Color = BAR_COLORS[k]
		if full:
			var fresh: float = clampf(1.0 - (_clock - _full_since[i * 3 + k]) / 0.4, 0.0, 1.0)
			_draw_bar(i, x, y, wide, 13, 1.0, Color(color, 0.55), Color(color, 0.55), 6.0 + fresh * 8.0)
			color = color.lerp(Color.WHITE, maxf(fresh, 0.35 + 0.35 * sin(_clock * 11.0)))
		elif _full_since[i * 3 + k] < _clock:
			_full_since[i * 3 + k] = INF
		if full and _full_since[i * 3 + k] == INF:
			_full_since[i * 3 + k] = _clock
		_draw_bar(i, x, y, wide, 13, 1.0, Toon.INK, Toon.INK, 3.0)
		if fighter.is_used(k):
			_draw_bar(i, x, y, wide, 13, 1.0, Color("9aa0b4"), Color("6c7288"))
		else:
			_draw_bar(i, x, y, wide, 13, 1.0, Color("1c2547"), Color("131a36"))
		if value > 0.0:
			_draw_bar(i, x, y, wide * value, 13, 1.0, color, color.darkened(0.3))
		var words: Color = Color.WHITE if full else BAR_COLORS[k].lightened(0.35)
		if refused:
			words = UiTheme.RED
		elif fighter.is_used(k) and not full:
			words = Color("b4b9ca")
		_draw_way(i, bar.opens, x + 7.0, y + 27.0, words)
		_write(i, bar.title.to_upper(), x + 20.0, 21, words, BAR_TOP + 91)
	if sim.super_ready(i):
		_write(i, "SUPER!", from + width * 0.78 + 8.0, 30, UiTheme.YELLOW.lerp(Color.WHITE, _pulse()), BAR_TOP + 80)


## A small sign for the direction that goes with Special: an arrow, or a dot for none.
func _draw_way(i: int, opens: Move.Id, x: float, y: float, color: Color) -> void:
	var at: Vector2 = Vector2(_side(i, x), y)
	var way: Vector2 = Vector2.ZERO
	match opens:
		Move.Id.SPECIAL_DOWN:
			way = Vector2.DOWN
		Move.Id.SPECIAL_FORWARD:
			way = Vector2(sim.fighters[i].face, 0)
		Move.Id.SPECIAL_CROWD:
			way = Vector2(-sim.fighters[i].face, 0)
	if way == Vector2.ZERO:
		draw_circle(at, 7.0, Toon.INK)
		draw_circle(at, 4.5, color)
		return
	for size_: Array in [[11.0, Toon.INK], [7.5, color]]:
		var r: float = size_[0]
		var side: Vector2 = way.orthogonal() * r
		draw_colored_polygon([at + way * r, at - way * r * 0.7 + side, at - way * r * 0.7 - side], size_[1])


func _side(i: int, x: float) -> float:
	return x if i == 0 else size.x - x


## Returns where the text ends, counted from the own side.
func _write(i: int, words: String, x: float, font_size: int, color: Color, y: float = BAR_TOP + 49) -> float:
	var font: Font = UiTheme.heading()
	var width: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at: Vector2 = Vector2(x if i == 0 else size.x - x - width, y)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, Toon.INK)
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	return x + width


## A slanted bar that starts at x on the own side and is filled from the clock's end.
## `more` makes it larger on all sides.
func _draw_bar(i: int, x: float, y: float, width: float, height: float, share: float, top: Color, below: Color, more: float = 0.0) -> void:
	share = clampf(share, 0.0, 1.0)
	if share <= 0.0:
		return
	var lean: float = height * LEAN
	var a: float = x + width * (1.0 - share) - more
	var b: float = x + width + more
	draw_polygon([Vector2(_side(i, a + lean), y - more), Vector2(_side(i, b + lean), y - more),
			Vector2(_side(i, b), y + height + more), Vector2(_side(i, a), y + height + more)], [top, top, below, below])


## Always at the side of whoever hits. The number jumps with each hit and shows its size.
func _draw_combo(i: int, edge: float) -> void:
	var side: float = edge + 130.0 if i == 0 else size.x - edge - 130.0
	var jump: float = maxf(0.0, 1.0 - _combo_age[i] / 0.14)
	var fade: float = clampf(_combo_time[i] / 0.3, 0.0, 1.0)
	var color: Color = UiTheme.YELLOW.lerp(UiTheme.RED, clampf((_combo[i] - 2) / 5.0, 0.0, 0.85))
	draw_set_transform(Vector2(side, 206), 0.0, Vector2.ONE * (1.0 + jump * 0.45) * (0.7 + 0.3 * fade))
	UiTheme.draw_comic(self, str(_combo[i]), Vector2(-38, 0), 84 + mini(_combo[i], 8) * 3, color)
	UiTheme.draw_comic(self, "HITS", Vector2(38, 8), 42, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	UiTheme.draw_comic(self, "%d damage" % _combo_damage[i], Vector2(side, 262), 28, Color.WHITE)
	var word: String = ""
	for least: int in COMBO_WORDS:
		if _combo[i] >= least:
			word = COMBO_WORDS[least]
	if word != "":
		UiTheme.draw_comic(self, word, Vector2(side, 298), 40, UiTheme.ORANGE)


## Free space at the side of player i, so that no camera hole covers the bars.
func _edge(i: int) -> float:
	return maxf(40.0, _frame.get_theme_constant(&"margin_left" if i == 0 else &"margin_right"))


func _pulse() -> float:
	return 0.5 + 0.5 * sin(_clock * 9.0)


## The edge of the picture glows red on the side of a fighter who is nearly beaten.
func _draw_danger(i: int) -> void:
	var health: int = sim.fighters[i].health
	if health > LOW_HEALTH or health <= 0 or sim.phase != FightSim.Phase.FIGHT:
		return
	var outer: float = 0.0 if i == 0 else size.x
	var inner: float = 110.0 if i == 0 else size.x - 110.0
	var strong: Color = Color(UiTheme.RED, 0.25 + 0.3 * _pulse())
	var none: Color = Color(UiTheme.RED, 0.0)
	draw_polygon([Vector2(outer, 0), Vector2(inner, 0), Vector2(inner, size.y), Vector2(outer, size.y)], [strong, none, none, strong])


## Who says what, like the name strip of a news channel.
func _draw_line() -> void:
	var fade: float = clampf(_line_time * 5.0, 0.0, 1.0)
	var font: Font = UiTheme.heading()
	var words: String = _line
	var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	var by: String = names[_line_who].to_upper() if _line_who < 2 else "STUDIO"
	var color: Color = Portraits.COLORS[sim.defs[_line_who].id] if _line_who < 2 else UiTheme.RED
	var name_wide: float = font.get_string_size(by, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var top: float = size.y - (128.0 if sim.practice else 100.0)
	var left: float = size.x / 2.0 - (wide + name_wide + 60.0) / 2.0
	UiTheme.slab(self, Rect2(left, top, name_wide + 32.0, 50), Color(color, fade))
	UiTheme.slab(self, Rect2(left + name_wide + 32.0, top, wide + 36.0, 50), Color(UiTheme.NIGHT, 0.88 * fade))
	draw_string(font, Vector2(left + 20.0, top + 34), by, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(UiTheme.NIGHT, fade))
	draw_string(font, Vector2(left + name_wide + 54.0, top + 37), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 1, 1, fade))


func _draw_pop(pop: Dictionary) -> void:
	if camera.is_position_behind(pop["at"]):
		return
	var at: Vector2 = camera.unproject_position(pop["at"])
	var age: float = pop["age"]
	var grow: float = (pop["scale"] as float) * 0.72 * (0.6 + 0.4 * minf(1.0, age / 0.07)) * (1.0 - maxf(0.0, age - 0.4) * 4.0)
	draw_set_transform(at, pop["turn"], Vector2.ONE * maxf(grow, 0.01))
	var look: Look = pop["look"]
	if look == Look.PLAIN:
		UiTheme.draw_comic(self, pop["text"], Vector2.ZERO, 46, pop["color"])
		draw_set_transform(Vector2.ZERO)
		return
	var spikes: int = 22 if look == Look.BURST else 8
	var burst: PackedVector2Array = []
	var edge: PackedVector2Array = []
	for k: int in spikes:
		var way: Vector2 = Vector2.RIGHT.rotated(TAU * k / spikes) * Vector2(1.3, 0.85)
		var far: float = 62.0 if look == Look.BURST and k % 2 == 1 else (92.0 if look == Look.BURST else 74.0)
		burst.append(way * far)
		edge.append(way * (far + 7.0))
	draw_colored_polygon(edge, Toon.INK)
	draw_colored_polygon(burst, pop["color"])
	UiTheme.draw_comic(self, pop["text"], Vector2.ZERO, 40, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _draw_news() -> void:
	var top: float = size.y - 34.0
	var font: Font = UiTheme.heading()
	draw_rect(Rect2(0, top, size.x, 34), Color(UiTheme.NIGHT, 0.92))
	draw_rect(Rect2(0, top, size.x, 2), UiTheme.RED)
	var line: String = _news.to_upper() + "      •      " + _news.to_upper() + "      •      "
	var width: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	var x: float = 170.0 + fmod(_news_x, width)
	while x < size.x:
		draw_string(font, Vector2(x, top + 26), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)
		x += width
	UiTheme.slab(self, Rect2(-20, top, 172, 34), UiTheme.RED)
	draw_circle(Vector2(26, top + 17), 6.0, Color(1, 1, 1, 0.4 + 0.6 * _pulse()))
	draw_string(font, Vector2(42, top + 27), "BREAKING", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)


func _draw_finisher() -> void:
	draw_rect(Rect2(0, size.y - 34 - 130, size.x, 130), Color(0, 0, 0, 0.7))
	var best: int = 0 if sim.fighters[0].act == FighterState.Act.WIN else 1
	var late: bool = sim.phase_tick > 100
	var line: String = FINISHER_LINES[sim.defs[best].id][int(late)]
	if _line_time > 0.0:
		line = "\"%s\"" % _line # What is really heard comes first.
	UiTheme.draw_comic(self, line, Vector2(size.x / 2.0, size.y - 100), 42, Color.WHITE, UiTheme.heading())
