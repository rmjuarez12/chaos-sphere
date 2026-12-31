class_name ChandelierLook
extends RefCounted
## Builds the round floor of a chandelier: golden rim with candles, and chains that run
## together above it.

const SIDES: int = 24
const THICKNESS: float = 0.5
const RIM_HEIGHT: float = 0.65


## Adds it to a body, its top at `at`. `openings` are the directions without a rim: 0 is
## toward -Z, and it goes to the left from there. `knot` is how high
## the chains meet, `bowl_depth` how far it goes down below. All nodes are also added to `made`.
static func add_plate(body: Node3D, made: Array[Node], at: Vector3, radius: float, openings: Array[float], half_open: float, knot: float, bowl_depth: float = 1.0) -> void:
	var plate := CylinderMesh.new()
	plate.top_radius = radius
	plate.bottom_radius = radius * 0.82
	plate.height = THICKNESS
	plate.radial_segments = 48
	plate.rings = 0
	# One tile as large as the floor, so that its picture is in the middle.
	var top := Chandelier.FLOOR.duplicate() as ShaderMaterial
	top.set_shader_parameter(&"tile_size", radius * 2.0)
	top.set_shader_parameter(&"world_space", false)
	top.set_shader_parameter(&"trim_width", 0.0)
	plate.material = top
	var disc := CylinderShape3D.new()
	disc.radius = radius
	disc.height = THICKNESS
	var look: MeshInstance3D = _add(body, made, disc, plate, Transform3D(Basis.IDENTITY, at + Vector3.DOWN * THICKNESS * 0.5))
	look.set_instance_shader_parameter(&"half_size", Vector3(radius, THICKNESS * 0.5, radius))
	var bowl := CylinderMesh.new()
	bowl.top_radius = radius * 0.7
	bowl.bottom_radius = radius * 0.35
	bowl.height = bowl_depth
	bowl.radial_segments = 16
	bowl.material = Chandelier.GOLD
	_add(body, made, MeshBuilder.create_convex_shape(bowl), bowl, Transform3D(Basis.IDENTITY, at + Vector3.DOWN * (THICKNESS + bowl.height * 0.5)))
	var gold := SurfaceTool.new()
	var candles := SurfaceTool.new()
	var flames := SurfaceTool.new()
	for surface: SurfaceTool in [gold, candles, flames]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long: float = TAU * radius / SIDES + 0.12
	for i: int in SIDES:
		var angle: float = TAU * (i + 0.5) / SIDES
		var is_open: bool = false
		for opening: float in openings:
			is_open = is_open or absf(angle_difference(angle, opening)) < half_open
		if is_open:
			continue
		var turn := Basis(Vector3.UP, angle)
		var bar := BoxMesh.new()
		bar.size = Vector3(long, RIM_HEIGHT + 0.2, 0.24)
		var place := Transform3D(turn, at + turn * Vector3(0.0, RIM_HEIGHT * 0.5 - 0.1, -radius + 0.12))
		MeshBuilder.append(gold, bar, place)
		var shape := BoxShape3D.new()
		shape.size = bar.size
		_add_shape(body, made, shape, place)
		if i % 2 == 0:
			var candle := CylinderMesh.new()
			candle.top_radius = 0.12
			candle.bottom_radius = 0.14
			candle.height = 0.7
			candle.radial_segments = 8
			MeshBuilder.append(candles, candle, Transform3D(turn, at + turn * Vector3(0.0, RIM_HEIGHT + 0.3, -radius + 0.12)))
			var stick := BoxShape3D.new()
			stick.size = Vector3(0.24, 1.2, 0.24)
			_add_shape(body, made, stick, Transform3D(turn, at + turn * Vector3(0.0, RIM_HEIGHT + 0.55, -radius + 0.12)))
			var flame := CylinderMesh.new()
			flame.top_radius = 0.01
			flame.bottom_radius = 0.17
			flame.height = 0.5
			flame.radial_segments = 6
			MeshBuilder.append(flames, flame, Transform3D(turn, at + turn * Vector3(0.0, RIM_HEIGHT + 0.92, -radius + 0.12)))
	gold.set_material(Chandelier.GOLD)
	candles.set_material(preload("res://materials/stages/chess_white.tres"))
	flames.set_material(Chandelier.GLOW)
	var ring := MeshInstance3D.new()
	ring.name = "Rim"
	ring.mesh = flames.commit(candles.commit(gold.commit()))
	body.add_child(ring)
	made.append(ring)
	# The chains that hold it, clear of the openings.
	for i: int in 4:
		var angle: float = openings[0] + PI * 0.25 * [1.35, 2.65, -1.35, -2.65][i]
		var from: Vector3 = at + Basis(Vector3.UP, angle) * Vector3(0.0, 0.3, -radius + 0.12)
		var to: Vector3 = at + Vector3.UP * knot
		var line := CylinderMesh.new()
		line.top_radius = 0.07
		line.bottom_radius = 0.07
		line.height = from.distance_to(to)
		line.radial_segments = 6
		line.material = Chandelier.IRON
		_add(body, made, MeshBuilder.create_convex_shape(line), line, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5))


static func _add(body: Node3D, made: Array[Node], shape: Shape3D, mesh: Mesh, place: Transform3D) -> MeshInstance3D:
	_add_shape(body, made, shape, place)
	var look := MeshInstance3D.new()
	look.mesh = mesh
	look.transform = place
	body.add_child(look)
	made.append(look)
	return look


static func _add_shape(body: Node3D, made: Array[Node], shape: Shape3D, place: Transform3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = place
	body.add_child(collision)
	made.append(collision)
