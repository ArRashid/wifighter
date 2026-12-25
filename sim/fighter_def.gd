class_name FighterDef
extends RefCounted
## Everything that makes one fighter different from another, apart from the looks.

var id: StringName
var title: String
var health: int = 1000
var walk: int = 44
var walk_back: int = 34
var half_width: int = 300
var moves: Dictionary[int, Move] = {}
var powered: Dictionary[int, Move] = {}
var finisher: String = ""


func add(move_id: Move.Id, title_: String, values: Dictionary) -> void:
	var move: Move = Move.new().set_all(values)
	move.title = title_
	moves[move_id] = move
	if not move.power.is_empty():
		powered[move_id] = move.powered()


func move(move_id: int, with_power: bool) -> Move:
	return powered[move_id] if with_power and powered.has(move_id) else moves[move_id]
