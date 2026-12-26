class_name HandThings
extends RefCounted
## Shapes of the things Rahul Ji and Kejriwal Ji use, built in code. Long things begin at their lower end
## and go up along y; their length is in the meta value `length`, their flat side looks along z.

const EYES: Array[Vector3] = [Vector3(0.5, 0.6, 0.6), Vector3(-0.7, 0.2, 0.6), Vector3(0.1, -0.7, 0.7), Vector3(0.8, -0.2, -0.5), Vector3(-0.4, 0.7, -0.6), Vector3(-0.5, -0.6, -0.6)]

static var _potato: ArrayMesh
static var _paints: Dictionary[bool, StandardMaterial3D] = {}


## A real one is never round: bumps, dents and eyes. Half as big again as in a kitchen, to be seen on a phone.
static func potato_mesh() -> ArrayMesh:
	if _potato != null:
		return _potato
	const RINGS: int = 10
	const AROUND: int = 14
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in RINGS + 1:
		for a: int in AROUND + 1:
			var high: float = PI * r / RINGS
			var turn: float = TAU * (a % AROUND) / AROUND
			var way: Vector3 = Vector3(sin(high) * cos(turn), cos(high), sin(high) * sin(turn))
			var far: float = 1.0 + 0.07 * sin(way.x * 4.0 + 1.0) * cos(way.y * 3.0) + 0.05 * sin(way.z * 5.0 + way.y * 2.0)
			var dark: float = 1.0
			for eye: Vector3 in EYES:
				var near: float = way.distance_to(eye.normalized())
				far -= 0.09 * exp(-near * near * 40.0)
				dark -= 0.45 * exp(-near * near * 60.0)
			tool.set_color(Color(dark, dark, dark))
			tool.set_uv(Vector2(float(a) / AROUND, float(r) / RINGS))
			tool.add_vertex(way * far * Vector3(0.052, 0.074, 0.048))
	for r: int in RINGS:
		for a: int in AROUND:
			var at: int = r * (AROUND + 1) + a
			for corner: int in [at, at + 1, at + AROUND + 1, at + 1, at + AROUND + 2, at + AROUND + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	_potato = tool.commit()
	return _potato


static func potato_paint(gold: bool) -> StandardMaterial3D:
	if not _paints.has(gold):
		var paint: StandardMaterial3D = StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.albedo_color = Color("ffc62e") if gold else Color("b98a55")
		paint.roughness = 0.28 if gold else 0.85
		paint.metallic = 0.75 if gold else 0.0
		if gold:
			paint.emission_enabled = true
			paint.emission = Color("ff9a00")
			paint.emission_energy_multiplier = 0.75
		_paints[gold] = paint
	return _paints[gold]


static func potato(gold: bool) -> MeshInstance3D:
	var one: MeshInstance3D = MeshInstance3D.new()
	one.mesh = potato_mesh()
	one.material_override = potato_paint(gold)
	return one


## An ordinary broom of soft grass: a bound handle and a wide fan.
static func broom() -> Node3D:
	const LONG: float = 1.12
	const BLADES: int = 70
	var root: Node3D = Node3D.new()
	root.set_meta(&"length", LONG)
	Toon.add(root, FighterProps.turned([Vector2(0, 0), Vector2(0.016, 0.0), Vector2(0.019, 0.05), Vector2(0.021, 0.38), Vector2(0.027, 0.47), Vector2(0.016, 0.56), Vector2(0, 0.56)], 12),
			FighterProps.paint(&"broom handle", Color("c79a55"), 0.75))
	for band: float in [0.06, 0.34, 0.45]:
		Toon.add(root, FighterProps.turned([Vector2(0.021 + band * 0.012, band - 0.014), Vector2(0.025 + band * 0.012, band), Vector2(0.021 + band * 0.012, band + 0.014)], 12),
				FighterProps.paint(&"broom band", Color("9c2f2a"), 0.6))
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in BLADES:
		var side: float = (k + 0.5) / BLADES * 2.0 - 1.0
		var deep: float = random.randf_range(-1.0, 1.0) * (1.0 - side * side * 0.6)
		var foot: Vector3 = Vector3(side * 0.02, 0.46, deep * 0.014)
		var tip: Vector3 = Vector3(side * 0.20, LONG - 0.09 * side * side - random.randf_range(0.0, 0.07), deep * 0.05)
		var middle: Vector3 = foot.lerp(tip, 0.55) + Vector3(-side * 0.012, 0, 0)
		var wide: Vector3 = Vector3(random.randf_range(0.006, 0.011), 0, random.randf_range(-0.005, 0.005))
		var tone: Color = Color("e3c078").lerp(Color("a5813f"), random.randf())
		var points: Array[Vector3] = [foot - wide * 0.6, foot + wide * 0.6, middle - wide, middle + wide, tip]
		for corner: int in [0, 2, 1, 1, 2, 3, 2, 4, 3]:
			tool.set_color(tone.darkened(0.25) if corner < 2 else (tone.lightened(0.15) if corner == 4 else tone))
			tool.set_normal(Vector3(side * 0.5, 0, 1).normalized())
			tool.add_vertex(points[corner])
	var straw: StandardMaterial3D = FighterProps.paint(&"broom straw", Color.WHITE, 0.9)
	straw.vertex_color_use_as_albedo = true
	straw.cull_mode = BaseMaterial3D.CULL_DISABLED
	Toon.add(root, tool.commit(), straw)
	return root


## White card on a wooden stick. Nothing is written on it, on both sides.
static func placard() -> Node3D:
	const LONG: float = 0.92
	var root: Node3D = Node3D.new()
	root.set_meta(&"length", LONG)
	Toon.add(root, Toon.box(Vector3(0.028, LONG - 0.06, 0.018)), FighterProps.paint(&"placard wood", Color("b98d5b"), 0.8), Vector3(0, LONG * 0.5 - 0.03, 0))
	Toon.add(root, Toon.box(Vector3(0.56, 0.38, 0.012)), FighterProps.paint(&"placard edge", Color("cfc8ba"), 0.9), Vector3(0, LONG - 0.19, 0.0))
	for side: float in [-1.0, 1.0]:
		Toon.add(root, Toon.box(Vector3(0.535, 0.355, 0.004)), FighterProps.paint(&"placard card", Color("f7f5ee"), 0.95), Vector3(0, LONG - 0.19, 0.0135 * side))
	return root


## The whistle of a referee, in her mouth. The pea chamber looks down.
static func whistle() -> Node3D:
	var root: Node3D = Node3D.new()
	var steel: Material = FighterProps.paint(&"whistle", Color("d8dce2"), 0.25, 0.8)
	Toon.add(root, FighterProps.turned([Vector2(0, -0.013), Vector2(0.018, -0.013), Vector2(0.021, -0.009), Vector2(0.021, 0.009), Vector2(0.018, 0.013), Vector2(0, 0.013)], 18), steel, Vector3(0, -0.012, 0.040), Vector3.ONE, Vector3(0, 0, 90))
	Toon.add(root, Toon.box(Vector3(0.024, 0.014, 0.042)), steel, Vector3(0, 0.002, 0.016))
	return root


## A star of light with four rays, always turned to the camera.
static func glint() -> MeshInstance3D:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://view/glint.gdshader")
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 0.17
	var star: MeshInstance3D = MeshInstance3D.new()
	star.mesh = quad
	star.material_override = paint
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The mirror of the floor would show a dark square around light that is added.
	star.layers = Studio.LAYER_STUDIO
	return star
