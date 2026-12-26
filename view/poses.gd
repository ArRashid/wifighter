class_name Poses
extends RefCounted
## Body positions of the test characters, in degrees; forward is positive:
## lean, head, right shoulder, right elbow, left shoulder, left elbow,
## right hip, right knee, left hip, left knee, tilt of the whole body.

const COUNT: int = 11

const STAND: Array[float] = [6, 0, 42, 95, 58, 82, -14, 16, 24, 24, 0]
const WALK_A: Array[float] = [9, 0, 45, 95, 55, 85, 28, 12, -24, 26, 0]
const WALK_B: Array[float] = [9, 0, 40, 95, 60, 85, -24, 26, 28, 12, 0]
const CROUCH: Array[float] = [22, -12, 50, 105, 62, 95, 62, 118, 88, 112, 0]
const JUMP: Array[float] = [12, 0, 60, 70, 75, 60, 62, 95, 40, 80, 0]
const BLOCK: Array[float] = [-6, 8, 88, 118, 98, 112, -16, 20, 22, 26, 0]
const BLOCK_LOW: Array[float] = [16, 0, 88, 118, 98, 112, 62, 118, 88, 112, 0]
const HURT: Array[float] = [-24, -22, -20, 40, -10, 50, -8, 12, 30, 30, 0]
const FALLING: Array[float] = [-10, -20, 60, 30, 80, 30, 50, 40, 65, 50, -62]
const LYING: Array[float] = [0, -4, 10, 10, 14, 10, 10, 12, 4, 8, -88]
const HELD: Array[float] = [-8, -18, 14, 8, 14, 8, 6, 8, 2, 6, 0]
const HUG: Array[float] = [10, 6, 82, 42, 82, 42, -14, 14, 24, 22, 0]
const DIZZY: Array[float] = [14, 18, 8, 12, 10, 14, -8, 14, 14, 22, 0]
const WIN: Array[float] = [-6, -8, 172, 12, 165, 16, -6, 4, 8, 4, 0]
const PRAY: Array[float] = [0, 6, 52, 100, 52, 100, 88, 150, 88, 150, 0]
const SORRY: Array[float] = [34, 26, 58, 95, 58, 95, 8, 96, 8, 96, 0]
const TALK: Array[float] = [2, -4, 60, 118, 40, 20, -8, 6, 10, 6, 0]

## Move -> [getting ready, hitting]
const MOVES: Dictionary[int, Array] = {
	Move.Id.PUNCH: [
		[2, 0, 10, 120, 50, 95, -18, 18, 26, 24, 0], [16, 0, 92, 4, 38, 115, -28, 10, 34, 30, 0]],
	Move.Id.PUNCH_2: [
		[4, 0, 60, 90, 6, 120, -18, 18, 26, 24, 0], [20, 0, 34, 115, 94, 2, -32, 8, 38, 32, 0]],
	Move.Id.KICK: [
		[-4, 0, 36, 95, 60, 80, 70, 100, 6, 16, 0], [-24, 10, 10, 70, 50, 80, 98, 4, -4, 10, 0]],
	Move.Id.LOW_PUNCH: [
		[20, -12, 14, 120, 60, 95, 62, 118, 88, 112, 0], [32, -16, 84, 4, 50, 110, 58, 118, 92, 112, 0]],
	Move.Id.LOW_KICK: [
		[18, -10, 40, 90, 60, 90, 80, 120, 80, 120, 0], [-4, 0, -20, 40, 40, 90, 84, 2, 78, 128, 0]],
	Move.Id.AIR_PUNCH: [
		[8, 0, 20, 110, 70, 60, 62, 95, 40, 80, 0], [28, -10, 70, 4, 60, 80, 70, 110, 40, 90, 0]],
	Move.Id.AIR_KICK: [
		[0, 0, 60, 70, 70, 60, 80, 110, 50, 90, 0], [-10, 0, 20, 60, 50, 60, 66, 2, 60, 110, 0]],
	Move.Id.GRAB: [
		[0, 0, 40, 80, 50, 80, -14, 16, 24, 24, 0], [18, 0, 86, 14, 90, 14, -26, 10, 36, 30, 0]],
}
## [fighter, move] -> [getting ready, hitting]
const SPECIALS: Dictionary[StringName, Dictionary] = {
	Fighters.MODI: {
		Move.Id.SPECIAL: [
			[-14, -10, 70, 130, 120, 20, -14, 10, 22, 12, 0], [22, 8, 88, 8, 100, 10, -28, 10, 34, 24, 0]],
		Move.Id.SPECIAL_FORWARD: [
			[4, 0, 80, 10, 80, 10, 20, 20, -20, 30, 0], [16, 0, 90, 8, 90, 8, -26, 20, 34, 24, 0]],
		Move.Id.SPECIAL_DOWN: [
			[-8, 0, -40, 60, -40, 60, -10, 14, 24, 24, 0], [-22, -14, -56, 20, -56, 20, -28, 6, 34, 22, 0]],
		Move.Id.SUPER: [
			[-4, -14, 172, 6, 20, 20, -10, 6, 10, 6, 0], [30, 10, 60, 10, 60, 10, 60, 100, 80, 110, 0]],
	},
	Fighters.GANDHI: {
		Move.Id.SPECIAL: [
			[24, 0, -10, 40, 50, 80, 62, 110, 80, 108, 0], [30, -10, 70, 6, 40, 90, 50, 110, 90, 108, 0]],
		Move.Id.SPECIAL_FORWARD: [
			[14, 0, -50, 30, 40, 80, 50, 100, 70, 100, 0], [34, -10, 52, 2, 20, 90, 48, 112, 94, 108, 0]],
		Move.Id.SPECIAL_DOWN: [
			[0, 0, 74, 40, 74, 40, -8, 16, 22, 24, 0], [0, 0, 74, 40, 74, 40, -8, 16, 22, 24, 0]],
		Move.Id.SUPER: [
			[0, -6, 160, 10, 50, 80, -8, 6, 14, 10, 0], [16, 0, 96, 4, 40, 80, -26, 12, 34, 26, 0]],
	},
	Fighters.RAHUL: {
		Move.Id.SPECIAL: [
			[-10, 0, -60, 110, 80, 10, -14, 10, 34, 10, 0], [24, 0, 80, 4, -20, 40, -30, 10, 36, 26, 0]],
		Move.Id.SPECIAL_FORWARD: [
			[18, 0, 60, 90, -30, 90, 60, 80, -26, 30, 0], [38, -14, -30, 90, 50, 130, -30, 20, 50, 60, 0]],
		Move.Id.SPECIAL_DOWN: [
			[24, -10, 20, 100, 50, 80, 62, 110, 84, 110, 0], [-6, -24, 174, 4, -20, 20, -6, 10, 70, 90, 0]],
		Move.Id.SUPER: [
			[0, -14, 60, 100, 160, 20, -10, 6, 10, 6, 0], [16, 0, 92, 4, 10, 60, -26, 12, 34, 26, 0]],
	},
	Fighters.KEJRIWAL: {
		Move.Id.SPECIAL: [
			[-14, -20, 40, 120, 20, 80, -12, 10, 24, 12, 0], [40, 16, 50, 40, 50, 40, -26, 14, 36, 34, 0]],
		Move.Id.SPECIAL_FORWARD: [
			[20, 0, -40, 40, 20, 60, 50, 100, 70, 100, 0], [42, -10, 50, 6, 50, 20, 48, 112, 94, 108, 0]],
		Move.Id.SPECIAL_DOWN: [
			[4, 0, 60, 90, 60, 80, 88, 150, 88, 150, 0], [24, 0, 92, 20, 92, 20, -26, 12, 36, 30, 0]],
		Move.Id.SUPER: [
			[-6, 0, 120, 20, 20, 40, -10, 6, 10, 6, 0], [30, 0, 80, 10, 80, 10, -28, 12, 36, 30, 0]],
	},
	Fighters.MAMATA: {
		Move.Id.SPECIAL: [
			[6, 0, 40, 60, 70, 40, -40, 60, 14, 16, 0], [-14, 6, 60, 30, -20, 30, 80, 6, -4, 10, 0]],
		Move.Id.SPECIAL_FORWARD: [
			[10, 0, 70, 40, 70, 40, 70, 80, 70, 80, 0], [16, 0, 80, 20, 80, 20, 76, 84, 76, 84, 0]],
		Move.Id.SPECIAL_DOWN: [
			[-4, 0, 60, 110, 20, 60, -10, 10, 20, 14, 0], [10, 0, 92, 4, 10, 60, -24, 12, 32, 26, 0]],
		Move.Id.SUPER: [
			[4, -8, 40, 60, 80, 30, -46, 70, 16, 18, 0], [-18, 8, 70, 30, -30, 30, 92, 4, -6, 10, 0]],
	},
}


## Newer moves look like an older one: this body is only seen when the real one is missing.
const LIKE: Dictionary[int, int] = {
	Move.Id.PUNCH_3: Move.Id.PUNCH_2, Move.Id.KICK_2: Move.Id.KICK, Move.Id.DASH_PUNCH: Move.Id.PUNCH_2, Move.Id.DASH_KICK: Move.Id.AIR_KICK,
	Move.Id.SPECIAL_BACK: Move.Id.SPECIAL, Move.Id.SPECIAL_CROWD: Move.Id.SPECIAL,
}


static func of_move(id: StringName, move: int) -> Array:
	var special: Dictionary = SPECIALS.get(id, SPECIALS[Fighters.MODI])
	for wanted: int in [move, LIKE.get(move, Move.Id.PUNCH)]:
		if MOVES.has(wanted):
			return MOVES[wanted]
		if special.has(wanted):
			return special[wanted]
	return MOVES[Move.Id.PUNCH]
