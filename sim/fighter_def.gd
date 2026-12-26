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
## Three small bars: primary, secondary, third. Each opens one move.
var bars: Array[PowerBar] = []


func add(move_id: Move.Id, title_: String, values: Dictionary) -> void:
	var move: Move = Move.new().set_all(values)
	move.title = title_
	moves[move_id] = move
	if not move.power.is_empty():
		powered[move_id] = move.powered()


func add_bar(title_: String, source: PowerBar.Source, opens: Move.Id, rate: int) -> void:
	bars.append(PowerBar.new(title_, source, opens, rate))


## Which bar opens this move; -1 for a move that is always free.
func bar_of(move_id: int) -> int:
	for k: int in bars.size():
		if bars[k].opens == move_id:
			return k
	return -1


func move(move_id: int, with_power: bool) -> Move:
	return powered[move_id] if with_power and powered.has(move_id) else moves[move_id]
