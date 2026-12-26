class_name Move
extends RefCounted
## Data of one attack. Whole numbers only: times in ticks (60 a second), lengths in
## millimetres. See FightSim for how they are used.

enum Id {
	NONE, PUNCH, PUNCH_2, KICK, LOW_PUNCH, LOW_KICK, AIR_PUNCH, AIR_KICK,
	GRAB, SPECIAL, SPECIAL_FORWARD, SPECIAL_DOWN, SUPER,
	PUNCH_3, KICK_2, DASH_PUNCH, DASH_KICK, SPECIAL_BACK, SPECIAL_CROWD,
}
## MID: any block. LOW: only a crouching block. HIGH: only a standing block. THROW: no block.
enum Level { MID, LOW, HIGH, THROW }
enum Shot { NONE, WAVE, SALT, CROWD, POTATO, GOLD, COUGH, BOLT, BALL, BIG_BALL, MEDIA, BHAKT }

var title: String = ""
var level: Level = Level.MID
## A move can be cancelled into one of a higher rank after it touched the opponent.
var rank: int = 0
var startup: int = 5
var active: int = 3
var recovery: int = 10
var damage: int = 40
var hit_stun: int = 16
var block_stun: int = 11
var push: int = 70
## Attack box in front of the fighter.
var reach: int = 900
var low: int = 900
var high: int = 1450
## Forward speed while starting and hitting.
var rush: int = 0
var knocks_down: bool = false
## Upward speed given to the opponent.
var lift: int = 0
## After it hit, holding up jumps after the opponent.
var jump_after: bool = false
## The world stands still this much longer when it hits.
var stop: int = 0
## Ticks, counted from the start of the move, that take a hit without stopping.
var armor_from: int = 0
var armor_to: int = -1
var armor_hits: int = 1
## Ticks that catch strikes and send shots back.
var counter_from: int = 0
var counter_to: int = -1
var shot: Shot = Shot.NONE
var shot_speed: int = 0
var shot_half: int = 250
var shot_hits: int = 1
## Rises out of the picture and lands on the opponent.
var landing: bool = false
## What a full bar changes: field -> value.
var power: Dictionary[StringName, Variant] = {}


static func is_super(id: int) -> bool:
	return id == Id.SUPER


## These come running from behind their leader.
func is_crowd() -> bool:
	return shot == Shot.CROWD or shot == Shot.BHAKT


func length() -> int:
	return startup + active + recovery


func is_hitting(tick: int) -> bool:
	return tick > startup and tick <= startup + active


func set_all(values: Dictionary) -> Move:
	for key: StringName in values:
		assert(key in self, "Move has no field %s" % key)
		if key == &"power":
			# A plain dictionary cannot be set into a typed one.
			power.assign(values[key])
		else:
			set(key, values[key])
	return self


## The same move with its power changes applied.
func powered() -> Move:
	var copy: Move = Move.new()
	for property: Dictionary in get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			copy.set(property["name"], get(property["name"]))
	copy.title = "Power " + title
	return copy.set_all(power)
