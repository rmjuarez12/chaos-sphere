@tool
class_name WallTorch
extends TribeTorch
## Torch in a bracket on a wall. Its height and depth don't matter.
## Origin: on the wall, at the foot of the torch. It leans toward +Z, away from the wall.


func _build() -> void:
	_box(Vector3(0.7, 1.1, 0.24), Vector3(0.0, 0.3, 0.06), STONE)
	_box(Vector3(0.46, 0.8, 0.12), Vector3(0.0, 0.3, 0.2), FADED_RED)
	_cone_between(Vector3(0.0, 0.1, 0.1), Vector3(0.0, 0.7, 0.55), 0.1, 0.24, POST, 8)
	_cone(0.3, 0.3, 0.66, 0.78, GOLD, Vector3(0.0, 0.0, 0.55), 10)
	_add_flame(0.62, 1.1, 0.72)
	for i: int in 2:
		(get_child(get_child_count() - 1 - i) as Node3D).position.z = 0.55
