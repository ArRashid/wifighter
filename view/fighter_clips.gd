class_name FighterClips
extends RefCounted
## The moves of all fighters: which clip there is for a name of art_source/CONTRACT.md,
## and when it hits. A clip is looked for in fight_moves_2.glb and fight_moves.glb first; what is not in there
## comes from the free stand-ins below. Delete the stand-ins when all clips are made.

const MOVES: String = "res://assets/characters/fight_moves.glb"
const TIMING: String = "res://assets/characters/fight_moves.json"
## Special moves of version 1.2; the file may be missing. A clip in here goes before one of the same name above.
const MOVES_2: String = "res://assets/characters/fight_moves_2.glb"
const TIMING_2: String = "res://assets/characters/fight_moves_2.json"
const STANDIN_1: String = "res://assets/characters/standin_ual1.glb"
const STANDIN_2: String = "res://assets/characters/standin_ual2.glb"
const RATE: float = 60.0
## A foot that stands flat in the clips points down this far in radians, because rest poses hold it level.
const FLAT: float = 0.536
## His own version `<name>_<id>` repeats like the common clip.
const LOOPS: Array[StringName] = [
	&"idle", &"walk_forward", &"walk_back", &"crouch", &"block", &"block_low", &"dizzy", &"lie",
	&"held", &"pray", &"sorry", &"talk", &"charkha",
]
## Used instead when neither place has the clip. Everything ends at `idle`.
const INSTEAD: Dictionary[StringName, StringName] = {
	&"idle_gandhi": &"idle", &"walk_back": &"walk_forward", &"crouch_down": &"crouch", &"block_low": &"crouch",
	&"block_hit": &"block", &"hit_low": &"hit_high", &"hit_heavy": &"hit_high", &"hit_body": &"hit_low",
	&"throw": &"grab", &"held_grab": &"held", &"punch_2": &"punch",
	&"low_punch": &"punch", &"low_kick": &"kick", &"air_punch": &"punch", &"air_kick": &"kick",
	&"grab": &"punch", &"mic_drop": &"punch_2", &"jhappi": &"grab", &"chest": &"grab", &"salt": &"low_punch",
	&"lathi": &"low_kick", &"dandi": &"punch_2", &"landing_up": &"jump_start", &"landing_down": &"jump_land",
	&"hug_squeeze": &"grab", &"sorry": &"dizzy", &"held": &"dizzy", &"lie": &"fall", &"land": &"lie", &"jump_start": &"crouch",
	&"jump": &"idle", &"win_modi": &"talk", &"win_gandhi": &"pray", &"intro_modi": &"idle", &"intro_gandhi": &"idle_gandhi",
	&"aloo": &"mic_drop", &"dash": &"jhappi", &"dash_hit": &"chest", &"escape_up": &"landing_up", &"machine": &"mic_drop", &"wink": &"talk",
	&"cough": &"mic_drop", &"jhaadu": &"low_kick", &"dharna": &"chest", &"bijli": &"mic_drop", &"sab_mile": &"talk",
	&"uppercut": &"punch_2", &"spin_kick": &"kick", &"dash_punch": &"punch_2", &"flying_kick": &"kick", &"dash_forward": &"walk_forward",
	&"dash_back": &"walk_back", &"godi_media": &"mic_drop", &"bhakt": &"dandi", &"penalty": &"kick", &"scooty": &"dash", &"cholbe_na": &"chest",
	&"khela": &"kick", &"hamba": &"talk", &"win_mamata": &"win_modi", &"intro_mamata": &"idle",
	&"launch": &"fall", &"fall_spin": &"fall", &"fall_fold": &"fall", &"fall_out": &"fall", &"fall_again": &"fall", &"chase": &"jump", &"chase_start": &"jump_start",
	&"hit_spin": &"hit_heavy", &"win_rahul": &"win_modi", &"win_kejriwal": &"win_modi",
}
## Name -> file, clip in it, first and last frame (-1: all of it), then for attacks `hit` and
## `hold`, both counted like the clip. `kick`: a leg is put to this height, as the library has no
## kicks. `back`: played backwards. `still`: without its own way.
const STANDINS: Dictionary[StringName, Dictionary] = {
	&"idle": {file = 1, clip = "Punch_Enter", first = 50, last = 51},
	&"idle_gandhi": {file = 1, clip = "Sword_Idle"},
	&"walk_forward": {file = 1, clip = "Walk"},
	&"walk_back": {file = 1, clip = "Walk", back = true},
	&"crouch": {file = 1, clip = "Crouch_Idle"},
	&"block": {file = 2, clip = "Idle_Shield"},
	&"block_low": {file = 1, clip = "Crouch_Idle"},
	&"dizzy": {file = 2, clip = "Zombie_Idle"},
	&"held": {file = 2, clip = "Idle_No"},
	&"pray": {file = 2, clip = "Idle_FoldArms"},
	&"sorry": {file = 2, clip = "Zombie_Idle"},
	&"talk": {file = 1, clip = "Idle_Talking"},
	&"jump_start": {file = 2, clip = "NinjaJump_Start", first = 0, last = 5},
	&"jump": {file = 2, clip = "NinjaJump_Start", first = 5, last = 40},
	&"jump_land": {file = 2, clip = "NinjaJump_Land", first = 8, last = 70},
	&"hit_high": {file = 1, clip = "Hit_Head"},
	&"hit_low": {file = 1, clip = "Hit_Chest"},
	&"hit_heavy": {file = 1, clip = "Hit_Chest"},
	&"block_hit": {file = 2, clip = "Shield_OneShot", first = 14, last = 34},
	&"fall": {file = 2, clip = "Hit_Knockback", first = 0, last = 40},
	&"lie": {file = 2, clip = "LayToIdle", first = 0, last = 1},
	&"get_up": {file = 2, clip = "LayToIdle", first = 0, last = 88},
	&"win_modi": {file = 1, clip = "Dance"},
	&"win_gandhi": {file = 2, clip = "Yes"},
	&"intro_modi": {file = 1, clip = "Punch_Enter"},
	&"intro_gandhi": {file = 2, clip = "Yes"},
	&"punch": {file = 1, clip = "Punch_Jab", first = 4, hit = 12, hold = 20, last = 46},
	&"punch_2": {file = 1, clip = "Punch_Cross", first = 6, hit = 20, hold = 30, last = 56},
	&"kick": {file = 1, clip = "Punch_Cross", first = 6, hit = 20, hold = 30, last = 56, kick = 1.05},
	&"low_punch": {file = 2, clip = "Melee_Hook", first = 11, hit = 17, hold = 20, last = 27, still = true},
	&"low_kick": {file = 1, clip = "Crouch_Idle", first = 0, hit = 10, hold = 14, last = 34, kick = 0.14},
	&"air_punch": {file = 2, clip = "Sword_Regular_B", first = 6, hit = 14, hold = 20, last = 31, still = true},
	&"air_kick": {file = 2, clip = "NinjaJump_Start", first = 12, hit = 20, hold = 28, last = 50, kick = 0.65},
	&"grab": {file = 1, clip = "Spell_Simple_Shoot", first = 0, hit = 8, hold = 14, last = 29},
	&"mic_drop": {file = 2, clip = "OverhandThrow", first = 4, hit = 25, hold = 32, last = 76},
	&"jhappi": {file = 2, clip = "Shield_Dash_RM", first = 5, hit = 16, hold = 30, last = 62, still = true},
	&"hug_squeeze": {file = 1, clip = "Push"},
	&"chest": {file = 2, clip = "Shield_Dash_RM", first = 0, hit = 9, hold = 20, last = 60, still = true},
	&"landing_up": {file = 2, clip = "NinjaJump_Start", first = 0, hit = 5, hold = 9, last = 30},
	&"landing_down": {file = 2, clip = "NinjaJump_Land", first = 0, hit = 9, hold = 20, last = 72},
	&"salt": {file = 2, clip = "Farm_Harvest", first = 12, hit = 80, hold = 90, last = 130},
	&"lathi": {file = 2, clip = "Sword_Regular_B", first = 0, hit = 14, hold = 18, last = 31, still = true},
	&"charkha": {file = 1, clip = "Push"},
	&"dandi": {file = 1, clip = "Spell_Simple_Shoot", first = 0, hit = 8, hold = 14, last = 29},
}


static var _bones: Array[StringName] = []
static var _clips: Dictionary[StringName, FighterClip] = {}
static var _loaded: bool = false


## All bones of the profile; clips and models share their order.
static func bones() -> Array[StringName]:
	if _bones.is_empty():
		var profile: SkeletonProfileHumanoid = SkeletonProfileHumanoid.new()
		for i: int in profile.bone_size:
			_bones.append(profile.get_bone_name(i))
	return _bones


## Null only if there is not a single clip in the project.
static func find(name: StringName) -> FighterClip:
	if not _loaded:
		_load_all()
	var wanted: StringName = name
	while not _clips.has(wanted):
		if wanted == &"idle":
			return null
		wanted = INSTEAD.get(wanted, &"idle")
	return _clips[wanted]


## The clip exists under this very name.
static func has(name: StringName) -> bool:
	if not _loaded:
		_load_all()
	return _clips.has(name)


## Place in an attack's clip for a tick of the move: `hit` at `first_hit`, `hold` at `last_hit`,
## the end at `last`. Power can shorten the start while it is running: `ramp` is the tick of that
## and `before` the first hit without power, so that the arm speeds up instead of jumping.
static func attack_time(clip: FighterClip, tick: float, first_hit: float, last_hit: float, last: float,
		ramp: float = 0.0, before: float = 0.0) -> float:
	if tick < first_hit:
		if ramp <= 0.0 or ramp >= first_hit or before <= 0.0:
			return clip.hit * tick / first_hit
		var start: float = clip.hit * ramp / before
		if tick <= ramp:
			return clip.hit * tick / before
		return lerpf(start, clip.hit, (tick - ramp) / (first_hit - ramp))
	if tick <= last_hit:
		return lerpf(clip.hit, clip.hold, (tick - first_hit) / maxf(1.0, last_hit - first_hit)) if last_hit > first_hit else clip.hit
	return lerpf(clip.hold, clip.length, clampf((tick - last_hit) / maxf(1.0, last - last_hit), 0.0, 1.0))


## Forgets everything, for tests and after new files.
static func reload() -> void:
	_clips.clear()
	_loaded = false


static func _load_all() -> void:
	_loaded = true
	_load_made(MOVES, TIMING)
	_load_made(MOVES_2, TIMING_2)
	var files: Array[Dictionary] = [{}, {}, {}]
	for name: StringName in STANDINS:
		if _clips.has(name):
			continue
		var entry: Dictionary = STANDINS[name]
		var file: int = entry["file"]
		if files[file].is_empty():
			files[file] = _animations(STANDIN_1 if file == 1 else STANDIN_2)
		if files[file].has(StringName(entry["clip"])):
			_make(name, files[file][StringName(entry["clip"])], entry).standin = true


## Clips made for this game, with their times.
static func _load_made(path: String, timing_path: String) -> void:
	var timing: Dictionary = _read_timing(timing_path)
	var made: Dictionary[StringName, Animation] = _animations(path)
	for name: StringName in made:
		var clip: FighterClip = _make(name, made[name], {})
		var times: Variant = timing.get(String(name))
		if times is Dictionary:
			if times.get("loop", false):
				clip.loop = true
				clip.animation.loop_mode = Animation.LOOP_LINEAR
			clip.hit = clampf(float(times.get("hit", clip.hit * RATE)) / RATE, 0.0, clip.length)
			clip.hold = clampf(float(times.get("hold", clip.hit * RATE)) / RATE, clip.hit, clip.length)
			clip.length = clampf(float(times.get("end", clip.length * RATE)) / RATE, clip.hold, clip.length)
			for entry: Array in times.get("stick", []):
				clip.stick.append(Vector3(entry[0] / RATE, entry[1], entry[2]))


static func _make(name: StringName, animation: Animation, entry: Dictionary) -> FighterClip:
	var clip: FighterClip = FighterClip.new()
	clip.name = name
	clip.animation = animation
	clip.first = entry.get("first", 0) / RATE
	var last: float = entry.get("last", -1) / RATE
	clip.length = (animation.length if last < 0.0 else minf(last, animation.length)) - clip.first
	clip.loop = _common(name) in LOOPS
	clip.back = entry.get("back", false)
	clip.still = entry.get("still", false)
	clip.kick = entry.get("kick", 0.0)
	clip.hit = entry["hit"] / RATE - clip.first if entry.has("hit") else clip.length * 0.35
	clip.hold = entry["hold"] / RATE - clip.first if entry.has("hold") else clip.length * 0.5
	if clip.loop:
		animation.loop_mode = Animation.LOOP_LINEAR
	var bones: Array[StringName] = bones()
	clip.turns.resize(bones.size())
	clip.turns.fill(-1)
	for track: int in animation.get_track_count():
		var bone: StringName = animation.track_get_path(track).get_concatenated_subnames()
		if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D and bones.has(bone):
			clip.turns[bones.find(bone)] = track
		elif animation.track_get_type(track) == Animation.TYPE_POSITION_3D and bone == &"Hips":
			clip.hips = track
	if String(name).begins_with("hit_") or String(name).begins_with("block_hit"):
		clip.peak = _find_peak(clip, bones)
	_clips[name] = clip
	return clip


## `idle` for `idle_gandhi` and for `idle`.
static func _common(name: StringName) -> StringName:
	for id: StringName in Fighters.ALL:
		if String(name).ends_with("_" + id):
			return StringName(String(name).trim_suffix("_" + id))
	return name


static func _find_peak(clip: FighterClip, bones: Array[StringName]) -> float:
	var best: float = 0.0
	var peak: float = 0.0
	for k: int in 13:
		var time: float = clip.length * 0.5 * k / 12.0
		var bent: float = 0.0
		for bone: StringName in [&"Spine", &"Chest", &"UpperChest", &"Neck", &"Head"]:
			var track: int = clip.turns[bones.find(bone)]
			if track >= 0:
				bent += clip.animation.rotation_track_interpolate(track, clip.at(0.0)).angle_to(
						clip.animation.rotation_track_interpolate(track, clip.at(time)))
		if bent > best:
			best = bent
			peak = time
	return peak


static func _animations(path: String) -> Dictionary[StringName, Animation]:
	var found: Dictionary[StringName, Animation] = {}
	if not ResourceLoader.exists(path):
		return found
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return found
	var scene: Node = packed.instantiate()
	for player: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		for title: StringName in player.get_animation_list():
			# Blender may put the name of the armature in front.
			var name: StringName = StringName(String(title).get_slice("|", String(title).get_slice_count("|") - 1).trim_suffix("_Loop"))
			found[name] = player.get_animation(title)
	scene.free()
	if not found.is_empty():
		var mapped: bool = false
		var some: Animation = found.values()[0]
		for track: int in some.get_track_count():
			mapped = mapped or some.track_get_path(track).get_concatenated_subnames() == &"Hips"
		if not mapped:
			push_warning("%s has no bone map, run view/fighter_import.gd" % path)
			found.clear()
	return found


static func _read_timing(path: String) -> Dictionary:
	# Loaded as a resource, so that it is also found in the exported game.
	var file: JSON = load(path) as JSON if ResourceLoader.exists(path) else null
	return file.data if file != null and file.data is Dictionary else {}
