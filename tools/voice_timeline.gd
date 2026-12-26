extends SceneTree
## Plays whole matches of the computer against itself without sound and writes down who says what:
## godot --headless --path . --script tools/voice_timeline.gd -- <matches> <out.json>
## Every fourth match starts each round with full power, because computers seldom use the Super.

const FRAME: float = 1.0 / 60.0


class Ear extends Sounds:
	var rows: Array = []
	var now: float = 0.0

	func play(id: StringName, volume: float = 0.0, pitch: float = 1.0) -> void:
		super(id, volume, pitch)
		var player: AudioStreamPlayer = _players[(_next + PLAYERS - 1) % PLAYERS]
		rows.append({t = now, file = player.stream.resource_path, db = player.volume_db, pitch = player.pitch_scale})


func _initialize() -> void:
	await process_frame
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var all: Array = []
	for k: int in int(arguments[0]):
		all.append(await _match(k))
	FileAccess.open(arguments[1], FileAccess.WRITE).store_string(JSON.stringify(all))
	quit()


func _match(k: int) -> Dictionary:
	var voices: Voices = Voices.new()
	var ear: Ear = Ear.new()
	root.add_child(voices)
	root.add_child(ear)
	voices.set_process(false) # This tool moves the time.
	voices._random.seed = k + 1
	voices.reset()
	var start: float = voices._now
	var rows: Array = []
	voices.started.connect(func(moment: StringName, clip: StringName, who: int, seconds: float) -> void:
		rows.append({t = voices._now - start, end = voices._now - start + seconds, clip = clip, who = who,
			words = clip in Voices.TEXTS, cut = false, moment = moment,
			db = voices._throats[voices._throat[who]].volume_db if clip not in Voices.TEXTS else voices._mouth.volume_db,
			pitch = voices._throats[voices._throat[who]].pitch_scale if clip not in Voices.TEXTS else voices._mouth.pitch_scale}))
	voices.stopped.connect(func(clip: StringName, who: int) -> void:
		for i: int in range(rows.size() - 1, -1, -1):
			if rows[i].clip == clip and rows[i].who == who:
				rows[i].cut = true
				rows[i].end = voices._now - start
				return)
	var ids: Array[StringName] = Fighters.ALL
	var sim: FightSim = FightSim.new(ids[k % 4], ids[(k + 1 + k / 4) % 4])
	var level: int = k % 3
	var players: Array[Computer] = [Computer.new(level, 0, k * 2 + 1), Computer.new(level, 1, k * 2 + 2)]
	var events: Array = []
	var phases: Array = []
	var duck: Array = []
	var last_phase: int = -1
	var hear: Callable = func() -> void:
		for event: Array in sim.events:
			voices.on_event(sim, event)
			ear.on_event(event)
			events.append([voices._now - start, FightSim.Event.keys()[event[0]]] + event.slice(1))
	hear.call()
	var after: int = 0
	while after < 900: # The result stays on the screen for some time.
		if sim.phase == FightSim.Phase.MATCH_END or sim.tick > 40000:
			after += 1
		else:
			if k % 4 == 3 and sim.phase == FightSim.Phase.INTRO:
				for fighter: FighterState in sim.fighters:
					fighter.power = FightSim.POWER_MAX
			sim.step(players[0].input(sim), players[1].input(sim))
			hear.call()
			ear.watch(sim)
		if sim.phase != last_phase:
			last_phase = sim.phase
			phases.append([voices._now - start, last_phase])
		duck.append(snappedf(voices._duck, 0.01))
		voices._process(FRAME)
		ear.now = voices._now - start
	var result: Dictionary = {events = events, rows = rows, phases = phases, ids = [sim.defs[0].id, sim.defs[1].id],
		effects = ear.rows, duck = duck}
	voices.queue_free()
	ear.queue_free()
	await process_frame
	return result
