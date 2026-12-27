@tool
class_name JungleTree
extends StagePiece
## Giant tree with a crown of leaves, solid all over: nobody flies through it.
## Origin: middle of the trunk, at the height of the path that leads past it.

@export_range(0.3, 30.0, 0.1, "suffix:m") var radius: float = 2.5:
	set(value):
		radius = value
		queue_rebuild()
## How far the trunk goes up to the crown, and down to the ground.
@export_range(1.0, 100.0, 0.5, "suffix:m") var height: float = 16.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 200.0, 0.5, "suffix:m") var depth: float = 40.0:
	set(value):
		depth = value
		queue_rebuild()
@export_range(0.0, 50.0, 0.5, "suffix:m") var crown_radius: float = 9.0:
	set(value):
		crown_radius = value
		queue_rebuild()
## Another number is another crown.
@export var tree_seed: int = 1:
	set(value):
		tree_seed = value
		queue_rebuild()
@export var crown_material: Material = preload("res://materials/stages/jungle_crown.tres"):
	set(value):
		crown_material = value
		queue_rebuild()


func _build() -> void:
	var trunk: MeshInstance3D = _add_cylinder(radius, height + depth, Transform3D(Basis.IDENTITY, Vector3.UP * (height - depth) * 0.5))
	(trunk.mesh as CylinderMesh).radial_segments = 32
	if crown_radius <= 0.0:
		return
	var random := RandomNumberGenerator.new()
	random.seed = tree_seed
	_add_ball(Vector3.UP * (height + crown_radius * 0.35), crown_radius * 0.72)
	var lumps: int = 7
	for i: int in lumps:
		var turn: float = TAU * (i + random.randf() * 0.5) / lumps
		var out: float = crown_radius * random.randf_range(0.5, 0.62)
		_add_ball(Vector3(sin(turn) * out, height + crown_radius * random.randf_range(0.0, 0.35), cos(turn) * out),
			crown_radius * random.randf_range(0.42, 0.52))


func _add_ball(at: Vector3, size: float) -> void:
	var shape := SphereShape3D.new()
	shape.radius = size
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	mesh.material = crown_material
	# No shadow: a whole crown would leave the path below in the dark.
	_add_shape_and_mesh(shape, mesh, Transform3D(Basis.IDENTITY, at)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _default_material() -> Material:
	return preload("res://materials/stages/jungle_bark.tres")
