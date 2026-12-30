@tool
class_name TribeTorch
extends TribePiece
## Burning torch on a carved post. Its flame flickers.
## Origin: middle, at the height of the floor beside it.

const POST: Material = preload("res://materials/stages/tribe_wood.tres")

@export_range(0.6, 20.0, 0.1, "suffix:m") var height: float = 2.4:
	set(value):
		height = value
		queue_rebuild()
## How far its foot goes down along the side of the floor.
@export_range(0.0, 60.0, 0.05, "suffix:m") var depth: float = 1.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	_cone(0.17, 0.12, -depth, height - 0.3, POST, Vector3.ZERO, 8)
	_cone(0.22, 0.22, height * 0.55, height * 0.55 + 0.16, FADED_RED, Vector3.ZERO, 8)
	# Bound with cord, and four carved claws hold the fire.
	_cone(0.17, 0.17, height - 0.62, height - 0.54, GOLD, Vector3.ZERO, 8)
	_cone(0.13, 0.27, height - 0.5, height - 0.14, POST, Vector3.ZERO, 8)
	_cone(0.31, 0.31, height - 0.2, height - 0.1, GOLD, Vector3.ZERO, 10)
	_cone(0.27, 0.2, height - 0.12, height - 0.02, DARK, Vector3.ZERO, 10)
	for i: int in 4:
		var out := Vector3(cos(i * TAU / 4.0 + 0.4), 0.0, sin(i * TAU / 4.0 + 0.4))
		_cone_between(out * 0.27 + Vector3.UP * (height - 0.2), out * 0.4 + Vector3.UP * (height + 0.16), 0.055, 0.015, POST, 6)
	_add_flame(0.62, 1.15, height - 0.08)


## As wide and tall as that.
func _add_flame(wide: float, tall: float, from: float) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = wide * 0.45
	cone.height = tall * 0.8
	cone.radial_segments = 8
	var shape := CollisionShape3D.new()
	shape.shape = MeshBuilder.create_convex_shape(cone)
	shape.position.y = from + tall * 0.4
	_add_generated(shape)
	var flame := MeshInstance3D.new()
	flame.mesh = TorchFlame.get_mesh()
	flame.position.y = from
	flame.scale = Vector3(wide, tall, wide)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_generated(flame)
