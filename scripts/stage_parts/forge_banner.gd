@tool
class_name ForgeBanner
extends ForgePiece
## Banner of the smiths on an iron rod, hanging down a wall: a hammer on red
## cloth, singed at its end. Origin: middle of the rod; it faces +Z.

const CLOTH: Shader = preload("res://materials/forge_banner.gdshader")

@export var size := Vector2(2.4, 6.4):
	set(value):
		size = value
		queue_rebuild()
@export var color := Color(0.66, 0.13, 0.13):
	set(value):
		color = value
		queue_rebuild()


func _build() -> void:
	_cone_between(Vector3.LEFT * size.x * 0.6, Vector3.RIGHT * size.x * 0.6, 0.1, 0.1, IRON, 8)
	for side: float in [-1.0, 1.0]:
		_ball(0.2, Vector3.RIGHT * side * size.x * 0.6, BRONZE)
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = size
	cloth.subdivide_depth = 10
	var material := ShaderMaterial.new()
	material.shader = CLOTH
	material.set_shader_parameter(&"size", size)
	material.set_shader_parameter(&"cloth_color", color)
	cloth.material = material
	var flag := MeshInstance3D.new()
	flag.name = "Cloth"
	flag.mesh = cloth
	flag.position = Vector3.DOWN * size.y * 0.5
	_add_generated(flag)
