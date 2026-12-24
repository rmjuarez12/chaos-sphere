@tool
class_name RoundFloor
extends StagePiece
## Round floor without rails, like an arena.
## Origin: middle of the top.

const EDGE_WIDTH: float = 0.22

@export_range(1.0, 50.0, 0.1, "suffix:m") var radius: float = 8.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(0.1, 20.0, 0.1, "suffix:m") var thickness: float = 2.0:
	set(value):
		thickness = value
		queue_rebuild()


func _build() -> void:
	var mesh: MeshInstance3D = _add_cylinder(radius, thickness, Transform3D(Basis.IDENTITY, Vector3.DOWN * thickness * 0.5))
	(mesh.mesh as CylinderMesh).radial_segments = 64
	_add_edge()


## A bright line along the edge, like the border of the other floors.
func _add_edge() -> void:
	var line := TorusMesh.new()
	line.inner_radius = radius - EDGE_WIDTH
	line.outer_radius = radius + 0.03
	line.rings = 64
	line.ring_segments = 6
	var edge := MeshInstance3D.new()
	edge.mesh = line
	edge.scale.y = 0.15
	var color: Variant = (_material() as ShaderMaterial).get_shader_parameter(&"trim_color") if _material() is ShaderMaterial else null
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = color if color != null else Color(0.93, 0.78, 0.45)
	line.material = paint
	_add_generated(edge)


func _default_material() -> Material:
	var look := StageLook.of(self)
	if look != null and look.floor_material != null:
		return look.floor_material
	return preload("res://materials/stages/floor_01.tres")
