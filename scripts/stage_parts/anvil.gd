@tool
class_name Anvil
extends ForgePiece
## Anvil on a block, with a glowing blade on it. Its horn points towards +X.
## Origin: middle, on the ground.

@export_range(0.3, 20.0, 0.1, "suffix:m") var height: float = 1.6:
	set(value):
		height = value
		queue_rebuild()


func _build() -> void:
	var s: float = height / 1.6
	_cone_between(Vector3.ZERO, Vector3.UP * 0.7 * s, 0.75 * s, 0.65 * s, DARK_WOOD, 12)
	_box(Vector3(1.1, 0.24, 0.7) * s, Vector3.UP * 0.82 * s, IRON)
	_box(Vector3(0.55, 0.3, 0.45) * s, Vector3.UP * 1.05 * s, IRON)
	_box(Vector3(1.4, 0.4, 0.62) * s, Vector3.UP * 1.4 * s, IRON)
	_cone_between(Vector3(0.7, 1.42, 0.0) * s, Vector3(1.5, 1.5, 0.0) * s, 0.24 * s, 0.03 * s, IRON, 10)
	_box(Vector3(1.5, 0.07, 0.2) * s, Vector3(-0.35, 1.63, 0.05) * s, GLOW, Basis(Vector3.UP, 0.25))
