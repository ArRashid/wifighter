class_name FightInput
extends RefCounted
## One tick of player input as bits, so it fits in a few bytes on the network.

const LEFT: int = 1
const RIGHT: int = 2
const UP: int = 4
const DOWN: int = 8
const PUNCH: int = 16
const KICK: int = 32
const SPECIAL: int = 64
const GRAB: int = 128
const SUPER: int = 256
## Dashes toward the held direction, or forward. The same as pushing the stick twice.
const DASH: int = 512
## Guards against every blow and shot, high and low, but not against grabs.
const BLOCK: int = 1024
const WAYS: int = LEFT | RIGHT | UP | DOWN
const BUTTONS: int = PUNCH | KICK | SPECIAL | GRAB | SUPER
const ALL: int = WAYS | BUTTONS | DASH | BLOCK
## When several buttons go down in one tick, the first in this list counts.
const PRIORITY: Array[int] = [SUPER, GRAB, SPECIAL, KICK, PUNCH]
