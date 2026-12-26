class_name InputLatch
extends RefCounted
## Between fingers and the rules, which look only 60 times a second. A tap that is over
## before they look still counts, and so does letting go and pressing again in between.

var _pressed: int = 0
var _again: int = 0
var _last: int = 0
## Held since before the fight went on, for example the button that chose "Continue".
var _muted: int = 0


func press(bits: int) -> void:
	_again |= bits & _last
	_pressed |= bits


## The bits for this tick; `held` is what is down right now.
func take(held: int) -> int:
	_muted &= held
	var bits: int = ((held & ~_muted) | _pressed) & ~_again
	_pressed &= _again
	_again = 0
	_last = bits
	return bits


## Forgets every press; what is held now counts only after it was let go.
func mute() -> void:
	_pressed = 0
	_again = 0
	_last = 0
	_muted = FightInput.BUTTONS | FightInput.DASH | FightInput.BLOCK
