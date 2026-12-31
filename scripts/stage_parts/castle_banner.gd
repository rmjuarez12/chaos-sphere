@tool
class_name CastleBanner
extends CampPiece
## Banner of the ice castle on a rod, hanging down a wall. Origin: middle of the
## rod; it faces +Z.

const CLOTH: Shader = preload("res://materials/castle_banner.gdshader")

@export var size := Vector2(1.8, 4.6):
	set(value):
		size = value
		queue_rebuild()
## The picture on it, as on the floors: 5 = snowflake, 4 = the Warden's eye.
@export_range(0, 7, 1) var motif: int = 5:
	set(value):
		motif = value
		queue_rebuild()
@export var color := Color(0.42, 0.24, 0.66):
	set(value):
		color = value
		queue_rebuild()


func _build() -> void:
	_cone_between(Vector3.LEFT * size.x * 0.6, Vector3.RIGHT * size.x * 0.6, 0.09, 0.09, DARK_WOOD, 8)
	for side: float in [-1.0, 1.0]:
		_ball(0.15, Vector3.RIGHT * side * size.x * 0.6, LIGHT)
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = size
	cloth.subdivide_depth = 10
	var material := ShaderMaterial.new()
	material.shader = CLOTH
	material.set_shader_parameter(&"size", size)
	material.set_shader_parameter(&"cloth_color", color)
	material.set_shader_parameter(&"motif", motif)
	cloth.material = material
	var flag := MeshInstance3D.new()
	flag.name = "Cloth"
	flag.mesh = cloth
	flag.position = Vector3.DOWN * size.y * 0.5
	_add_generated(flag)
