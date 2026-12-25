class_name ShotState
extends RefCounted
## Something flying: a sound wave, salt or a crowd.

const SIZE: int = 9

var owner: int = 0
var x: int = 0
var speed: int = 0
var hits: int = 1
## Ticks until it can hit again.
var wait: int = 0
var move: int = Move.Id.SPECIAL
var with_power: int = 0
## Who threw it first: decides its looks and its numbers after it was sent back.
var maker: int = 0
var age: int = 0


func save() -> PackedInt64Array:
	return [owner, x, speed, hits, wait, move, with_power, maker, age]


static func from(data: PackedInt64Array) -> ShotState:
	var shot: ShotState = ShotState.new()
	shot.owner = data[0]
	shot.x = data[1]
	shot.speed = data[2]
	shot.hits = data[3]
	shot.wait = data[4]
	shot.move = data[5]
	shot.with_power = data[6]
	shot.maker = data[7]
	shot.age = data[8]
	return shot
