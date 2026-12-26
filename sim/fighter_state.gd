class_name FighterState
extends RefCounted
## Everything that changes about one fighter during a match. Only integers, and every
## one is listed in FIELDS: the network step saves and restores fights with it.

enum Act {
	IDLE, WALK, CROUCH, JUMP_START, AIR, MOVE, HOLDING, BLOCK, HIT, FALL, DOWN, GET_UP,
	HELD, DIZZY, OUT, WIN, DASH, GUARD,
}

const FIELDS: Array[StringName] = [
	&"x", &"y", &"vx", &"vy", &"face", &"act", &"tick", &"stun", &"health", &"wins",
	&"move", &"with_power", &"contact", &"armor_used", &"combo", &"combo_damage", &"juggle",
	&"input", &"buffer", &"buffer_age", &"air_used", &"target_x", &"safe", &"hold_move",
	&"tap", &"tap_age", &"dash", &"buffer_way", &"guard_age",
	&"bar_0", &"bar_1", &"bar_2", &"used_0", &"used_1", &"used_2", &"attack_age", &"guard_end",
]

## Position of the feet; y is the height above the floor.
var x: int = 0
var y: int = 0
var vx: int = 0
var vy: int = 0
## 1 looks to the right, -1 to the left.
var face: int = 1
var act: int = Act.IDLE
## Ticks since `act` or `move` began.
var tick: int = 0
var stun: int = 0
var health: int = 1000
## The three bars of FighterDef.bars, from 0 to FightSim.BAR_FULL.
var bar_0: int = 0
var bar_1: int = 0
var bar_2: int = 0
## 1 once its move was used (grey): it has to fill again, but counts for the Super.
var used_0: int = 0
var used_1: int = 0
var used_2: int = 0
## Ticks since his last blow touched somebody, and since he last blocked one.
var attack_age: int = 999
var guard_end: int = 999
var wins: int = 0
var move: int = Move.Id.NONE
var with_power: int = 0
## What the current move touched: 0 nothing, 1 it hit, 2 it was blocked.
var contact: int = 0
var armor_used: int = 0
## Hits taken without a chance to act in between, and their damage.
var combo: int = 0
var combo_damage: int = 0
var juggle: int = 0
var input: int = 0
## A button pressed slightly too early still counts for a few ticks.
var buffer: int = 0
var buffer_age: int = 0
## The directions held when that button went down.
var buffer_way: int = 0
var air_used: int = 0
var target_x: int = 0
## Ticks left in which this fighter cannot be grabbed.
var safe: int = 0
var hold_move: int = Move.Id.NONE
## The direction pressed last and for how long; pressed twice quickly it becomes a wish to dash.
var tap: int = 0
var tap_age: int = 0
var dash: int = 0
## Ticks since the Block button went down. Below 0: let go too recently for another perfect block.
var guard_age: int = 0


func bar(k: int) -> int:
	return [bar_0, bar_1, bar_2][k]


func set_bar(k: int, value: int) -> void:
	set(&"bar_%d" % k, value)


func is_used(k: int) -> bool:
	return [used_0, used_1, used_2][k] == 1


func set_used(k: int, value: bool) -> void:
	set(&"used_%d" % k, int(value))


func begin(new_act: Act) -> void:
	act = new_act
	tick = 0


func is_free() -> bool:
	return act in [Act.IDLE, Act.WALK, Act.CROUCH, Act.GUARD]


func is_stunned() -> bool:
	return act in [Act.BLOCK, Act.HIT, Act.FALL, Act.DOWN, Act.GET_UP, Act.HELD, Act.DIZZY, Act.OUT]


func save() -> PackedInt64Array:
	var data: PackedInt64Array = []
	for field: StringName in FIELDS:
		data.append(get(field))
	return data


func restore(data: PackedInt64Array) -> void:
	for i: int in FIELDS.size():
		set(FIELDS[i], data[i])
