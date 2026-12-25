class_name Dummy
extends RefCounted
## Opponent for practice. Makes inputs like a player, so it follows the same rules.

enum Task { STAND, CROUCH, JUMP, BLOCK, BLOCK_LOW, PUNCH, SECOND_PLAYER }

const NAMES: Array[String] = ["Stand", "Crouch", "Jump", "Block high", "Block low", "Attack", "Player 2 keys"]

var task: Task = Task.STAND


func input(sim: FightSim) -> int:
	var away: int = FightInput.RIGHT if sim.fighters[1].x >= sim.fighters[0].x else FightInput.LEFT
	match task:
		Task.CROUCH:
			return FightInput.DOWN
		Task.JUMP:
			return FightInput.UP
		Task.BLOCK:
			return away if _in_danger(sim) else 0
		Task.BLOCK_LOW:
			return FightInput.DOWN | (away if _in_danger(sim) else 0)
		Task.PUNCH:
			return FightInput.PUNCH if sim.tick % 50 == 0 else 0
		Task.SECOND_PLAYER:
			return PlayerKeys.read(1)
	return 0


## Holding back all the time would walk it into the corner.
func _in_danger(sim: FightSim) -> bool:
	return sim.fighters[0].act == FighterState.Act.MOVE or not sim.shots.is_empty() \
			or sim.fighters[1].act == FighterState.Act.BLOCK
