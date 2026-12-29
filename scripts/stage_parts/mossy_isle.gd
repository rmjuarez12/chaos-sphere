@tool
class_name MossyIsle
extends StagePiece
## Overgrown pillar of rock that rises out of the jungle, for things beside the way.
## Origin: middle of the top.

const SIDES: int = 11

@export_range(1.0, 60.0, 0.1, "suffix:m") var radius: float = 6.0:
	set(value):
		radius = value
		queue_rebuild()
## Down to the treetops.
@export_range(1.0, 120.0, 0.5, "suffix:m") var depth: float = 50.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	_pillar(radius, depth, Vector3.ZERO)
	# Lower ones against it.
	for i: int in 3:
		var turn: float = i * 2.2 + 0.6
		var low: float = 2.0 + 1.6 * i
		if low < depth:
			_pillar(radius * 0.42, depth - low, Vector3(sin(turn) * radius * 0.86, -low, cos(turn) * radius * 0.86))


func _pillar(size: float, tall: float, top: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = size
	mesh.bottom_radius = size * 0.8
	mesh.height = tall
	mesh.radial_segments = SIDES
	mesh.rings = 0
	mesh.material = _material()
	var pillar: MeshInstance3D = _add_shape_and_mesh(MeshBuilder.create_convex_shape(mesh), mesh, Transform3D(Basis.IDENTITY, top + Vector3.DOWN * tall * 0.5))
	# For the moss that hangs over the edge.
	pillar.set_instance_shader_parameter(&"half_size", Vector3(size, tall * 0.5, size))


func _default_material() -> Material:
	return preload("res://materials/stages/jungle_cliff.tres")
