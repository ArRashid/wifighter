class_name StudioAnchor
extends Node3D
## The news anchor behind the desk: talks all the time, and reacts to the fight.

const TALK: StringName = &"talk"
const LISTEN: StringName = &"listen"

var _player: AnimationPlayer
var _calm: StringName = TALK
## A stronger reaction may interrupt a weaker one, not the other way round.
var _rank: int = 0


func setup(player: AnimationPlayer) -> void:
	_player = player
	_player.animation_finished.connect(_go_on)
	_player.play(_calm)


func act(move: StringName, rank: int = 1) -> void:
	if rank < _rank:
		return
	_rank = rank
	_player.stop(true)
	_player.play(move, 0.08)


## Quiet while a Super runs.
func listen(on: bool) -> void:
	var calm: StringName = LISTEN if on else TALK
	if calm == _calm:
		return
	_calm = calm
	if _rank == 0:
		_player.play(_calm, 0.25)


func doing() -> StringName:
	return _player.current_animation


func _go_on(_move: StringName) -> void:
	_rank = 0
	_player.play(_calm, 0.2)
