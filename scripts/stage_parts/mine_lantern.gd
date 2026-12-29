@tool
class_name MineLantern
extends ForgePiece
## Lantern that hangs from an iron arm on a wall. The arm points towards +Z.
## Origin: where the arm leaves the wall.

@export_range(0.3, 5.0, 0.1, "suffix:m") var reach: float = 0.7:
	set(value):
		reach = value
		queue_rebuild()


func _build() -> void:
	_box(Vector3(0.3, 0.7, 0.16), Vector3(0.0, -0.1, 0.04), IRON)
	_box(Vector3(0.1, 0.1, reach + 0.1), Vector3(0.0, 0.1, reach * 0.5), IRON)
	var lamp := Vector3(0.0, 0.05, reach)
	_cone_between(lamp, lamp + Vector3.DOWN * 0.25, 0.04, 0.04, IRON, 6)
	_cone(0.34, 0.1, -0.4, -0.18, BRONZE, Vector3(0.0, 0.0, reach), 8)
	_box(Vector3(0.36, 0.46, 0.36), Vector3(0.0, -0.62, reach), GLOW)
	_cone(0.3, 0.3, -0.94, -0.84, BRONZE, Vector3(0.0, 0.0, reach), 8)
