class_name StickReader
extends RefCounted
## Turns a stick, on glass or on a gamepad, into directions. It keeps the last direction a
## little longer than it needs to, so a thumb at the edge between two does not flicker.

const ENTER: float = 0.34
const LEAVE: float = 0.26
## Degrees above the floor line where walking becomes a jump: high, against jumps by mistake.
const UP_FROM: float = 33.0
## Degrees below it where walking becomes a crouch: low, for easy low blocks.
const DOWN_FROM: float = 24.0
const STRAIGHT_FROM: float = 65.0
const HOLD: float = 6.0

var bits: int = 0


## `push` has length 1 at the rim; y points down.
func read(push: Vector2) -> int:
	if push.length() < (LEAVE if bits != 0 else ENTER):
		bits = 0
		return bits
	var side: int = FightInput.RIGHT if push.x > 0.0 else FightInput.LEFT
	var height: int = FightInput.DOWN if push.y > 0.0 else FightInput.UP
	var angle: float = rad_to_deg(atan2(absf(push.y), absf(push.x)))
	var slanted: float = DOWN_FROM if push.y > 0.0 else UP_FROM
	var straight: float = STRAIGHT_FROM
	if bits == side:
		slanted += HOLD
	elif bits == side | height:
		slanted -= HOLD
		straight += HOLD
	elif bits == height:
		straight -= HOLD
	if angle < slanted:
		bits = side
	elif angle < straight:
		bits = side | height
	else:
		bits = height
	return bits
