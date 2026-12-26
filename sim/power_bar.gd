class_name PowerBar
extends RefCounted
## One of the three small bars of a fighter: what fills it, and which move it opens.

## The nature of a bar: what its fighter has to do or to suffer.
enum Source { HIT, HURT, PRESSURE, BLOCK, PUNISH, RUN, COMBO, TIME, LOW, KICK, CHARGE }

var title: String
var source: Source
## The move that works only while this bar is full.
var opens: Move.Id
## Speed in percent. The first bar of everybody is the fastest.
var rate: int


func _init(title_: String, source_: Source, opens_: Move.Id, rate_: int) -> void:
	title = title_
	source = source_
	opens = opens_
	rate = rate_
