class_name NetLine
extends RefCounted
## A bad line between two devices, in made-up time. Packets are late by `delay` ms plus up
## to `jitter` ms (so they overtake each other), and get lost with the chance `loss`.

var delay: float
var jitter: float
var loss: float
var dice: RandomNumberGenerator = RandomNumberGenerator.new()
var _way: Array[Array] = []


func _init(delay_: float, jitter_: float, loss_: float, seed_: int) -> void:
	delay = delay_
	jitter = jitter_
	loss = loss_
	dice.seed = seed_


func send(now: float, data: PackedByteArray) -> void:
	if dice.randf() < loss:
		return
	_way.append([now + delay + dice.randf() * jitter, data])
	if dice.randf() < 0.02:
		_way.append([now + delay + dice.randf() * jitter * 2.0, data]) # Some arrive twice.


func arrived(now: float) -> Array[PackedByteArray]:
	var found: Array[PackedByteArray] = []
	for k: int in range(_way.size() - 1, -1, -1):
		if _way[k][0] <= now:
			found.append(_way[k][1])
			_way.remove_at(k)
	return found
