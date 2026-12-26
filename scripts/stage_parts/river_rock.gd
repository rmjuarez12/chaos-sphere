@tool
class_name RiverRock
extends StagePiece
## Boulder that sticks out of a river, with foam around it.
## Origin: middle, on the floor.

const CORNERS: int = 11
## Up, and how wide it is there.
const PROFILE: Array[Vector2] = [Vector2(-0.3, 1.0), Vector2(0.5, 0.98), Vector2(0.86, 0.72), Vector2(1.0, 0.36)]

@export_range(0.3, 10.0, 0.05, "suffix:m") var radius: float = 1.2:
	set(value):
		radius = value
		queue_rebuild()
@export_range(0.3, 10.0, 0.05, "suffix:m") var height: float = 1.5:
	set(value):
		height = value
		queue_rebuild()
## Another number is another shape.
@export var rock_seed: int = 1:
	set(value):
		rock_seed = value
		queue_rebuild()
## Height of the foam above the floor. 0 = none.
@export_range(0.0, 2.0, 0.01, "suffix:m") var water_depth: float = 0.24:
	set(value):
		water_depth = value
		queue_rebuild()


func _build() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = rock_seed
	var rings: Array[PackedVector3Array] = []
	var bumps: PackedFloat32Array = []
	for corner: int in CORNERS:
		bumps.append(random.randf_range(0.84, 1.0))
	var points := PackedVector3Array()
	for level: Vector2 in PROFILE:
		var ring := PackedVector3Array()
		for corner: int in CORNERS:
			var angle: float = TAU * (corner + 0.25 * sin(corner * 2.4 + rock_seed)) / CORNERS
			ring.append(Vector3(sin(angle), 0.0, cos(angle)) * radius * level.y * bumps[corner] + Vector3.UP * height * level.x)
		rings.append(ring)
		points.append_array(ring)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)  # flat faces
	for corner: int in CORNERS:
		var next: int = (corner + 1) % CORNERS
		for level: int in rings.size() - 1:
			for point: Vector3 in [rings[level][corner], rings[level + 1][corner], rings[level][next],
					rings[level][next], rings[level + 1][corner], rings[level + 1][next]]:
				surface.add_vertex(point)
		for point: Vector3 in [rings[-1][corner], Vector3.UP * height, rings[-1][next]]:
			surface.add_vertex(point)
	surface.generate_normals()
	surface.set_material(_material())
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)
	if water_depth > 0.0:
		var ring := TorusMesh.new()
		ring.inner_radius = radius * 0.8
		ring.outer_radius = radius * 1.16
		ring.rings = 20
		ring.ring_segments = 6
		ring.material = preload("res://materials/stages/river_foam.tres")
		var foam := MeshInstance3D.new()
		foam.name = "Foam"
		foam.mesh = ring
		foam.scale.y = 0.2
		foam.position.y = water_depth
		foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_generated(foam)


func _default_material() -> Material:
	return preload("res://materials/stages/jungle_cliff.tres")
