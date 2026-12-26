class_name HugAir
extends Node3D
## Around the Jhappi: dust under quick shoes, warm air behind the open arms, and hearts as long he holds the other.

const RUNS: Vector2 = Vector2(4.0, 34.0)

static var _heart: ImageTexture

var _dust: Puffs = Puffs.new(12, Color(0.90, 0.86, 0.80, 0.55))
var _hearts: Puffs = Puffs.new(11, Color(1.0, 0.25, 0.36, 1.0))
var _glow: Puffs = Puffs.new(1, Color(1.0, 0.50, 0.42, 0.30), true)
var _bands: Array[MeshInstance3D] = []


func _init() -> void:
	if _heart == null:
		_heart = _draw_heart()
	(_hearts.material_override as StandardMaterial3D).albedo_texture = _heart
	for part: Node3D in [_dust, _glow, _hearts]:
		add_child(part)
	for k: int in 3:
		var band: MeshInstance3D = Puffs.trail(1.5 - 0.35 * k, 0.32, Color(1.0, 0.62, 0.25), 0.5)
		# Its front looks along z here.
		band.rotation.y = -PI * 0.5
		add_child(band)
		_bands.append(band)


## `run`: frame of the clip while he runs, or below 0. `hold`: ticks since he has the other, or below 0; it goes on while he throws.
func show_at(run: float, hold: float, ends: float, side: float, size: float, gold: bool) -> void:
	var runs: float = smoothstep(RUNS.x, RUNS.x + 5.0, run) * (1.0 - smoothstep(RUNS.y - 6.0, RUNS.y, run)) if run >= 0.0 else 0.0
	for k: int in _bands.size():
		_bands[k].visible = runs > 0.01
		_bands[k].position = Vector3(-0.30 * side + 0.22 * side * k, 0.75 + 0.33 * k, -0.02) * size
		var paint: ShaderMaterial = _bands[k].material_override
		paint.set_shader_parameter(&"tint", Color(1.0, 0.72, 0.22) if gold else Color(1.0, 0.56, 0.34))
		paint.set_shader_parameter(&"power", runs * (1.1 if gold else 0.55))
	for k: int in _dust.count():
		var part: float = fposmod(k / float(_dust.count()) + run * 0.055, 1.0)
		_dust.put(k, Vector3(0.14 * sin(k * 2.3), 0.05 + 0.22 * part, -0.25 - 1.0 * part) * size, 0.16 + 0.36 * part, runs * (1.0 - part) * smoothstep(0.0, 0.1, part))
	var holds: bool = hold >= 0.0
	var squeeze: float = smoothstep(0.0, 8.0, hold) * (1.0 - smoothstep(ends, ends + 5.0, hold)) if holds else 0.0
	_glow.put(0, Vector3(0, 1.15, 0.30) * size, (1.5 + 0.12 * sin(hold * 0.5)) * size, squeeze)
	for k: int in _hearts.count():
		var part: float = (hold - k * 1.6) / 22.0
		var shown: float = smoothstep(0.0, 0.18, part) * (1.0 - smoothstep(0.65, 1.0, part)) if holds and part > 0.0 and part < 1.0 else 0.0
		shown *= 1.0 - smoothstep(ends, ends + 5.0, hold)
		_hearts.put(k, Vector3(0.42 * sin(k * 2.4) - 0.2 * side + 0.05 * sin(hold * 0.25 + k), 1.30 + 0.85 * part, 0.28 + 0.34 * cos(k * 2.4)) * size,
				(0.13 + 0.05 * sin(k * 1.9)) * (1.0 + 0.15 * sin(hold * 0.6 + k)) * size * (0.4 + 0.6 * shown), shown, Color(1.0, 0.78, 0.25) if gold and k % 2 == 0 else Color(1.0, 0.25, 0.36))


static func _draw_heart() -> ImageTexture:
	const WIDE: int = 64
	var picture: Image = Image.create(WIDE, WIDE, true, Image.FORMAT_RGBA8)
	for y: int in WIDE:
		for x: int in WIDE:
			var p: Vector2 = Vector2((x + 0.5) / WIDE * 2.0 - 1.0, 1.0 - (y + 0.5) / WIDE * 2.0) * Vector2(1.25, 1.25) + Vector2(0, 0.12)
			var body: float = pow(p.x * p.x + p.y * p.y - 1.0, 3.0) - p.x * p.x * p.y * p.y * p.y
			var inside: float = smoothstep(0.06, -0.02, body)
			var light: float = 0.86 + 0.5 * exp(-p.distance_squared_to(Vector2(-0.42, 0.45)) * 9.0)
			picture.set_pixel(x, y, Color(minf(light, 1.0), minf(light, 1.0), minf(light, 1.0), inside))
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)
