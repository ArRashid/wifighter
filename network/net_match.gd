class_name NetMatch
extends RefCounted
## One fight on two devices. Both run the same FightSim and exchange only inputs.
## The friend's missing inputs are guessed; when the real ones differ, the fight goes
## back to that tick and is played again (rollback). Knows no sockets and no scenes.
##
## Events are given out exactly once:
##   BIG events (rounds, K.O., Super, result) wait until both inputs of their tick are known.
##   The others are given out at first sight. After going back, an event of the same kind
##   by the same fighter within NEAR ticks is the same event and stays silent.

const PACKET: int = 1
## Most guessed ticks; after that the fight waits.
const MAX_AHEAD: int = 8
const CHECK_EVERY: int = 30
const NEAR: int = 8
const BIG: Array[int] = [
	FightSim.Event.ROUND, FightSim.Event.FIGHT, FightSim.Event.SUPER, FightSim.Event.KNOCK_OUT,
	FightSim.Event.FINISH_HIM, FightSim.Event.FINISHER, FightSim.Event.ROUND_WON,
	FightSim.Event.TIME_UP, FightSim.Event.MATCH_WON,
]
const HEAD: int = 29
const MAX_INPUTS: int = 40
## Inputs are kept in rings; longer than both devices can ever be apart.
const RING: int = 128
const SAVES: int = 16
## Whoever is ahead leaves out one tick, then none for this many.
const SLOW_EVERY: int = 20
const SLOW_EVERY_FAR: int = 10


## A small event that was given out, to recognise it when its tick is played again.
class Shown:
	var kind: int
	var who: int
	var tick: int
	var valid: bool = true


var sim: FightSim
## This device's fighter: 0 or 1. Everything else is equal on both devices.
var me: int
## Counts the matches of this connection, so late packets of the last one are ignored.
var number: int
## Own inputs count this many ticks later, which hides most of the way to the friend.
var delay: int
## The friend's device is ready and sends.
var started: bool = false
var over: bool = false
## The two devices see different fights.
var broken: bool = false
## Ticks in a row spent waiting for the friend's inputs.
var waiting: int = 0
## The newest tick of which the friend's input is known.
var friend_last: int
## The friend has all own inputs up to here.
var friend_has: int
## For tests and the log.
var played_again: int = 0
var longest_again: int = 0
var left_out: int = 0
var waited: int = 0
var checked: int = 0

var _own_last: int
var _own: PackedInt32Array = []
var _theirs: PackedInt32Array = []
var _used: PackedInt32Array = []
var _saves: Array[PackedInt64Array] = []
var _wrong: int = 0
var _known: int = 0
var _pressed: int = 0
var _shown: Array[Shown] = []
var _big: Dictionary[int, Array] = {}
var _lead: float = 0.0
var _friend_lead: float = 0.0
var _since_slow: int = 0
var _sums: Dictionary[int, int] = {}
var _friend_sums: Dictionary[int, int] = {}
var _last_sum: int = 0
var _compared: int = 0


func _init(first: StringName, second: StringName, my_index: int, match_number: int = 1, input_delay: int = 2) -> void:
	sim = FightSim.new(first, second)
	me = my_index
	number = match_number
	delay = input_delay
	friend_last = delay
	friend_has = delay
	_own_last = delay
	for ring: PackedInt32Array in [_own, _theirs, _used]:
		ring.resize(RING)
	_saves.resize(SAVES)
	_saves[0] = sim.save()


## Call 60 times a second. Plays at most one new tick and returns the events to show now.
func advance(bits: int) -> Array[Array]:
	var news: Array[Array] = []
	_pressed |= bits & FightInput.BUTTONS
	if over or broken:
		return news
	_play_again(news)
	if started:
		if sim.tick - friend_last >= MAX_AHEAD:
			waiting += 1
			waited += 1
		else:
			waiting = 0
			if not _is_too_early():
				_own_last += 1
				# A short press while waiting is not lost.
				_own[_own_last % RING] = bits | _pressed
				_pressed = 0
				_step(news)
	_confirm(news)
	return news


## The own input that counts for this tick, for tests.
func own_input(tick: int) -> int:
	return _own[tick % RING]


# --- Playing ----------------------------------------------------------------

func _step(news: Array[Array]) -> void:
	var tick: int = sim.tick + 1
	# The best guess is that the friend still holds what was held last.
	var theirs: int = _theirs[mini(tick, friend_last) % RING]
	_used[tick % RING] = theirs
	var own: int = _own[tick % RING]
	sim.step(own if me == 0 else theirs, theirs if me == 0 else own)
	_saves[tick % SAVES] = sim.save()
	_note(tick, news)


func _play_again(news: Array[Array]) -> void:
	if _wrong == 0:
		return
	var until: int = sim.tick
	for shown: Shown in _shown:
		if shown.tick >= _wrong:
			shown.valid = false
	sim.restore(_saves[(_wrong - 1) % SAVES])
	played_again += until - sim.tick
	longest_again = maxi(longest_again, until - sim.tick)
	_wrong = 0
	while sim.tick < until:
		_step(news)


func _note(tick: int, news: Array[Array]) -> void:
	var big: Array[Array] = []
	for event: Array in sim.events:
		if event[0] == FightSim.Event.LOCKED and event[1] != me:
			continue # Only a guess, and nobody but the friend needs to know.
		if event[0] in BIG:
			big.append(event)
		elif not _was_shown(event, tick):
			news.append(event)
	_big[tick] = big


func _was_shown(event: Array, tick: int) -> bool:
	var best: Shown = null
	for shown: Shown in _shown:
		if not shown.valid and shown.kind == event[0] and shown.who == event[1] and absi(shown.tick - tick) <= NEAR \
				and (best == null or absi(shown.tick - tick) < absi(best.tick - tick)):
			best = shown
	var known: bool = best != null
	if not known:
		best = Shown.new()
		best.kind = event[0]
		best.who = event[1]
		_shown.append(best)
	best.tick = tick
	best.valid = true
	return known


## Ticks with both real inputs never change again.
func _confirm(news: Array[Array]) -> void:
	var until: int = mini(friend_last, sim.tick)
	while _known < until:
		_known += 1
		for event: Array in _big[_known]:
			news.append(event)
			over = over or event[0] == FightSim.Event.MATCH_WON
		_big.erase(_known)
		if over or _known % CHECK_EVERY == 0:
			_add_sum(_known, NetRules.sum(_saves[_known % SAVES]))
		if over:
			# Both devices end in exactly the same state.
			sim.restore(_saves[_known % SAVES])
			return
	for k: int in range(_shown.size() - 1, -1, -1):
		if _shown[k].tick < _known - NEAR * 2:
			_shown.remove_at(k)


# --- Clocks -----------------------------------------------------------------

## Both devices see the other one late by the same time, so half the difference of the
## two views is how far this one really is ahead.
func _is_too_early() -> bool:
	_since_slow += 1
	var ahead: float = (_lead - _friend_lead) / 2.0
	if ahead < 1.0 or _since_slow < (SLOW_EVERY if ahead < 4.0 else SLOW_EVERY_FAR):
		return false
	_since_slow = 0
	_lead -= 1.0
	_friend_lead += 1.0
	left_out += 1
	return true


# --- Agreement --------------------------------------------------------------

func _add_sum(tick: int, value: int) -> void:
	_sums[tick] = value
	_last_sum = tick
	_sums.erase(tick - CHECK_EVERY * 8)
	_compare(tick)


func _compare(tick: int) -> void:
	if _sums.has(tick) and _friend_sums.has(tick):
		checked += 1
		_compared = tick
		broken = broken or _sums[tick] != _friend_sums[tick]
		_friend_sums.erase(tick)


# --- Packets ----------------------------------------------------------------

## Everything the friend has not confirmed yet, so a lost packet costs nothing.
func packet() -> PackedByteArray:
	var first: int = friend_has + 1
	var count: int = mini(_own_last - friend_has, MAX_INPUTS)
	var data: PackedByteArray = []
	data.resize(HEAD + count * 2)
	data.encode_u8(0, PACKET)
	data.encode_u16(1, number & 0xffff)
	data.encode_u32(3, sim.tick)
	data.encode_s16(7, clampi(roundi(_lead * 16.0), -32000, 32000))
	data.encode_u32(9, friend_last)
	data.encode_u32(13, _last_sum)
	data.encode_u32(17, _sums.get(_last_sum, 0))
	data.encode_u32(21, first)
	data.encode_u16(25, delay)
	data.encode_u16(27, count)
	for k: int in count:
		data.encode_u16(HEAD + k * 2, _own[(first + k) % RING])
	return data


## Returns false for anything that is not a sound packet of this match.
func take(data: PackedByteArray) -> bool:
	if data.size() < HEAD or data.decode_u8(0) != PACKET or data.decode_u16(1) != number & 0xffff:
		return false
	var tick: int = data.decode_u32(3)
	var has: int = data.decode_u32(9)
	var first: int = data.decode_u32(21)
	var count: int = data.decode_u16(27)
	if count > MAX_INPUTS or data.size() != HEAD + count * 2 or has > _own_last \
			or first + count > sim.tick + RING / 2 or data.decode_u16(25) != delay:
		return false
	var lead: float = sim.tick - tick
	_lead = lerpf(_lead, lead, 0.05) if started else lead
	_friend_lead = data.decode_s16(7) / 16.0
	started = true
	friend_has = maxi(friend_has, has)
	for k: int in count:
		if first + k == friend_last + 1:
			_learn(first + k, data.decode_u16(HEAD + k * 2) & FightInput.ALL)
	var sum_tick: int = data.decode_u32(13)
	if sum_tick > _compared:
		_friend_sums[sum_tick] = data.decode_u32(17)
	_compare(sum_tick)
	return true


func _learn(tick: int, bits: int) -> void:
	_theirs[tick % RING] = bits
	friend_last = tick
	if tick <= sim.tick and _used[tick % RING] != bits and _wrong == 0:
		_wrong = tick
