@tool
class_name CampFlag
extends CampPiece
## The expedition's flag, waving in the wind. Origin: foot of the pole.

const CLOTH: Shader = preload("res://materials/flag_cloth.gdshader")

@export_range(1.0, 30.0, 0.1, "suffix:m") var height: float = 4.0:
	set(value):
		height = value
		queue_rebuild()
@export var flag_size := Vector2(1.6, 0.9):
	set(value):
		flag_size = value
		queue_rebuild()
@export var color := Color(0.9, 0.25, 0.27):
	set(value):
		color = value
		queue_rebuild()


func _build() -> void:
	_cone(0.09, 0.06, -1.0, height, DARK_WOOD, Vector3.ZERO, 8)
	_ball(0.12, Vector3.UP * height, LIGHT)
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = flag_size
	cloth.subdivide_width = 12
	cloth.subdivide_depth = 2
	var material := ShaderMaterial.new()
	material.shader = CLOTH
	material.set_shader_parameter(&"color", color)
	material.set_shader_parameter(&"width", flag_size.x)
	cloth.material = material
	var flag := MeshInstance3D.new()
	flag.name = "Cloth"
	flag.mesh = cloth
	flag.position = Vector3(flag_size.x * 0.5, height - flag_size.y * 0.5 - 0.15, 0.0)
	_add_generated(flag)
