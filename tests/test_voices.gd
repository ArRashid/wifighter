extends FightCase
## The voices: every fighter with his own voice, no line cut, late or over another one.

const FRAME: float = 1.0 / 60.0
## Everyone against everyone, and each against himself.
const PAIRS: Array[Array] = [
	[&"modi", &"gandhi"], [&"rahul", &"kejriwal"], [&"gandhi", &"rahul"], [&"kejriwal", &"modi"], [&"modi", &"rahul"],
	[&"kejriwal", &"gandhi"], [&"modi", &"modi"], [&"gandhi", &"gandhi"], [&"rahul", &"rahul"], [&"kejriwal", &"kejriwal"],
	[&"mamata", &"modi"], [&"gandhi", &"mamata"], [&"mamata", &"rahul"], [&"kejriwal", &"mamata"], [&"mamata", &"mamata"],
]

var voices: Voices
## Everything that was heard: {moment, clip, who, from, to, cut}
var heard: Array[Dictionary] = []


func _open(first: StringName = Fighters.MODI, second: StringName = Fighters.GANDHI, seed_: int = 1) -> void:
	voices = Voices.new()
	tree.root.add_child(voices)
	voices.set_process(false) # The test moves the time.
	voices._random.seed = seed_
	voices.reset()
	heard.clear()
	voices.started.connect(func(moment: StringName, clip: StringName, who: int, seconds: float) -> void:
		heard.append({moment = moment, clip = clip, who = who, from = voices._now, to = voices._now + seconds, cut = false}))
	voices.stopped.connect(func(clip: StringName, who: int) -> void:
		for i: int in range(heard.size() - 1, -1, -1):
			if heard[i].clip == clip and heard[i].who == who:
				heard[i].cut = true
				heard[i].to = voices._now
				return)
	start(first, second)


func _close() -> void:
	voices.queue_free()
	voices = null
	await tree.process_frame


func after_each() -> void:
	if voices != null:
		await _close()


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds / FRAME):
		voices._process(FRAME)


func _send(event: Array, wait: float = 0.0) -> void:
	voices.on_event(sim, event)
	_wait(wait)


func _lines() -> Array[Dictionary]:
	return heard.filter(func(sound: Dictionary) -> bool: return sound.clip in Voices.TEXTS)


func _grunts() -> Array[Dictionary]:
	return heard.filter(func(sound: Dictionary) -> bool: return sound.clip not in Voices.TEXTS)


func _speakers() -> Array:
	return Fighters.ALL.map(func(id: StringName) -> String: return String(id)) + ["studio"]


func _length(clip: StringName) -> float:
	return Voices.stream_of(clip).get_length()


func test_every_clip_exists_and_is_used() -> void:
	for clip: StringName in Voices.all_clips():
		check(_length(clip) > 0.15 and _length(clip) < 4.8, "%s takes %.1f s" % [clip, _length(clip)])
	for clip: StringName in Voices.TEXTS:
		check(absf(_length(clip) - Voices.SECONDS.get(clip, 0.0)) < 0.02, "SECONDS of %s is not %.2f" % [clip, _length(clip)])
	var used: Array = []
	for moment: StringName in Voices.MOMENTS:
		for who: String in _speakers():
			used.append_array(Voices.MOMENTS[moment].get(who, []))
	for clip: StringName in Voices.TEXTS:
		check(clip in used, "%s has a moment" % clip)
	for clip: StringName in used:
		check(clip in Voices.TEXTS, "%s has a text" % clip)


## Nobody speaks with the voice of another person, and every clip is shorter than its moment.
func test_own_voice_and_enough_time() -> void:
	for moment: StringName in Voices.MOMENTS:
		var rule: Dictionary = Voices.MOMENTS[moment]
		for who: String in _speakers():
			for clip: StringName in rule.get(who, []):
				var folder: String = "common" if who == "studio" else who
				check(clip.begins_with(folder + "/"), "%s speaks as %s" % [who, clip])
				check((rule.get("after", 0.0) as float) + _length(clip) <= rule["room"], "%s is too long for %s" % [clip, moment])
		if rule.has("studio"):
			equal(rule["rank"], Voices.Rank.MAIN, "studio only in the pauses: %s" % moment)
	for title: StringName in [&"Mic Drop", &"Jhappi Grab", &"56-inch Chest", &"Salt Wave", &"Lathi Sweep", &"Aloo Toss",
			&"Bharat Jodo Dash", &"Escape Velocity", &"Khaansi Cloud", &"Jhaadu Sweep", &"Dharna",
			&"Charkha Shield", &"Penalty Kick", &"Scooty Ride", &"Cholbe Na!", &"Godi Media", &"Andhbhakt"]:
		var owner: StringName = _owner(title)
		check(owner != &"", "a move is called %s" % title)
		check(Voices.MOMENTS[title].has(String(owner)), "%s shouts at %s" % [owner, title])


func _owner(title: StringName) -> StringName:
	for id: StringName in Fighters.ALL:
		for move: Move in Fighters.get_def(id).moves.values():
			if move.title == title:
				return id
	return &""


## Every fighter has something to say at every moment of a fighter, and all his sounds without words.
func test_nobody_is_mute() -> void:
	for id: StringName in Fighters.ALL:
		for moment: StringName in Voices.MOMENTS:
			if not Voices.MOMENTS[moment].has("studio") and _owner(moment) == &"":
				check(not Voices.MOMENTS[moment].get(String(id), []).is_empty(), "%s speaks at %s" % [id, moment])
		for kind: StringName in Voices.GRUNTS:
			check(kind == &"cough" or Voices.GRUNTS[kind].get(String(id), 0) > 0, "%s has %s" % [id, kind])


## Words or a cough, but never both from one mouth.
func test_the_cloud_is_a_cough_or_a_word() -> void:
	_open(Fighters.KEJRIWAL, Fighters.RAHUL)
	var words: int = 0
	for i: int in 40:
		heard.clear()
		_send([FightSim.Event.SWING, 0, Move.Id.SPECIAL], 0.32)
		_send([FightSim.Event.SHOT, 0, Move.Shot.COUGH], 12.0)
		equal(heard.size(), 1, "one sound for the cloud")
		if not _lines().is_empty():
			words += 1
		else:
			equal(heard[0].moment, &"cough", "he coughs")
	check(words > 0 and words <= Voices.MOST, "%d times with words" % words)


## A full bar is rare: its move speaks even in the quiet after another line.
func test_a_power_always_has_its_words() -> void:
	for id: StringName in Fighters.ALL:
		_open(id, Fighters.GANDHI if id != Fighters.GANDHI else Fighters.MODI)
		for bar: PowerBar in sim.defs[0].bars:
			var title: StringName = sim.known_move(0, bar.opens).title
			if title == Voices.CLOUD:
				continue
			for i: int in 5:
				_wait(8.0)
				_send([FightSim.Event.REFLECT, 1], 2.0)
				heard.clear()
				_send([FightSim.Event.GRAB if title == &"Jhappi Grab" else FightSim.Event.SWING, 0, bar.opens], 1.0)
				check(_lines().size() == 1 and _lines()[0].who == 0, "%s without words" % title)
		await _close()


## The powers can be told apart: each has its own sound, once.
func test_powers_have_sounds() -> void:
	const E := FightSim.Event
	const M := Move.Id
	const S := Move.Shot
	_powers(Fighters.RAHUL, Fighters.KEJRIWAL, [
		[[E.SWING, 0, M.SPECIAL_DOWN], &"rocket"], [[E.SWING, 1, M.SPECIAL_FORWARD], &"broom"],
		[[E.SUPER, 0, M.SUPER], &"machine"], [[E.SUPER, 1, M.SUPER], &"switch"],
		[[E.SHOT, 0, S.POTATO], &"throw"], [[E.HIT, 0, 1, 60, 4, 0, M.SPECIAL], &"splat"],
		[[E.SHOT, 0, S.GOLD], &"coins"], [[E.HIT, 0, 1, 50, 5, 0, M.SUPER], &"clink"],
		[[E.SHOT, 1, S.BOLT], &"bolt"], [[E.HIT, 1, 0, 60, 5, 0, M.SUPER], &"shock"],
	])
	_powers(Fighters.MODI, Fighters.MAMATA, [
		[[E.SWING, 0, M.SPECIAL_BACK], &"shutter"], [[E.SHOT, 0, S.MEDIA], &"murmur"],
		[[E.HIT, 0, 1, 40, 4, 0, M.SPECIAL_BACK], &"bark"], [[E.SWING, 0, M.SPECIAL_CROWD], &"cheer"],
		[[E.SHOT, 0, S.BHAKT], &"plates"], [[E.HIT, 0, 1, 40, 4, 0, M.SPECIAL_CROWD], &"plate"],
		[[E.SWING, 1, M.SPECIAL], &"whistle"], [[E.SHOT, 1, S.BALL], &"ball_kick"],
		[[E.HIT, 1, 0, 60, 4, 0, M.SPECIAL], &"bounce"], [[E.REFLECT, 0], &"wood"], [[E.HIT, 0, 1, 60, 4, 0, M.SPECIAL], &"bounce"],
		[[E.SWING, 1, M.SPECIAL_FORWARD], &"scooter"], [[E.HIT, 1, 0, 60, 4, 0, M.SPECIAL_FORWARD], &"brakes"],
		[[E.SWING, 1, M.SPECIAL_DOWN], &"swing"], [[E.HIT, 1, 0, 60, 4, 0, M.SPECIAL_DOWN], &"air"], [[E.COUNTER, 1, 0, 90], &"air"],
		[[E.SUPER, 1, M.SUPER], &"whistle"], [[E.SHOT, 1, S.BIG_BALL], &"giant"], [[E.HIT, 1, 0, 60, 5, 0, M.SUPER], &"giant_hit"],
		[[E.DASH, 0, 1], &"dash"], [[E.DASH, 0, 0], &"dash"], [[E.JUMP_AFTER, 0], &"leap"], [[E.HIT, 0, 1, 40, 3, 0, M.PUNCH_3], &"launch"],
		[[E.SWING, 0, M.DASH_PUNCH], &"rush"], [[E.SWING, 0, M.DASH_KICK], &"kick_air"],
		[[E.SWING, 0, M.PUNCH_3], &"rise"], [[E.SWING, 0, M.KICK_2], &"spin"], [[E.KNOCK_OUT, 1], &"ko"],
	])


func _powers(first: StringName, second: StringName, rows: Array) -> void:
	var sounds: Sounds = Sounds.new()
	tree.root.add_child(sounds)
	start(first, second)
	sounds.watch(sim)
	for row: Array in rows:
		equal(_played(sounds, row[0]).filter(func(s: AudioStream) -> bool: return s in sounds._streams[row[1]]).size(), 1,
			"%s is heard once" % row[1])
	sounds.on_event([FightSim.Event.SWING, 0, Move.Id.SPECIAL_FORWARD])
	equal(_played(sounds, [FightSim.Event.HIT, 0, 1, 90, 4, 0, Move.Id.SPECIAL_FORWARD]).size(), 2, "a grip or shoulder is no shot")
	sounds.queue_free()


func _played(sounds: Sounds, event: Array) -> Array:
	var before: int = sounds._next
	sounds.on_event(event)
	return range(before, before + posmod(sounds._next - before, Sounds.PLAYERS)).map(func(i: int) -> AudioStream:
		return sounds._players[i % Sounds.PLAYERS].stream)


## No event may break anything, whatever order they come in.
func test_every_event_is_understood() -> void:
	for pair: Array in PAIRS:
		_open(pair[0], pair[1])
		for who: int in 2:
			for event: Array in [
				[FightSim.Event.ROUND, 0, 1 + who], [FightSim.Event.FIGHT, 0], [FightSim.Event.SWING, who, Move.Id.SPECIAL],
				[FightSim.Event.HIT, who, 1 - who, 80, 4, 1, Move.Id.SPECIAL], [FightSim.Event.BLOCK, who, 1 - who, 4], [FightSim.Event.ARMOR, who],
				[FightSim.Event.COUNTER, who, 1 - who, 90], [FightSim.Event.REFLECT, who], [FightSim.Event.GRAB, who, Move.Id.GRAB],
				[FightSim.Event.THROW, who, Move.Id.GRAB, 120], [FightSim.Event.ESCAPE, who], [FightSim.Event.SHOT, who, 1],
				[FightSim.Event.SHOTS_MEET, 0, 0], [FightSim.Event.SUPER, who, Move.Id.SUPER], [FightSim.Event.POWER, who, Move.Id.SPECIAL], [FightSim.Event.LOCKED, who, 0], [FightSim.Event.DASH, who, 1], [FightSim.Event.JUMP_AFTER, who],
				[FightSim.Event.SWING, who, Move.Id.DASH_KICK], [FightSim.Event.SWING, who, Move.Id.KICK_2], [FightSim.Event.LAND, who],
				[FightSim.Event.KNOCK_OUT, who], [FightSim.Event.FINISH_HIM, who], [FightSim.Event.FINISHER, who],
				[FightSim.Event.ROUND_WON, who], [FightSim.Event.TIME_UP, 0], [FightSim.Event.MATCH_WON, 2 if who == 0 else 1],
			]:
				_send(event, 0.3)
		await _close()


func test_big_moments_always_speak() -> void:
	for seed_: int in PAIRS.size():
		_open(PAIRS[seed_][0], PAIRS[seed_][1], seed_)
		for event: Array in [[FightSim.Event.ROUND, 0, 1], [FightSim.Event.SUPER, 0, Move.Id.SUPER], [FightSim.Event.SUPER, 1, Move.Id.SUPER],
				[FightSim.Event.FINISH_HIM, 0], [FightSim.Event.FINISHER, 0]]:
			if event == [FightSim.Event.SUPER, 1, Move.Id.SUPER] and PAIRS[seed_][0] == PAIRS[seed_][1]:
				continue # The same line twice in a row is not said.
			heard.clear()
			_send(event, 6.0)
			equal(_lines().size(), 1, "%s speaks" % FightSim.Event.keys()[event[0]])
		heard.clear()
		_send([FightSim.Event.MATCH_WON, 1], 14.0)
		equal(_lines().map(func(l: Dictionary) -> int: return l.who), [1, 0], "winner, then loser")
		await _close()


func test_a_line_waits_or_replaces_a_smaller_one() -> void:
	_open()
	voices._speak(&"modi/fakir_aadmi", 0, Voices.Rank.LINE, &"low_health", 1.0)
	_send([FightSim.Event.SUPER, 1, Move.Id.SUPER], 3.0)
	check(_lines()[0].cut, "the Super cannot wait for a remark")
	equal(_lines()[-1].moment, &"super", "the Super is heard")
	check(_lines()[1].from >= _lines()[0].from + 0.09, "after a short fade")
	heard.clear()
	voices._speak(&"common/jo_dar_gaya", Voices.CROWD, Voices.Rank.MAIN, &"finish_him", 1.0)
	_send([FightSim.Event.FINISHER, 0], 6.0)
	check(not _lines()[0].cut, "the finisher waits")
	check(_lines()[1].from >= _lines()[0].to + Voices.GAP - FRAME, "with a pause between")
	heard.clear()
	voices._speak(&"gandhi/chemical_locha", 1, Voices.Rank.MAIN, &"win", 1.0)
	_send([FightSim.Event.TIME_UP, 0], 6.0)
	equal(_lines().size(), 1, "a line that comes too late is not said")


func test_low_health_once_a_round_and_not_in_a_fist_fight() -> void:
	_open()
	sim.fighters[1].health = 200
	var warnings: Callable = func() -> int: return _lines().filter(func(l: Dictionary) -> bool: return l.moment == &"low_health").size()
	for i: int in 3:
		_send([FightSim.Event.HIT, 0, 1, 30, 1, 0, Move.Id.SPECIAL], 1.0)
	equal(warnings.call(), 0, "not while they stand close")
	place(-1500, 1500)
	_wait(2.0)
	equal(warnings.call(), 1, "with room between them")
	_send([FightSim.Event.HIT, 0, 1, 30, 1, 0, Move.Id.SPECIAL], 6.0)
	equal(warnings.call(), 1, "once a round")
	_send([FightSim.Event.ROUND, 0, 2], 7.0)
	_send([FightSim.Event.HIT, 0, 1, 30, 1, 0, Move.Id.SPECIAL], 2.0)
	equal(warnings.call(), 2, "again in the next round")


func test_grunts_match_the_blow() -> void:
	_open()
	var kinds: Dictionary = {}
	for i: int in 60:
		for rank: int in [1, 4]:
			heard.clear()
			_send([FightSim.Event.HIT, 0, 1, 30, rank, 0, Move.Id.SPECIAL], 3.0)
			for grunt: Dictionary in _grunts():
				kinds[rank] = (kinds.get(rank, []) as Array) + [grunt.moment]
				equal(grunt.who, 1, "the one who is hit")
	check(kinds.has(1) and (kinds[1] as Array).all(func(k: StringName) -> bool: return k == &"pain_light"), "light blows")
	check(kinds.has(4) and (kinds[4] as Array).all(func(k: StringName) -> bool: return k == &"pain_heavy"), "heavy blows")
	heard.clear()
	_send([FightSim.Event.KNOCK_OUT, 1], 0.2)
	equal(_grunts()[0].moment, &"fall", "the last cry")


## Whole matches of the computer, with every rule that makes voices sound natural.
func test_whole_matches_sound_natural() -> void:
	var talk: float = 0.0
	var time: float = 0.0
	var cut: int = 0
	var all: int = 0
	for k: int in PAIRS.size():
		_open(PAIRS[k][0], PAIRS[k][1], k + 1)
		sim = FightSim.new(sim.defs[0].id, sim.defs[1].id)
		var players: Array[Computer] = [Computer.new(k % 3, 0, k * 2 + 1), Computer.new(k % 3, 1, k * 2 + 2)]
		var bell: Array[float] = []
		var fights: Array[Vector2] = []
		for event: Array in sim.events:
			_send(event)
		while sim.phase != FightSim.Phase.MATCH_END and sim.tick < 40000:
			sim.step(players[0].input(sim), players[1].input(sim))
			for event: Array in sim.events:
				_send(event)
				if event[0] == FightSim.Event.FIGHT:
					bell.append(voices._now)
			if sim.phase == FightSim.Phase.FIGHT:
				if fights.is_empty() or fights[-1].y < voices._now - 0.1:
					fights.append(Vector2(voices._now, voices._now))
				fights[-1].y = voices._now
			_wait(FRAME)
			time += FRAME
			talk += FRAME if voices.is_speaking() else 0.0
		_wait(12.0)
		var last: Dictionary = {}
		for line: Dictionary in _lines():
			all += 1
			cut += 1 if line.cut else 0
			check(last.is_empty() or line.from >= last.to, "%s over %s" % [line.clip, last.get("clip", "")])
			check(line.clip != last.get("clip", &"") or line.from > last.to + Voices.AGAIN, "twice in a row: " + line.clip)
			var own: String = "common" if line.who == Voices.CROWD else String(sim.defs[line.who].id)
			check(line.clip.begins_with(own + "/"), "%s says %s" % [own, line.clip])
			var fighting: bool = fights.any(func(f: Vector2) -> bool: return line.from > f.x and line.from < f.y)
			if fighting:
				check(line.who != Voices.CROWD, "the studio in the fight: " + line.clip)
				check(line.to - line.from < 1.95, "too long for a fight: " + line.clip)
			if line.moment == &"intro":
				check(bell.any(func(b: float) -> bool: return line.to <= b and line.to > b - 1.7), "over before the bell: " + line.clip)
			last = line
		check(_lines().size() >= 8, "only %d lines" % _lines().size())
		await _close()
		if failures.size() > 5:
			return
	check(talk / time < 0.4, "words %d %% of the time" % int(100.0 * talk / time))
	check(cut * 50 <= all, "%d of %d lines faded" % [cut, all])
	print("     %d lines in %d matches, %d faded, words %d %% of the time" % [all, PAIRS.size(), cut, int(100.0 * talk / time)])


func test_volume_mute_and_soft_duck() -> void:
	_open()
	var before: float = SoundSettings.volume(SoundSettings.VOICE)
	SoundSettings.set_volume(SoundSettings.VOICE, 0.0)
	var index: int = AudioServer.get_bus_index(SoundSettings.VOICE)
	check(AudioServer.is_bus_mute(index), "muted")
	SoundSettings.set_volume(SoundSettings.VOICE, 0.5)
	check(not AudioServer.is_bus_mute(index), "audible again")
	SoundSettings.set_volume(SoundSettings.VOICE, before)
	SoundSettings.bus(SoundSettings.FIGHT)
	_wait(2.0)
	var fight: int = AudioServer.get_bus_index(SoundSettings.FIGHT)
	var loud: float = AudioServer.get_bus_volume_db(fight)
	var last: float = loud
	var lowest: float = loud
	voices.on_event(sim, [FightSim.Event.SUPER, 0, Move.Id.SUPER])
	for i: int in 300:
		voices._process(FRAME)
		var now: float = AudioServer.get_bus_volume_db(fight)
		check(absf(now - last) < 1.1, "no jump of the volume")
		lowest = minf(lowest, now)
		last = now
	check(lowest < loud - 4.0, "fight is quieter under a line")
	check(is_equal_approx(last, loud), "and loud again")


func test_music_has_no_gap() -> void:
	_open()
	_send([FightSim.Event.ROUND, 0, 1])
	check((voices._music.stream as AudioStreamOggVorbis).loop, "loops")
	check(voices._music.playing, "plays")


func test_a_slow_first_picture_loses_no_line() -> void:
	_open()
	voices.on_event(sim, [FightSim.Event.ROUND, 0, 1])
	voices._process(1.5)
	_wait(1.0)
	equal(_lines().size(), 1, "the intro is said")
