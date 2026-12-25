class_name FighterImport
extends SceneTree
## Prepares the characters in assets/characters for the import: maps their bones to
## SkeletonProfileHumanoid, so that every clip fits every body.
##
## New model:
##   1. Put it at assets/characters/<name>.glb (metres, y up, looking along +z, T or A pose).
##   2. godot --headless --path . --script view/fighter_import.gd
##   3. godot --headless --path . --import
## Names of Unreal, Mixamo, Rigify, Godot and most others are found by themselves. Step 2
## prints what it did not find. For a skeleton with strange names put a table next to the
## model, <name>.bones.json: {"Hips": "my_pelvis", "LeftUpperLeg": "my_leg_1"}; it comes first.
## Bones that swing (cloth, hair) stay as they are, see FighterModel.SWINGING.
##
## Rigs that Rigify or others export with extra bones work if the deforming ones are in the file.

const FOLDER: String = "res://assets/characters"
const OPTIONS: Dictionary = {
	"retarget/bone_renamer/rename_bones": true,
	"retarget/bone_renamer/unique_node/make_unique": true,
	"retarget/bone_renamer/unique_node/skeleton_name": "GeneralSkeleton",
	"retarget/rest_fixer/apply_node_transforms": true,
	"retarget/rest_fixer/normalize_position_tracks": true,
	"retarget/rest_fixer/reset_all_bone_poses_after_import": true,
	"retarget/rest_fixer/retarget_method": 1,
	"retarget/rest_fixer/keep_global_rest_on_leftovers": true,
	"retarget/rest_fixer/fix_silhouette/enable": true,
	"retarget/rest_fixer/fix_silhouette/threshold": 5.0,
	"retarget/remove_tracks/unmapped_bones": 0,
}
## Without these a body cannot be moved.
const NEEDED: Array[StringName] = [
	&"Hips", &"Spine", &"Head", &"LeftUpperArm", &"LeftLowerArm", &"LeftHand", &"RightUpperArm",
	&"RightLowerArm", &"RightHand", &"LeftUpperLeg", &"LeftLowerLeg", &"LeftFoot",
	&"RightUpperLeg", &"RightLowerLeg", &"RightFoot",
]
## Bones in the middle of the body: Unreal, Mixamo, Rigify, others.
const MIDDLE: Dictionary = {
	&"Root": ["root", "armature_root"],
	&"Hips": ["pelvis", "hips", "def_hips", "def_spine", "hip", "bip01_pelvis", "bip001_pelvis"],
	&"Spine": ["spine_01", "spine", "def_spine_001", "spine1_lower", "spine05", "bip01_spine", "bip001_spine"],
	&"Chest": ["spine_02", "spine1", "def_spine_002", "chest", "spine03", "bip01_spine1", "bip001_spine1"],
	&"UpperChest": ["spine_03", "spine2", "def_spine_003", "upperchest", "upper_chest", "spine01", "bip01_spine2", "bip001_spine2"],
	&"Neck": ["neck_01", "neck", "def_neck", "def_spine_004", "neck01", "bip01_neck", "bip001_neck"],
	&"Head": ["head", "def_head", "def_spine_006", "bip01_head", "bip001_head"],
	&"Jaw": ["jaw", "def_jaw"],
}
## Bones of both sides, without the side.
const SIDES: Dictionary = {
	&"Shoulder": ["clavicle", "shoulder", "collar", "shoulder01", "clavicle01"],
	&"UpperArm": ["upperarm", "arm", "uparm", "upperarm01"],
	&"LowerArm": ["lowerarm", "forearm", "elbow", "lowerarm01"],
	&"Hand": ["hand", "wrist"],
	&"UpperLeg": ["thigh", "upleg", "upperleg", "upperleg01"],
	&"LowerLeg": ["calf", "leg", "shin", "lowerleg", "knee", "lowerleg01"],
	&"Foot": ["foot", "ankle"],
	&"Toes": ["ball", "toebase", "toe", "toes", "toe0"],
	&"Eye": ["eye"],
	&"ThumbMetacarpal": ["thumb01", "thumb1", "handthumb1"],
	&"ThumbProximal": ["thumb02", "thumb2", "handthumb2"],
	&"ThumbDistal": ["thumb03", "thumb3", "handthumb3"],
	&"IndexProximal": ["index01", "index1", "handindex1"],
	&"IndexIntermediate": ["index02", "index2", "handindex2"],
	&"IndexDistal": ["index03", "index3", "handindex3"],
	&"MiddleProximal": ["middle01", "middle1", "handmiddle1"],
	&"MiddleIntermediate": ["middle02", "middle2", "handmiddle2"],
	&"MiddleDistal": ["middle03", "middle3", "handmiddle3"],
	&"RingProximal": ["ring01", "ring1", "handring1"],
	&"RingIntermediate": ["ring02", "ring2", "handring2"],
	&"RingDistal": ["ring03", "ring3", "handring3"],
	&"LittleProximal": ["pinky01", "pinky1", "handpinky1", "little1"],
	&"LittleIntermediate": ["pinky02", "pinky2", "handpinky2", "little2"],
	&"LittleDistal": ["pinky03", "pinky3", "handpinky3", "little3"],
}


func _initialize() -> void:
	var failed: bool = false
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.get_extension().to_lower() in ["glb", "gltf"]:
			failed = not prepare(FOLDER.path_join(file)) or failed
	quit(1 if failed else 0)


## Writes the bone map into <path>.import. False if the skeleton cannot be used.
static func prepare(path: String) -> bool:
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if document.append_from_file(path, state) != OK:
		print("%s: cannot be read" % path)
		return false
	var scene: Node = document.generate_scene(state)
	var skeletons: Array[Node] = scene.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		print("%s: no skeleton" % path)
		scene.free()
		return false
	var skeleton: Skeleton3D = skeletons[0]
	var names: PackedStringArray = []
	for i: int in skeleton.get_bone_count():
		names.append(skeleton.get_bone_name(i))
	var place: String = "PATH:" + str(scene.get_path_to(skeleton))
	scene.free()
	var found: Dictionary[StringName, StringName] = guess(names, _own_table(path))
	var missing: Array = NEEDED.filter(func(bone: StringName) -> bool: return not found.has(bone))
	print("%s: %d bones, %d mapped%s" % [path.get_file(), names.size(), found.size(),
			"" if missing.is_empty() else ", MISSING %s of %s" % [missing, names]])
	if not missing.is_empty():
		return false
	var map: BoneMap = BoneMap.new()
	map.profile = SkeletonProfileHumanoid.new()
	for bone: StringName in found:
		map.set_skeleton_bone_name(bone, found[bone])
	var options: Dictionary = OPTIONS.duplicate()
	options["retarget/bone_map"] = map
	var config: ConfigFile = ConfigFile.new()
	config.load(path + ".import")
	config.set_value("remap", "importer", "scene")
	config.set_value("remap", "importer_version", 1)
	config.set_value("remap", "type", "PackedScene")
	# The moves have 60 frames a second.
	config.set_value("params", "animation/fps", 60)
	var parts: Dictionary = config.get_value("params", "_subresources", {})
	parts["nodes"] = {place: options}
	config.set_value("params", "_subresources", parts)
	return config.save(path + ".import") == OK


## Bone of the profile -> bone of the model.
static func guess(names: PackedStringArray, own: Dictionary = {}) -> Dictionary[StringName, StringName]:
	var known: Dictionary = {}
	for bone: String in names:
		var key: String = plain(bone)
		if not known.has(key):
			known[key] = bone
	var found: Dictionary[StringName, StringName] = {}
	var profile: SkeletonProfileHumanoid = SkeletonProfileHumanoid.new()
	for i: int in profile.bone_size:
		var bone: StringName = profile.get_bone_name(i)
		if own.has(String(bone)):
			found[bone] = own[String(bone)]
		elif names.has(bone):
			found[bone] = bone
	for bone: StringName in MIDDLE:
		_take(found, known, bone, MIDDLE[bone])
	for bone: StringName in SIDES:
		for side: String in ["Left", "Right"]:
			var choices: Array = []
			for part: String in SIDES[bone]:
				choices.append(part + ":" + side)
			_take(found, known, StringName(side + bone), choices)
	return found


static func _take(found: Dictionary[StringName, StringName], known: Dictionary, bone: StringName, choices: Array) -> void:
	if found.has(bone):
		return
	for choice: String in choices:
		if known.has(choice) and not found.values().has(StringName(known[choice])):
			found[bone] = StringName(known[choice])
			return


## `mixamorig:LeftForeArm`, `lowerarm_l` and `DEF-forearm.L` become `forearm:Left` and the like.
static func plain(bone: String) -> String:
	var text: String = bone.get_slice(":", bone.get_slice_count(":") - 1).replace(".", "_").replace("-", "_").replace(" ", "_")
	if text.to_lower().begins_with("mixamorig"):
		text = text.substr(9).lstrip("0123456789_")
	var low: String = text.to_lower()
	var side: String = ""
	for pair: Array in [["left", "Left"], ["right", "Right"]]:
		if low.begins_with(pair[0]) or low.ends_with(pair[0]):
			side = pair[1]
			low = low.trim_prefix(pair[0]).trim_suffix(pair[0])
	if side.is_empty():
		var words: PackedStringArray = low.split("_", false)
		for pair: Array in [["l", "Left"], ["r", "Right"]]:
			var at: int = words.find(pair[0])
			if at >= 0 and words.size() > 1:
				side = pair[1]
				words.remove_at(at)
				low = "_".join(words)
				break
	if side.is_empty():
		return low
	for start: String in ["def_", "j_bip_", "f_", "bip001_", "bip01_", "b_"]:
		low = low.trim_prefix(start)
	return low.replace("_", "") + ":" + side


static func _own_table(path: String) -> Dictionary:
	var file: String = path.get_basename() + ".bones.json"
	if not FileAccess.file_exists(file):
		return {}
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	return table if table is Dictionary else {}
