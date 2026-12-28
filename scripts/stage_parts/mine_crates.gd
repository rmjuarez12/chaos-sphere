@tool
class_name MineCrates
extends ForgePiece
## What the miners left: crates, a barrel, and a pickaxe that leans on them.
## Origin: middle, on the floor.


func _build() -> void:
	_crate(1.3, Vector3(-0.5, 0.0, 0.0), 0.12)
	_crate(0.9, Vector3(-0.42, 1.3, -0.05), -0.4)
	_cone(0.46, 0.56, 0.0, 0.55, WOOD, Vector3(0.95, 0.0, -0.15), 12)
	_cone(0.56, 0.46, 0.55, 1.1, WOOD, Vector3(0.95, 0.0, -0.15), 12)
	_cone(0.6, 0.6, 0.48, 0.62, IRON, Vector3(0.95, 0.0, -0.15), 12)
	_cone(0.38, 0.38, 1.08, 1.14, DARK_WOOD, Vector3(0.95, 0.0, -0.15), 12)
	var foot := Vector3(0.25, 0.0, 1.35)
	var head := Vector3(0.05, 1.45, 0.72)
	_cone_between(foot, head, 0.07, 0.07, WOOD, 6)
	_cone_between(head, head + Vector3(0.75, -0.12, 0.1), 0.12, 0.02, IRON, 6)
	_cone_between(head, head + Vector3(-0.75, -0.12, 0.1), 0.12, 0.02, IRON, 6)


func _crate(size: float, at: Vector3, turn: float) -> void:
	var basis_turned := Basis(Vector3.UP, turn)
	_box(Vector3.ONE * size, at + Vector3.UP * size * 0.5, WOOD, basis_turned)
	for up: float in [0.09, 0.91]:
		_box(Vector3(size + 0.1, size * 0.14, size + 0.1), at + Vector3.UP * size * up, DARK_WOOD, basis_turned)
