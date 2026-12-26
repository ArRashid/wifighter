class_name StickTrail
extends MeshInstance3D
## Bright air behind the end of a stick or broom that is swung fast. It only remembers where the stick was in the last
## pictures of the same clip; after a jump in time it starts anew.

const LONG: float = 6.0
const STEPS: int = 5
## Metres a frame: below the first nothing is seen, from the second on all of it.
const SLOW: float = 0.10
const FAST: float = 0.26

var _clip: StringName
## [frame, lower point, end of the stick, how bright]
var _kept: Array[Array] = []
var _band: ImmediateMesh = ImmediateMesh.new()


func _init() -> void:
	mesh = _band
	var paint: StandardMaterial3D = Toon.glow(Color(1, 1, 1, 0.99))
	paint.vertex_color_use_as_albedo = true
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = Studio.LAYER_STUDIO


func forget() -> void:
	_kept.clear()
	visible = false


func follow(clip: StringName, frame: float, stick: Transform3D, long: float, power: float, gold: bool) -> void:
	if clip != _clip or (not _kept.is_empty() and (frame < _kept[-1][0] - 0.01 or frame > _kept[-1][0] + 5.0)):
		_kept.clear()
	_clip = clip
	var tip: Vector3 = stick * Vector3(0, long, 0)
	if _kept.is_empty() or frame > _kept[-1][0] + 0.02:
		var speed: float = tip.distance_to(_kept[-1][2]) / maxf(0.3, frame - _kept[-1][0]) if not _kept.is_empty() else 0.0
		_kept.append([frame, stick * Vector3(0, long * 0.52, 0), tip, smoothstep(SLOW, FAST, speed) * power])
	while _kept.size() > 2 and frame - _kept[1][0] > LONG:
		_kept.pop_front()
	_draw(frame, Color(1.0, 0.55, 0.14) if gold else Color(0.85, 0.80, 0.66))


func _draw(frame: float, tint: Color) -> void:
	_band.clear_surfaces()
	var bright: float = 0.0
	for row: Array in _kept:
		bright = maxf(bright, row[3])
	visible = _kept.size() > 1 and bright > 0.02
	if not visible:
		return
	_band.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k: int in _kept.size() - 1:
		var a: Array = _kept[k]
		var b: Array = _kept[k + 1]
		for step: int in STEPS + int(k == _kept.size() - 2):
			var part: float = step / float(STEPS)
			var low: Vector3 = (a[1] as Vector3).lerp(b[1], part)
			# The end runs on a circle, not on a straight line.
			var way_a: Vector3 = a[2] - a[1]
			var way_b: Vector3 = b[2] - b[1]
			var way: Vector3 = way_a.normalized().slerp(way_b.normalized(), part) * lerpf(way_a.length(), way_b.length(), part) if way_a.angle_to(way_b) < 2.8 else way_a.lerp(way_b, part)
			var light: float = clampf(1.0 - (frame - lerpf(a[0], b[0], part)) / LONG, 0.0, 1.0) * lerpf(a[3], b[3], part)
			_band.surface_set_color(Color(0, 0, 0, 0))
			_band.surface_add_vertex(low)
			_band.surface_set_color(Color(tint.r, tint.g, tint.b, light * light * 0.75))
			_band.surface_add_vertex(low + way)
	_band.surface_end()
