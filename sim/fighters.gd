class_name Fighters
extends RefCounted
## The list of fighters and their numbers. Tune the balance here.

const MODI: StringName = &"modi"
const GANDHI: StringName = &"gandhi"
const RAHUL: StringName = &"rahul"
const KEJRIWAL: StringName = &"kejriwal"
const ALL: Array[StringName] = [MODI, GANDHI, RAHUL, KEJRIWAL]

static var _defs: Dictionary[StringName, FighterDef] = {}


static func get_def(id: StringName) -> FighterDef:
	if _defs.is_empty():
		_defs[MODI] = _modi()
		_defs[GANDHI] = _gandhi()
		_defs[RAHUL] = _rahul()
		_defs[KEJRIWAL] = _kejriwal()
	return _defs[id]


## Strong and direct: big damage, slow to recover.
static func _modi() -> FighterDef:
	var def: FighterDef = FighterDef.new()
	def.id = MODI
	def.title = "Modi Ji"
	def.finisher = "NOTE BANDI!"
	_add_basics(def, 100, 0)
	def.add(Move.Id.SPECIAL, "Mic Drop", {
		rank = 4, startup = 16, active = 1, recovery = 29, damage = 80, hit_stun = 24,
		block_stun = 17, push = 80, low = 750, high = 1350,
		shot = Move.Shot.WAVE, shot_speed = 85,
		power = {startup = 13, damage = 65, shot_speed = 120, shot_half = 380, shot_hits = 2, knocks_down = true},
	})
	def.add(Move.Id.SPECIAL_FORWARD, "Jhappi Grab", {
		rank = 4, level = Move.Level.THROW, startup = 23, active = 12, recovery = 30,
		damage = 150, reach = 720, low = 300, high = 1500, rush = 76,
		power = {rush = 105, damage = 190, armor_from = 1, armor_to = 35},
	})
	def.add(Move.Id.SPECIAL_DOWN, "56-inch Chest", {
		rank = 4, startup = 14, active = 6, recovery = 25, damage = 107, hit_stun = 24,
		block_stun = 15, push = 100, reach = 850, low = 500, high = 1500, rush = 40,
		knocks_down = true, armor_from = 3, armor_to = 20,
		power = {damage = 140, armor_from = 1, armor_hits = 3, rush = 60},
	})
	def.add(Move.Id.SUPER, "Surprise Landing", {
		rank = 5, startup = 62, active = 5, recovery = 48, damage = 320, block_stun = 24,
		push = 110, reach = 800, low = 0, high = 1900, knocks_down = true, lift = 90,
		landing = true,
	})
	return def


## Patient: longer reach and answers to everything, but less damage.
static func _gandhi() -> FighterDef:
	var def: FighterDef = FighterDef.new()
	def.id = GANDHI
	def.title = "Gandhi Ji"
	def.finisher = "AHIMSA!"
	def.walk = 48
	def.walk_back = 41
	def.half_width = 260
	_add_basics(def, 85, 100)
	def.add(Move.Id.SPECIAL, "Salt Wave", {
		rank = 4, level = Move.Level.LOW, startup = 17, active = 1, recovery = 26, damage = 65,
		hit_stun = 24, block_stun = 16, push = 70, low = 0, high = 420, knocks_down = true,
		shot = Move.Shot.SALT, shot_speed = 70, shot_half = 260,
		power = {startup = 14, damage = 55, shot_hits = 2, shot_speed = 95, shot_half = 340},
	})
	def.add(Move.Id.SPECIAL_FORWARD, "Lathi Sweep", {
		rank = 4, level = Move.Level.LOW, startup = 20, active = 4, recovery = 28, damage = 80,
		block_stun = 14, push = 60, reach = 1650, low = 0, high = 420, knocks_down = true,
		power = {startup = 15, damage = 110, reach = 1950, recovery = 26},
	})
	def.add(Move.Id.SPECIAL_DOWN, "Charkha Shield", {
		rank = 4, startup = 34, active = 0, recovery = 12, damage = 110,
		counter_from = 4, counter_to = 34,
		power = {counter_from = 1, counter_to = 44, startup = 44, damage = 150},
	})
	def.add(Move.Id.SUPER, "Dandi March", {
		rank = 5, startup = 12, active = 1, recovery = 40, damage = 66, hit_stun = 26,
		block_stun = 18, push = 60, low = 0, high = 1250, knocks_down = true,
		shot = Move.Shot.CROWD, shot_speed = 95, shot_half = 700, shot_hits = 5,
	})
	return def


## Fast: always running in, but every hit is small and his mistakes are long.
static func _rahul() -> FighterDef:
	var def: FighterDef = FighterDef.new()
	def.id = RAHUL
	def.title = "Rahul Ji"
	def.finisher = "KHATAM! TATA!"
	def.walk = 54
	def.walk_back = 42
	def.half_width = 270
	_add_basics(def, 107, 50)
	def.add(Move.Id.SPECIAL, "Aloo Toss", {
		rank = 4, startup = 14, active = 1, recovery = 28, damage = 77, hit_stun = 23,
		block_stun = 15, push = 65, low = 700, high = 1200,
		shot = Move.Shot.POTATO, shot_speed = 112, shot_half = 170,
		power = {startup = 11, damage = 71, shot_speed = 135, shot_hits = 2, knocks_down = true},
	})
	def.add(Move.Id.SPECIAL_FORWARD, "Bharat Jodo Dash", {
		rank = 4, startup = 15, active = 10, recovery = 26, damage = 111, hit_stun = 24,
		block_stun = 14, push = 95, reach = 780, low = 500, high = 1450, rush = 92,
		power = {rush = 118, damage = 152, knocks_down = true, armor_from = 1, armor_to = 22},
	})
	def.add(Move.Id.SPECIAL_DOWN, "Escape Velocity", {
		rank = 4, startup = 6, active = 9, recovery = 40, damage = 129, hit_stun = 26,
		block_stun = 13, push = 70, reach = 820, low = 500, high = 2400,
		knocks_down = true, lift = 95,
		power = {damage = 175, lift = 125, armor_from = 1, armor_to = 24},
	})
	def.add(Move.Id.SUPER, "Sona Machine", {
		rank = 5, startup = 18, active = 1, recovery = 44, damage = 67, hit_stun = 26,
		block_stun = 18, push = 50, low = 0, high = 1500, knocks_down = true,
		shot = Move.Shot.GOLD, shot_speed = 100, shot_half = 520, shot_hits = 6,
	})
	return def


## Fills the studio with trouble and sits everything out; weak when the opponent is close.
static func _kejriwal() -> FighterDef:
	var def: FighterDef = FighterDef.new()
	def.id = KEJRIWAL
	def.title = "Kejriwal Ji"
	def.finisher = "SAB MILE HUE HAIN JI!"
	def.walk = 48
	def.walk_back = 39
	def.half_width = 250
	_add_basics(def, 106, 70)
	def.add(Move.Id.SPECIAL, "Khaansi Cloud", {
		rank = 4, startup = 19, active = 1, recovery = 24, damage = 79, hit_stun = 26,
		block_stun = 18, push = 60, low = 600, high = 1600,
		shot = Move.Shot.COUGH, shot_speed = 38, shot_half = 400,
		power = {startup = 16, damage = 63, shot_speed = 34, shot_half = 560, shot_hits = 3},
	})
	def.add(Move.Id.SPECIAL_FORWARD, "Jhaadu Sweep", {
		rank = 4, level = Move.Level.LOW, startup = 17, active = 5, recovery = 27, damage = 102,
		block_stun = 13, push = 70, reach = 1350, low = 0, high = 420, rush = 14, knocks_down = true,
		power = {startup = 13, damage = 138, reach = 1650},
	})
	def.add(Move.Id.SPECIAL_DOWN, "Dharna", {
		rank = 4, startup = 30, active = 6, recovery = 22, damage = 154, hit_stun = 26,
		block_stun = 15, push = 100, reach = 920, low = 300, high = 1700, knocks_down = true,
		armor_from = 4, armor_to = 34, armor_hits = 3,
		power = {damage = 198, armor_from = 1, armor_hits = 5},
	})
	def.add(Move.Id.SUPER, "Free Bijli", {
		rank = 5, startup = 16, active = 1, recovery = 42, damage = 84, hit_stun = 26,
		block_stun = 18, push = 55, low = 0, high = 1900, knocks_down = true,
		shot = Move.Shot.BOLT, shot_speed = 105, shot_half = 480, shot_hits = 5,
	})
	return def


## `strength` is a percentage, `longer` is added to the reach of the basic attacks.
static func _add_basics(def: FighterDef, strength: int, longer: int) -> void:
	def.add(Move.Id.PUNCH, "Punch", {
		rank = 1, startup = 5, active = 3, recovery = 9, damage = 35 * strength / 100,
		hit_stun = 17, block_stun = 11, push = 45, reach = 880 + longer, rush = 12,
	})
	def.add(Move.Id.PUNCH_2, "Second punch", {
		rank = 2, startup = 6, active = 3, recovery = 13, damage = 45 * strength / 100,
		hit_stun = 20, block_stun = 13, push = 45, reach = 950 + longer, rush = 22,
	})
	def.add(Move.Id.KICK, "Kick", {
		rank = 3, startup = 9, active = 4, recovery = 17, damage = 75 * strength / 100,
		hit_stun = 24, block_stun = 14, push = 75, reach = 1120 + longer, low = 650, high = 1350, rush = 18,
	})
	def.add(Move.Id.LOW_PUNCH, "Low punch", {
		rank = 1, startup = 5, active = 3, recovery = 10, damage = 30 * strength / 100,
		hit_stun = 16, block_stun = 11, push = 45, reach = 840 + longer, low = 500, high = 950,
	})
	def.add(Move.Id.LOW_KICK, "Low kick", {
		rank = 3, level = Move.Level.LOW, startup = 8, active = 4, recovery = 16,
		damage = 60 * strength / 100, hit_stun = 23, block_stun = 13, push = 65,
		reach = 1080 + longer, low = 0, high = 400,
	})
	def.add(Move.Id.AIR_PUNCH, "Air punch", {
		level = Move.Level.HIGH, startup = 5, active = 8, recovery = 20, damage = 50 * strength / 100,
		hit_stun = 22, block_stun = 13, push = 45, reach = 780 + longer, low = 0, high = 1100,
	})
	def.add(Move.Id.AIR_KICK, "Air kick", {
		level = Move.Level.HIGH, startup = 7, active = 8, recovery = 20, damage = 70 * strength / 100,
		hit_stun = 25, block_stun = 15, push = 55, reach = 900 + longer, low = -150, high = 900,
	})
	def.add(Move.Id.GRAB, "Grab", {
		level = Move.Level.THROW, startup = 5, active = 2, recovery = 24, damage = 120,
		reach = 700, low = 300, high = 1500,
	})
