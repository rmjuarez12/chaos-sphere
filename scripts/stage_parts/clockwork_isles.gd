@tool
class_name ClockworkIsles
extends Node3D
## Far around a stage in the clockwork skies: floating islands with clock towers,
## windmills and giant cogwheels, and airships that drift past. Only scenery.
## Origin: middle of the stage.

@export_range(10.0, 800.0, 1.0, "suffix:m") var inner_radius: float = 85.0:
	set(value):
		inner_radius = value
		_queue_rebuild()
@export_range(10.0, 1000.0, 1.0, "suffix:m") var outer_radius: float = 210.0:
	set(value):
		outer_radius = value
		_queue_rebuild()
@export_range(0, 200, 1) var isle_count: int = 22:
	set(value):
		isle_count = value
		_queue_rebuild()
@export_range(0, 50, 1) var airship_count: int = 4:
	set(value):
		airship_count = value
		_queue_rebuild()
## How far below and above the origin they float.
@export var height_range := Vector2(-22.0, 16.0):
	set(value):
		height_range = value
		_queue_rebuild()
## Another number is another sky.
@export var isle_seed: int = 1:
	set(value):
		isle_seed = value
		_queue_rebuild()

@export_group("Colors")
## What they fade into: the sky behind them.
@export var haze_color := Color(0.42, 0.7, 0.93):
	set(value):
		haze_color = value
		_queue_rebuild()
@export var stone_color := Color(0.87, 0.89, 0.96):
	set(value):
		stone_color = value
		_queue_rebuild()
@export var rock_color := Color(0.5, 0.56, 0.74):
	set(value):
		rock_color = value
		_queue_rebuild()
@export var roof_color := Color(0.3, 0.42, 0.72):
	set(value):
		roof_color = value
		_queue_rebuild()
@export var brass_color := Color(0.93, 0.66, 0.27):
	set(value):
		brass_color = value
		_queue_rebuild()
@export var grass_color := Color(0.55, 0.78, 0.55):
	set(value):
		grass_color = value
		_queue_rebuild()

const FAR_SHADER: Shader = preload("res://materials/clock_far.gdshader")
const FACE_MATERIAL: Material = preload("res://materials/stages/clock_face.tres")

var _rebuild_queued: bool = false
var _generated_nodes: Array[Node] = []
## Everything that stands still, by mesh.
var _poses: Dictionary[Mesh, Array] = {}
## What turns around its own Z axis, and how fast.
var _turning: Dictionary[Node3D, float] = {}
var _airships: Array[Node3D] = []


func _ready() -> void:
	add_to_group(StageBackdrop.SCENERY_GROUP)
	_rebuild()


## Makes room for a camera that looks at the stage from this far away.
func surround(distance: float) -> void:
	var thickness: float = outer_radius - inner_radius
	inner_radius = maxf(inner_radius, distance + 20.0)
	outer_radius = inner_radius + thickness


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for wheel: Node3D in _turning:
		wheel.rotate_object_local(Vector3.BACK, _turning[wheel] * delta)
	for ship: Node3D in _airships:
		ship.rotate_y(0.012 * delta)


func _queue_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for node: Node in _generated_nodes:
		remove_child(node)
		node.queue_free()
	_generated_nodes.clear()
	_turning.clear()
	_airships.clear()
	_poses.clear()

	var random := RandomNumberGenerator.new()
	random.seed = isle_seed
	var stone: Material = _create_material(stone_color)
	var rock: Material = _create_material(rock_color)
	var roof: Material = _create_material(roof_color)
	var brass: Material = _create_material(brass_color)
	var grass: Material = _create_material(grass_color)
	var block := BoxMesh.new()
	block.material = stone
	var brass_block := BoxMesh.new()
	brass_block.material = brass
	var ground: Mesh = _create_cone(1.0, 0.92, 12, grass)
	var underside: Mesh = _create_cone(0.92, 0.12, 7, rock)
	var drum: Mesh = _create_cone(0.78, 1.0, 12, stone)
	var pointed: Mesh = _create_cone(0.0, 1.0, 4, roof)
	var round_roof: Mesh = _create_cone(0.0, 1.0, 12, roof)
	var face: Mesh = _create_cone(1.0, 1.0, 24, FACE_MATERIAL)
	var gear: Mesh = GearMesh.create(1.0, 0.16, 14, 5, brass)
	var sails: Mesh = _create_sails(brass)

	for i: int in isle_count:
		var turn: float = TAU * (i + random.randf() * 0.7) / isle_count
		var out: float = lerpf(inner_radius, outer_radius, fmod(i * 0.618, 1.0))
		var size: float = random.randf_range(7.0, 13.0) * lerpf(1.0, 1.5, fmod(i * 0.618, 1.0))
		# Turned so that its front looks at the stage.
		var isle := Transform3D(Basis(Vector3.UP, turn + PI), Vector3(sin(turn) * out, random.randf_range(height_range.x, height_range.y), cos(turn) * out))
		_put(ground, isle, Vector3.DOWN * size * 0.05, Vector3(size, size * 0.1, size))
		_put(underside, isle, Vector3.DOWN * size * 0.55, Vector3(size, size * 0.9, size))
		match i % 4:
			0, 2:  # a clock tower, with a house next to it
				var wide: float = size * 0.5
				var tall: float = size * random.randf_range(1.3, 2.0)
				_put(block, isle, Vector3.UP * tall * 0.5, Vector3(wide, tall, wide))
				_put(brass_block, isle, Vector3.UP * tall, Vector3(wide * 1.2, size * 0.07, wide * 1.2))
				_put(pointed, isle * Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO), Vector3.UP * (tall + wide * 0.62), Vector3(wide * 0.82, wide * 1.2, wide * 0.82))
				_put(face, isle * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, tall - wide * 0.55, wide * 0.5)), Vector3.ZERO, Vector3(wide * 0.4, wide * 0.08, wide * 0.4))
				_put(block, isle, Vector3(size * 0.55, size * 0.15, 0.0), Vector3(size * 0.35, size * 0.3, size * 0.45))
				_put(pointed, isle * Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(size * 0.55, 0.0, 0.0)), Vector3.UP * size * 0.42, Vector3(size * 0.34, size * 0.25, size * 0.34))
			1:  # a windmill
				var tall: float = size * 1.1
				_put(drum, isle, Vector3.UP * tall * 0.5, Vector3(size * 0.32, tall, size * 0.32))
				_put(round_roof, isle, Vector3.UP * (tall + size * 0.16), Vector3(size * 0.34, size * 0.34, size * 0.34))
				_turn_around(sails, isle * Transform3D(Basis.from_scale(Vector3.ONE * size * 0.85), Vector3(0.0, tall * 0.92, size * 0.36)), random.randf_range(0.4, 0.8))
			3:  # cogwheels that stick out of the ground
				_turn_around(gear, isle * Transform3D(Basis.from_scale(Vector3.ONE * size * 0.8), Vector3(-size * 0.2, size * 0.35, 0.0)), 0.2)
				_turn_around(gear, isle * Transform3D(Basis.from_scale(Vector3.ONE * size * 0.45), Vector3(size * 0.62, size * 0.15, size * 0.25)), -0.35)

	for mesh: Mesh in _poses:
		var poses: Array = _poses[mesh]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = poses.size()
		for i: int in poses.size():
			multimesh.set_instance_transform(i, poses[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_generated(instance)

	for i: int in airship_count:
		var out: float = lerpf(inner_radius, outer_radius, 0.15 + 0.6 * i / maxf(airship_count, 1.0))
		_add_airship(TAU * (i * 0.382 + 0.45), out, random.randf_range(14.0, 34.0), random.randf_range(5.0, 8.0), roof if i % 2 == 0 else brass, stone, brass)


## Flies around the middle, nose first.
func _add_airship(turn: float, out: float, up: float, size: float, skin: Material, cabin_material: Material, fin_material: Material) -> void:
	var pivot := Node3D.new()
	pivot.rotation.y = turn
	pivot.add_to_group(StageBackdrop.SCENERY_GROUP)
	_add_generated(pivot)
	_airships.append(pivot)
	var hull := SphereMesh.new()
	hull.radius = 1.0
	hull.height = 2.0
	hull.radial_segments = 16
	hull.rings = 8
	hull.material = skin
	var at := Vector3(0.0, up, out)
	_add_part(pivot, hull, at, Vector3(size * 1.9, size * 0.75, size * 0.75))
	var box := BoxMesh.new()
	box.material = cabin_material
	_add_part(pivot, box, at + Vector3.DOWN * size * 0.95, Vector3(size * 1.1, size * 0.32, size * 0.4))
	var fin := BoxMesh.new()
	fin.material = fin_material
	_add_part(pivot, fin, at + Vector3.LEFT * size * 1.65, Vector3(size * 0.55, size * 1.5, size * 0.08))
	_add_part(pivot, fin, at + Vector3.LEFT * size * 1.65, Vector3(size * 0.55, size * 0.08, size * 1.5))
	_add_part(pivot, fin, at, Vector3(size * 0.14, size * 1.54, size * 1.54), true)


func _add_part(pivot: Node3D, mesh: Mesh, at: Vector3, size: Vector3, is_ring: bool = false) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.scale = size
	if is_ring:
		part.mesh = _create_cone(0.5, 0.5, 16, (mesh as BoxMesh).material)
		part.basis = Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(size.y, size.x, size.z))
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(part)


func _put(mesh: Mesh, isle: Transform3D, at: Vector3, size: Vector3) -> void:
	var poses: Array = _poses.get_or_add(mesh, [])
	poses.append(isle * Transform3D(Basis.from_scale(size), at))


func _turn_around(mesh: Mesh, pose: Transform3D, speed: float) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = pose
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_generated(instance)
	_turning[instance] = speed


func _create_material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FAR_SHADER
	material.set_shader_parameter(&"color", color)
	material.set_shader_parameter(&"mist_color", haze_color)
	material.set_shader_parameter(&"mist_from", 60.0)
	material.set_shader_parameter(&"mist_to", 280.0)
	material.set_shader_parameter(&"mist_strength", 0.8)
	return material


## One metre tall; the radius at the top and at the bottom.
func _create_cone(top: float, bottom: float, sides: int, material: Material) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = 1.0
	mesh.radial_segments = sides
	mesh.rings = 0
	mesh.material = material
	return mesh


func _create_sails(material: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sail := BoxMesh.new()
	sail.size = Vector3(0.22, 0.78, 0.03)
	var arm := BoxMesh.new()
	arm.size = Vector3(0.05, 1.0, 0.05)
	for i: int in 4:
		var turn := Basis(Vector3.BACK, TAU * i / 4.0)
		MeshBuilder.append(surface, arm, Transform3D(turn, turn * Vector3(0.0, 0.5, 0.0)))
		MeshBuilder.append(surface, sail, Transform3D(turn, turn * Vector3(0.12, 0.58, 0.0)))
	surface.set_material(material)
	return surface.commit()


func _add_generated(node: Node) -> void:
	add_child(node)
	_generated_nodes.append(node)
