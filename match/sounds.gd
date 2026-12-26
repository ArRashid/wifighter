class_name Sounds
extends Node
## Plays the sounds of a fight from a few reused players. Light and heavy blows, blocks,
## catches and escapes can be told apart with closed eyes. All recordings of one kind are equally
## loud, and none is heard twice in a row.

const FOLDER: String = "res://assets/audio/fight/"
const PLAYERS: int = 14
## Leaves room for the voices, so that everything together never distorts.
const VOLUME: float = -2.0
## From the last blow of a round to the bell, in seconds.
const KO_SILENCE: float = 0.6
const FILES: Dictionary[StringName, Array] = {
	&"swing": ["swish_1.wav", "swish_2.wav"],
	&"hit": ["hit_1.wav", "hit_2.wav", "hit_3.wav", "hit_4.wav"],
	&"heavy": ["heavy_1.wav", "heavy_2.wav", "heavy_3.wav", "heavy_4.wav"],
	&"block": ["block_2.wav", "block_1.wav"],
	&"wood": ["block_1.wav"],
	&"land": ["land_1.wav", "land_2.wav", "land_3.wav", "land_4.wav"],
	&"bell": ["mark_out.wav"],
	# Powers of Rahul Ji and Kejriwal Ji.
	&"throw": ["throw_1.wav"],
	&"splat": ["splat_1.wav", "splat_2.wav", "splat_3.wav"],
	&"coins": ["coins_1.wav"],
	&"clink": ["coins_2.wav", "coins_3.wav"],
	&"machine": ["machine_1.wav"],
	&"rocket": ["rocket_1.wav"],
	&"broom": ["broom_1.wav", "broom_2.wav"],
	&"switch": ["switch_1.wav"],
	&"bolt": ["bolt_1.wav"],
	&"shock": ["shock_1.wav", "shock_2.wav"],
	# Dash, running attacks and the ends of the combos.
	&"dash": ["dash_1.wav", "dash_2.wav"],
	&"leap": ["leap_1.wav"],
	&"rush": ["rush_1.wav"],
	&"kick_air": ["kick_air_1.wav"],
	&"rise": ["rise_1.wav"],
	&"launch": ["launch_1.wav"],
	&"spin": ["spin_1.wav"],
	&"ko": ["ko_1.wav"],
	# Second special and Super of Modi Ji.
	&"shutter": ["shutter_1.wav", "shutter_2.wav"],
	&"murmur": ["murmur_1.wav"],
	&"bark": ["bark_1.wav", "bark_2.wav"],
	&"cheer": ["cheer_1.wav"],
	&"plates": ["plates_1.wav"],
	&"plate": ["plates_2.wav"],
	# Powers of Mamata Ji.
	&"whistle": ["whistle_1.wav"],
	&"ball_kick": ["ball_kick_1.wav", "ball_kick_2.wav"],
	&"bounce": ["bounce_1.wav", "bounce_2.wav"],
	&"giant": ["giant_1.wav"],
	&"giant_hit": ["giant_2.wav"],
	&"scooter": ["scooter_1.wav"],
	&"brakes": ["brakes_1.wav"],
	&"air": ["air_1.wav"],
}
## The basic attacks that do not just swish.
const BASICS: Dictionary[int, Array] = {
	Move.Id.DASH_PUNCH: [&"rush", -6.0],
	Move.Id.DASH_KICK: [&"kick_air", -6.0],
	Move.Id.PUNCH_3: [&"rise", -7.0],
	Move.Id.KICK_2: [&"spin", -6.0],
}
## What a move sounds like when it starts, by its title: [sound, volume]. The cough is in Voices.
const MOVES: Dictionary[StringName, Array] = {
	&"Escape Velocity": [&"rocket", -5.0],
	&"Jhaadu Sweep": [&"broom", -3.0],
	&"Godi Media": [&"shutter", -4.0],
	&"Andhbhakt": [&"cheer", -4.0],
	&"Penalty Kick": [&"whistle", -8.0],
	&"Scooty Ride": [&"scooter", -4.0],
}
## What a move without a shot sounds like when it hits or catches a blow.
const MOVE_HITS: Dictionary[StringName, Array] = {
	&"Scooty Ride": [&"brakes", -4.0],
	&"Cholbe Na!": [&"air", -3.0],
}
## The same for a Super, while the picture stands still.
const SUPERS: Dictionary[StringName, Array] = {
	&"Sona Machine": [&"machine", -4.0],
	&"Free Bijli": [&"switch", -3.0],
	&"Khela Hobe!": [&"whistle", -5.0],
}
## What flies away, and what it sounds like when it hits.
const SHOTS: Dictionary[int, Array] = {
	Move.Shot.POTATO: [&"throw", -3.0],
	Move.Shot.GOLD: [&"coins", -3.0],
	Move.Shot.BOLT: [&"bolt", -4.0],
	Move.Shot.BALL: [&"ball_kick", -3.0],
	Move.Shot.BIG_BALL: [&"giant", -2.0],
	Move.Shot.MEDIA: [&"murmur", -3.0],
	Move.Shot.BHAKT: [&"plates", -3.0],
}
const SHOT_HITS: Dictionary[int, Array] = {
	Move.Shot.POTATO: [&"splat", -4.0],
	Move.Shot.GOLD: [&"clink", -4.0],
	Move.Shot.BOLT: [&"shock", -5.0],
	Move.Shot.BALL: [&"bounce", -3.0],
	Move.Shot.BIG_BALL: [&"giant_hit", -3.0],
	Move.Shot.MEDIA: [&"bark", -5.0],
	Move.Shot.BHAKT: [&"plate", -7.0],
}

var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _streams: Dictionary[StringName, Array] = {}
var _last: Dictionary[StringName, int] = {}
var _second: int = 0
var _sim: FightSim
## What the last special or Super of each fighter threw.
var _thrown: Array[int] = [Move.Shot.NONE, Move.Shot.NONE]
## The title of the last special of each fighter.
var _special: Array[StringName] = [&"", &""]


func _ready() -> void:
	for i: int in PLAYERS:
		_players.append(AudioStreamPlayer.new())
		_players[i].bus = SoundSettings.bus(SoundSettings.FIGHT)
		add_child(_players[i])
	for id: StringName in FILES:
		_streams[id] = FILES[id].map(func(file: String) -> AudioStream: return load(FOLDER + file))


func play(id: StringName, volume: float = 0.0, pitch: float = 1.0) -> void:
	var player: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % PLAYERS
	var number: int = _streams[id].size()
	var pick: int = 0 if number == 1 else (_last.get(id, 0) as int + randi_range(1, number - 1)) % number
	_last[id] = pick
	player.stream = _streams[id][pick]
	player.volume_db = VOLUME + volume
	player.pitch_scale = pitch * randf_range(0.95, 1.05)
	player.play()


## Everything the fight itself makes heard. The voices of the fighters are in Voices.
func on_event(event: Array) -> void:
	match event[0]:
		FightSim.Event.ROUND, FightSim.Event.FIGHT:
			play(&"bell", -4.0)
		FightSim.Event.SWING:
			var strong: bool = event[2] in Voices.SPECIALS
			if BASICS.has(event[2]):
				_play_from(BASICS, event[2])
			else:
				play(&"swing", -7.0 if strong else -12.0, 0.75 if strong else 1.1)
			if strong:
				_thrown[event[1]] = Move.Shot.NONE
				_special[event[1]] = _title(event[1], event[2])
				_play_from(MOVES, _special[event[1]])
		FightSim.Event.DASH:
			play(&"dash", -7.0, 1.0 if event[2] == 1 else 0.88)
		FightSim.Event.JUMP_AFTER:
			play(&"leap", -5.0)
		FightSim.Event.SHOT:
			_thrown[event[1]] = event[2]
			_play_from(SHOTS, event[2])
		FightSim.Event.HIT:
			_play_hit(event[4], event[5] == 1)
			if event[4] >= 4:
				_play_from(SHOT_HITS, _thrown[event[1]])
				if _thrown[event[1]] == Move.Shot.NONE and event[6] in Voices.SPECIALS:
					_play_from(MOVE_HITS, _title(event[1], event[6]))
			elif event[6] == Move.Id.PUNCH_3:
				play(&"launch", -3.0)
		FightSim.Event.THROW:
			play(&"heavy", -1.0, 0.8)
			play(&"land", -3.0, 0.85)
		FightSim.Event.COUNTER:
			play(&"wood", -4.0, 1.5)
			play(&"heavy", -2.0)
			_play_from(MOVE_HITS, _special[event[1]])
		FightSim.Event.REFLECT:
			play(&"swing", -4.0, 0.6)
			# What flies back still sounds like itself.
			_thrown[event[1]] = _thrown[1 - event[1]]
			play(&"wood", -4.0, 1.5)
		FightSim.Event.BLOCK:
			play(&"block", -7.0)
			if event.size() > 4 and event[4] == 1:
				play(&"clink", -4.0)
		FightSim.Event.ARMOR:
			play(&"wood", -3.0, 0.55)
		FightSim.Event.SHOTS_MEET:
			play(&"wood", -6.0, 1.25)
		FightSim.Event.LOCKED:
			play(&"block", -13.0, 1.6)
		FightSim.Event.ESCAPE:
			play(&"swing", -4.0, 1.4)
			play(&"hit", -10.0, 1.2)
		FightSim.Event.LAND:
			play(&"land", -5.0)
		FightSim.Event.SUPER:
			play(&"bell", -4.0, 0.6)
			_play_from(SUPERS, _title(event[1], event[2]))
		FightSim.Event.KNOCK_OUT:
			# The world stands still: one deep blow, then nothing, then the bell.
			for player: AudioStreamPlayer in _players:
				player.stop()
			play(&"ko")
			get_tree().create_timer(KO_SILENCE).timeout.connect(play.bind(&"bell", -8.0, 0.8))


func _play_from(list: Dictionary, key: Variant) -> void:
	if list.has(key):
		play(list[key][0], list[key][1])


func _title(who: int, move: int) -> StringName:
	return StringName(_sim.known_move(who, move).title) if _sim != null else &""


## Ranks: 1 and 2 are punches, 3 kicks, 4 specials, 5 Supers; attacks in the air have 0.
func _play_hit(rank: int, surprised: bool) -> void:
	if rank in [1, 2]:
		play(&"hit", -8.0, 1.12)
	elif rank < 4:
		play(&"hit", -5.0, 0.92)
		play(&"heavy", -10.0, 1.15)
	else:
		play(&"heavy", 0.0 if rank == 5 else -2.0, 0.75 if rank == 5 else 0.9)
		play(&"hit", -8.0, 0.8)
	if surprised:
		play(&"wood", -9.0, 1.7)


## Call every frame: the last ten seconds of a round can be heard, and the moves are known by name.
func watch(sim: FightSim) -> void:
	_sim = sim
	var second: int = ceili(sim.time_left / float(FightSim.TICKS))
	if sim.phase == FightSim.Phase.FIGHT and not sim.practice and second != _second and second <= 10 and second > 0:
		play(&"wood", -10.0, 2.0 if second > 3 else 2.5)
	_second = second
