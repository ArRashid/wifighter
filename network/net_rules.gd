class_name NetRules
extends RefCounted
## A short text that is equal on two devices only if their fights follow the same rules.
## It covers every number in sim/ and the result of a few played seconds, so a changed
## rule is noticed as well as a changed number.

const PLAYED_TICKS: int = 400

static var _known: String = ""


static func fingerprint() -> String:
	if _known == "":
		_known = calculate()
	return _known


static func calculate() -> String:
	var lines: PackedStringArray = []
	for script: Script in [FightSim, FighterState, ShotState, Move, FightInput]:
		_add_values(lines, script.get_script_constant_map())
	for id: StringName in Fighters.ALL:
		var def: FighterDef = Fighters.get_def(id)
		lines.append(id)
		_add_values(lines, _numbers_of(def))
		for list: Dictionary in [def.moves, def.powered]:
			var keys: Array = list.keys()
			keys.sort()
			for key: int in keys:
				lines.append(str(key))
				_add_values(lines, _numbers_of(list[key]))
	for first: StringName in Fighters.ALL:
		for second: StringName in Fighters.ALL:
			lines.append(_play(first, second))
	return "\n".join(lines).md5_text().left(12)


static func _numbers_of(thing: Object) -> Dictionary:
	var found: Dictionary = {}
	for property: Dictionary in thing.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			found[property["name"]] = thing.get(property["name"])
	return found


## Whole numbers and lists of them only: texts may differ, and objects have no stable text.
static func _add_values(lines: PackedStringArray, values: Dictionary) -> void:
	var keys: Array = values.keys().map(func(key: Variant) -> String: return str(key))
	keys.sort()
	for key: String in keys:
		var value: Variant = values[key]
		if value is int or value is bool or (value is Array and value.all(func(v: Variant) -> bool: return v is int)):
			lines.append("%s=%s" % [key, value])
		elif value is Dictionary and value.values().all(func(v: Variant) -> bool: return v is int):
			lines.append("%s=%s" % [key, value.values()])


## Both press buttons by a fixed rule, close together, with full power.
static func _play(first: StringName, second: StringName) -> String:
	var sim: FightSim = FightSim.new(first, second)
	var dice: int = 12345
	var bits: Array[int] = [0, 0]
	for i: int in PLAYED_TICKS:
		for k: int in 2:
			dice = (dice * 1103515245 + 12345) & 0x7fffffff
			bits[k] = (dice >> 12) & 511 if (dice >> 8) & 3 == 0 else bits[k] & ~FightInput.BUTTONS
		if i % 150 == 120:
			for fighter: FighterState in sim.fighters:
				fighter.power = FightSim.POWER_MAX
		sim.step(bits[0], bits[1])
	return str(sum(sim.save()))


## 32-bit sum of a saved fight (FNV-1a over whole numbers).
static func sum(data: PackedInt64Array) -> int:
	var result: int = 0x811c9dc5
	for value: int in data:
		result = ((result ^ (value & 0xffffffff)) * 0x01000193) & 0xffffffff
	return result
