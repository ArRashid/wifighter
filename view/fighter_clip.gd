class_name FighterClip
extends RefCounted
## One move of FighterClips. Times are in seconds and begin with 0 at its first frame.

var name: StringName
var animation: Animation
var first: float = 0.0
var length: float = 0.0
var loop: bool = false
var back: bool = false
var still: bool = false
var standin: bool = false
var kick: float = 0.0
## Full reach of an attack, and until when it holds.
var hit: float = 0.0
var hold: float = 0.0
## When a hit bends the body the most.
var peak: float = 0.0
## Metres one round of a walk covers for a body with hips at one metre. 0: not measured yet.
var stride: float = 0.0
## Track of each bone of FighterClips.bones(), -1 without one.
var turns: PackedInt32Array = []
var hips: int = -1
## How Gandhi Ji holds his stick: (time, metres from its lower end to the right fist, share of the left fist).
var stick: PackedVector3Array = []


## Place in the animation for a time that may be far behind the end.
func at(time: float) -> float:
	var inside: float = fposmod(time, length) if loop and length > 0.0 else clampf(time, 0.0, length)
	return first + (length - inside if back else inside)


## Height of the right fist on the stick and share of the left one. Clips not made for a stick leave it in one hand.
func hold_at(time: float) -> Vector2:
	const ONE_HAND: Vector2 = Vector2(0.6, 0.0)
	if stick.is_empty():
		return ONE_HAND
	var inside: float = at(time)
	for k: int in range(1, stick.size()):
		if inside <= stick[k].x:
			var part: float = clampf((inside - stick[k - 1].x) / maxf(0.001, stick[k].x - stick[k - 1].x), 0.0, 1.0)
			return Vector2(stick[k - 1].y, stick[k - 1].z).lerp(Vector2(stick[k].y, stick[k].z), part)
	return Vector2(stick[-1].y, stick[-1].z)
