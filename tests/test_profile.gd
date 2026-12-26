extends TestCase
## Levels, achievements, skill. Nothing here may touch the player's real file.

var _numbers: Dictionary[StringName, int]
var _fighters: Dictionary[StringName, Array]


func _fresh() -> FightSim:
	PlaySettings.remember = false
	Profile.load_once()
	_numbers = Profile.numbers.duplicate()
	_fighters = Profile.fighters.duplicate()
	Profile.numbers.clear()
	Profile.fighters.clear()
	Profile.begin()
	return FightSim.new(Fighters.MODI, Fighters.GANDHI)


func _restore() -> void:
	Profile.numbers = _numbers
	Profile.fighters = _fighters


func test_first_win() -> void:
	var sim: FightSim = _fresh()
	Profile.note([FightSim.Event.BLOCK, 1, 0, 0, 1], 0, sim)
	Profile.note([FightSim.Event.BLOCK, 0, 1, 0, 1], 0, sim)
	var gain: Dictionary = Profile.finish(0, 0, Fighters.MODI, false, Computer.Level.HARD)
	equal(Profile.number(&"blocks"), 1, "only own blocks")
	equal(Profile.number(&"perfects"), 1, "own perfect block")
	equal(Profile.number(&"hard_wins"), 1, "hard win")
	equal((gain.new as Array).map(func(row: Array) -> String: return row[0]), ["Pehli Jeet"], "new achievement")
	equal(gain.xp, 25 + 100 + 50, "experience")
	equal(gain.level, 2, "level")
	equal(Profile.stars(Fighters.MODI), 1, "star")
	equal((Profile.finish(1, 0, Fighters.MODI, true, 0).new as Array).size(), 1, "friend battle; nothing twice")
	equal([Profile.number(&"streak"), Profile.number(&"best_streak")], [0, 1], "streak ends")
	_restore()


func test_unfinished_fight_does_not_count() -> void:
	var sim: FightSim = _fresh()
	Profile.note([FightSim.Event.SUPER, 0], 0, sim)
	Profile.begin()
	Profile.finish(1, 0, Fighters.MODI, false, 0)
	equal(Profile.number(&"supers"), 0, "supers")
	_restore()


func test_titles_and_levels_go_up() -> void:
	_fresh()
	equal(Profile.rank(), [1, 0, 100] as Array[int], "start")
	equal(Profile.title(1), "Naya Khiladi", "first title")
	equal(Profile.title(99), Profile.TITLES[20], "last title")
	Profile.numbers[&"xp"] = 100 + 140 + 5
	equal(Profile.rank(), [3, 5, 180] as Array[int], "level 3")
	_restore()
