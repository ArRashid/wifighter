class_name FightCase
extends TestCase
## Helpers to play a fight without a screen.

const F: GDScript = preload("res://sim/fight_input.gd")

var sim: FightSim
## Every event since the fight began.
var log: Array[Array] = []


func start(first: StringName = Fighters.MODI, second: StringName = Fighters.GANDHI, apart: int = 800,
		practice: bool = false) -> void:
	sim = FightSim.new(first, second, practice)
	log.clear()
	while sim.phase == FightSim.Phase.INTRO:
		step()
	# Every power is ready, unless a test is about the bars.
	sim.fill_bars(0)
	sim.fill_bars(1)
	place(-apart / 2, apart / 2)


func place(first: int, second: int) -> void:
	sim.fighters[0].x = first
	sim.fighters[1].x = second


func step(first: int = 0, second: int = 0, times: int = 1) -> void:
	for i: int in times:
		sim.step(first, second)
		log.append_array(sim.events.duplicate(true))


## Presses for one tick and lets go.
func tap(first: int, second: int = 0) -> void:
	step(first, second)
	step(first & ~FightInput.BUTTONS, second & ~FightInput.BUTTONS)


func count(event: FightSim.Event, player: int = -1) -> int:
	return log.filter(func(e: Array) -> bool: return e[0] == event and (player < 0 or e[1] == player)).size()


func until_event(event: FightSim.Event, first: int = 0, second: int = 0, limit: int = 400) -> bool:
	for i: int in limit:
		step(first, second)
		for happened: Array in sim.events:
			if happened[0] == event:
				return true
	failures.append("no event %s" % FightSim.Event.keys()[event])
	return false
