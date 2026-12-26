extends TestCase
## Flashes, dust, bands and the dark picture behind a Super: made once, used again, gone in time.

var _world: FightWorld
var _shaking: bool = PlaySettings.shaking


func after_each() -> void:
	PlaySettings.shaking = _shaking
	if _world != null:
		_world.queue_free()
	await tree.process_frame


func _open(sim: FightSim) -> void:
	_world = FightWorld.new()
	tree.root.add_child(_world)
	_world.setup(sim)


func _step(sim: FightSim, first: int = 0, second: int = 0, times: int = 1) -> void:
	for k: int in times:
		sim.step(first, second)
		for event: Array in sim.events:
			_world.react(sim, event)
		_world.show_state(sim, 1.0 / 60.0)


func test_blows_look_different() -> void:
	var seen: Dictionary[HitFlash.Kind, bool] = {}
	var def: FighterDef = Fighters.get_def(Fighters.MODI)
	for row: Array in [[Move.Id.PUNCH, HitFlash.Kind.LIGHT], [Move.Id.KICK, HitFlash.Kind.KICK], [Move.Id.PUNCH_3, HitFlash.Kind.LAUNCH],
			[Move.Id.KICK_2, HitFlash.Kind.HEAVY], [Move.Id.DASH_KICK, HitFlash.Kind.HEAVY], [Move.Id.SPECIAL, HitFlash.Kind.HEAVY]]:
		var move: Move = def.moves[row[0]]
		var kind: HitFlash.Kind = FightEffects.kind_of(move, row[0], move.rank, false)
		equal(kind, row[1], move.title)
		seen[kind] = true
		equal(FightEffects.kind_of(move, row[0], move.rank, true), HitFlash.Kind.COUNTER, "%s as an answer" % move.title)
	equal(seen.size(), 4, "kinds")


## A long fight must not add anything: new nodes make a phone stutter.
func test_everything_is_used_again() -> void:
	var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.RAHUL)
	_open(sim)
	var first: Computer = Computer.new(Computer.Level.HARD, 0, 3)
	var second: Computer = Computer.new(Computer.Level.HARD, 1, 4)
	var parts: int = _world.effects.find_children("*", "", true, false).size()
	var hits: int = 0
	for tick: int in 1800:
		_step(sim, first.input(sim), second.input(sim))
		hits += sim.events.filter(func(e: Array) -> bool: return e[0] in [FightSim.Event.HIT, FightSim.Event.BLOCK]).size()
	check(hits > 10, "%d blows" % hits)
	equal(_world.effects.find_children("*", "", true, false).size(), parts, "parts after the fight")


func test_dark_behind_a_super_only() -> void:
	var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.RAHUL, true)
	_open(sim)
	_step(sim, 0, 0, 5)
	check(not _world.effects._veil.visible, "clear in the fight")
	sim.fill_bars(0)
	_step(sim, FightInput.SUPER, 0)
	_step(sim, 0, 0, 5)
	check(_world.effects._veil.visible, "dark at the start of a Super")
	_step(sim, 0, 0, FightSim.SUPER_STOP)
	check(not _world.effects._veil.visible, "clear when the fight goes on")


func test_impact_picture_can_be_switched_off() -> void:
	for shaking: bool in [true, false]:
		PlaySettings.shaking = shaking
		var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.GANDHI)
		if _world != null:
			_world.free()
		_open(sim)
		_step(sim, 0, 0, FightSim.INTRO_TICKS)
		sim.fighters[0].x = -350
		sim.fighters[1].x = 350
		sim.fighters[1].health = 1
		_step(sim, FightInput.PUNCH, 0)
		var shown: int = 0
		for tick: int in 60:
			_step(sim)
			shown += int(_world.effects._veil.visible)
		check(sim.fighters[1].health == 0, "beaten")
		equal(shown, EffectVeil.IMPACT[1] if shaking else 0, "pictures with shaking %s" % shaking)


func test_band_follows_a_basic_blow() -> void:
	var sim: FightSim = FightSim.new(Fighters.RAHUL, Fighters.GANDHI, true)
	sim.fighters[1].x = 3000
	_open(sim)
	_step(sim, 0, 0, 10)
	var seen: int = 0
	_step(sim, FightInput.KICK, 0)
	for tick: int in 60:
		_step(sim)
		seen += int(_world.effects._trails[0].visible)
	check(seen >= 4 and seen < 30, "band seen for %d pictures" % seen)
	check(not _world.effects._trails[0].visible, "gone")
	check(not _world.effects._trails[1].visible, "none at the other")


## Gandhi Ji sends the reporters back: a move of the other that he does not have himself.
func test_a_power_sent_back_is_heard_and_seen() -> void:
	var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.GANDHI)
	_open(sim)
	var sounds: Sounds = Sounds.new()
	var voices: Voices = Voices.new()
	for node: Node in [sounds, voices]:
		_world.add_child(node)
	sounds.watch(sim)
	for id: int in [Move.Id.SPECIAL_BACK, Move.Id.SPECIAL_CROWD]:
		var hit: Array = [FightSim.Event.HIT, 1, 0, 20, sim.defs[0].moves[id].rank, 0, id]
		_world.react(sim, hit)
		sounds.on_event(hit)
		voices.on_event(sim, hit)
	equal(sim.known_move(1, Move.Id.SPECIAL_BACK).title, "Godi Media", "found at the other")
