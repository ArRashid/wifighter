class_name SoundSettings
extends RefCounted
## Volumes of the three kinds of sound, from 0 (mute) to 1. Kept on the device.
## Any screen may use it: SoundSettings.set_volume(SoundSettings.VOICE, 0.5)

const FIGHT: StringName = &"Fight"
const VOICE: StringName = &"Voice"
const MUSIC: StringName = &"Music"
const ALL: Array[StringName] = [FIGHT, VOICE, MUSIC]
const FILE: String = "user://sound.cfg"

static var _volumes: Dictionary[StringName, float] = {}
## Decibels taken off for a moment, on top of the volume.
static var _lowered: Dictionary[StringName, float] = {}


## Makes the buses on first use. Returns the name, ready for AudioStreamPlayer.bus.
static func bus(kind: StringName) -> StringName:
	if AudioServer.get_bus_index(kind) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, kind)
		_apply(kind)
	return kind


static func volume(kind: StringName) -> float:
	if _volumes.is_empty():
		var file: ConfigFile = ConfigFile.new()
		file.load(FILE) # Missing on the first start: everything is loud then.
		for each: StringName in ALL:
			_volumes[each] = clampf(float(file.get_value("volume", each, 1.0)), 0.0, 1.0)
	return _volumes[kind]


static func set_volume(kind: StringName, value: float) -> void:
	volume(kind)
	_volumes[kind] = clampf(value, 0.0, 1.0)
	_apply(kind)
	var file: ConfigFile = ConfigFile.new()
	for each: StringName in ALL:
		file.set_value("volume", each, _volumes[each])
	file.save(FILE)


static func lower(kind: StringName, decibels: float) -> void:
	if _lowered.get(kind, 0.0) != decibels:
		_lowered[kind] = decibels
		_apply(kind)


static func _apply(kind: StringName) -> void:
	var index: int = AudioServer.get_bus_index(kind)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, volume(kind) <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume(kind), 0.001)) - (_lowered.get(kind, 0.0) as float))
