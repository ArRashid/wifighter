class_name Profile
extends RefCounted
## What the player has done on this device: level, title, achievements, skill with each fighter.
## It never changes a fight: whoever starts today fights with the same strength.

const FILE: String = "user://profile.cfg"
## Level from which a title is worn.
const TITLES: Dictionary[int, String] = {
	1: "Naya Khiladi", 3: "Galli Ka Sher", 5: "Mohalle Ka Hero", 8: "Zilla Champion",
	12: "Breaking News", 16: "Prime Time Star", 20: "Maha-Sangram Vijeta",
}
## Wins with a fighter for each star.
const STARS: Array[int] = [1, 3, 8, 15, 30]
const XP_FIGHT: int = 25
const XP_WIN: Array[int] = [35, 60, 100] # Easy, Medium, Hard
const XP_FRIEND_WIN: int = 80
const XP_ACHIEVEMENT: int = 50
## [name, how to get it, what is counted, how many]
const ACHIEVEMENTS: Array[Array] = [
	["Pehli Jeet", "Win your first fight.", &"wins", 1],
	["Student", "Finish Learn to Fight.", &"lessons", 1],
	["Connect Karo", "Finish a friend battle.", &"friend_fights", 1],
	["Dosti Mein Jeet", "Win 5 friend battles.", &"friend_wins", 5],
	["Deewar", "Block 50 attacks.", &"blocks", 50],
	["Ekdum Sahi", "Do 10 perfect blocks.", &"perfects", 10],
	["Combo Raja", "Land a combo of 6 hits.", &"best_combo", 6],
	["Super Hit", "Use 10 Supers.", &"supers", 10],
	["Khel Khatam", "Do 5 finishers.", &"finishers", 5],
	["Pakad Liya", "Throw 15 times.", &"throws", 15],
	["Chhoot Gaye", "Escape 5 grabs.", &"escapes", 5],
	["Ek Kharonch Nahi", "Win a round unhurt.", &"flawless", 1],
	["Lagataar", "Win 5 fights in a row.", &"best_streak", 5],
	["Mushkil Aasaan", "Beat Hard 3 times.", &"hard_wins", 3],
	["Sab Ke Saath", "Win with every fighter.", &"fighters_won", 5],
	["Maha Yoddha", "Win 50 fights.", &"wins", 50],
]

static var numbers: Dictionary[StringName, int] = {}
## Fighter -> [fights, wins]
static var fighters: Dictionary[StringName, Array] = {}

static var _loaded: bool = false
## Of the fight that is going on; an unfinished one does not count.
static var _now: Dictionary[StringName, int] = {}


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var file: ConfigFile = ConfigFile.new()
	if not PlaySettings.remember or file.load(FILE) != OK:
		return # Nobody has played here yet.
	for key: String in file.get_section_keys("numbers") if file.has_section("numbers") else PackedStringArray():
		numbers[StringName(key)] = maxi(0, int(file.get_value("numbers", key, 0)))
	for key: String in file.get_section_keys("fighters") if file.has_section("fighters") else PackedStringArray():
		var pair: Variant = file.get_value("fighters", key)
		if pair is Array and (pair as Array).size() == 2:
			fighters[StringName(key)] = [maxi(0, int(pair[0])), maxi(0, int(pair[1]))]


static func save() -> void:
	if not PlaySettings.remember:
		return
	var file: ConfigFile = ConfigFile.new()
	for key: StringName in numbers:
		file.set_value("numbers", key, numbers[key])
	for key: StringName in fighters:
		file.set_value("fighters", key, fighters[key])
	if file.save(FILE) != OK:
		push_warning("The profile could not be saved.")


static func number(key: StringName) -> int:
	return numbers.get(key, 0)


# --- Reading ----------------------------------------------------------------

## Experience that level `level` needs to reach the next one.
static func need(level: int) -> int:
	return 60 + 40 * level


## [level, experience in this level, experience it needs]
static func rank() -> Array[int]:
	var left: int = number(&"xp")
	var level: int = 1
	while left >= need(level):
		left -= need(level)
		level += 1
	return [level, left, need(level)]


static func title(level: int) -> String:
	var found: String = ""
	for from: int in TITLES:
		if level >= from:
			found = TITLES[from]
	return found


static func stars(id: StringName) -> int:
	var wins: int = fighters.get(id, [0, 0])[1]
	return STARS.filter(func(need_wins: int) -> bool: return wins >= need_wins).size()


static func has(achievement: Array) -> bool:
	return number(achievement[2]) >= achievement[3]


# --- During a fight ----------------------------------------------------------

static func begin() -> void:
	load_once()
	_now.clear()


static func _add(key: StringName, amount: int = 1) -> void:
	_now[key] = _now.get(key, 0) + amount


## Give it every event once. `own` is the fighter of the person at this device.
static func note(event: Array, own: int, sim: FightSim) -> void:
	var who: int = event[1]
	match event[0]:
		FightSim.Event.HIT, FightSim.Event.THROW:
			if who == own:
				_now[&"combo"] = maxi(_now.get(&"combo", 0), sim.fighters[1 - own].combo)
				if event[0] == FightSim.Event.THROW:
					_add(&"throws")
		FightSim.Event.BLOCK:
			if who != own:
				_add(&"blocks")
				_add(&"perfects", event[4])
		FightSim.Event.ESCAPE:
			if who == own:
				_add(&"escapes")
		FightSim.Event.SUPER:
			if who == own:
				_add(&"supers")
		FightSim.Event.FINISHER:
			if who == own:
				_add(&"finishers")
		FightSim.Event.ROUND_WON:
			if who == own and sim.fighters[own].health >= sim.defs[own].health:
				_add(&"flawless")


## Counts the fight and saves. Returns what to show: {xp, level, before, new: achievements}
static func finish(winner: int, own: int, id: StringName, with_friend: bool, level: int) -> Dictionary:
	var won: bool = winner == own
	var xp: int = XP_FIGHT
	if won:
		xp += XP_FRIEND_WIN if with_friend else XP_WIN[level]
	_now[&"fights"] = 1
	_now[&"wins"] = int(won)
	if with_friend:
		_now[&"friend_fights"] = 1
		_now[&"friend_wins"] = int(won)
	elif level == Computer.Level.HARD:
		_now[&"hard_wins"] = int(won)
	var row: Array = fighters.get(id, [0, 0])
	fighters[id] = [row[0] + 1, row[1] + int(won)]
	numbers[&"best_combo"] = maxi(number(&"best_combo"), _now.get(&"combo", 0))
	_now.erase(&"combo")
	numbers[&"streak"] = number(&"streak") + 1 if won else 0
	numbers[&"best_streak"] = maxi(number(&"best_streak"), number(&"streak"))
	return _settle(xp)


static func finish_lesson() -> Dictionary:
	_now.clear()
	_now[&"lessons"] = 1
	return _settle(XP_FIGHT if number(&"lessons") == 0 else 0)


static func _settle(xp: int) -> Dictionary:
	var before: int = rank()[0]
	for key: StringName in _now:
		numbers[key] = number(key) + _now[key]
	_now.clear()
	numbers[&"fighters_won"] = fighters.values().filter(func(row: Array) -> bool: return row[1] > 0).size()
	var fresh: Array[Array] = []
	for k: int in ACHIEVEMENTS.size():
		var mark: StringName = StringName("got_%s" % ACHIEVEMENTS[k][0])
		if has(ACHIEVEMENTS[k]) and number(mark) == 0:
			numbers[mark] = 1
			fresh.append(ACHIEVEMENTS[k])
			xp += XP_ACHIEVEMENT
	numbers[&"xp"] = number(&"xp") + xp
	save()
	return {xp = xp, level = rank()[0], before = before, new = fresh}
