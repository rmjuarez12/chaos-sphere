@tool
class_name CastingMould
extends ForgePiece
## Stone mould with molten metal in it, which cools down to a sword.
## The tip points towards +Z. Origin: middle, on the ground.

@export_range(0.5, 20.0, 0.1, "suffix:m") var length: float = 3.2:
	set(value):
		length = value
		queue_rebuild()


func _build() -> void:
	var s: float = length
	var wide: float = 0.44
	_box(Vector3(wide, 0.2, 1.0) * s, Vector3(0.0, 0.1, 0.0) * s, DARK)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.07, 0.07, 1.04) * s, Vector3(side * wide * 0.5, 0.215, 0.0) * s, STONE)
		_box(Vector3(wide - 0.07, 0.066, 0.07) * s, Vector3(0.0, 0.214, side * 0.485) * s, STONE)
	_box(Vector3(0.1, 0.03, 0.56) * s, Vector3(0.0, 0.2, 0.1) * s, GLOW)
	_box(Vector3(0.071, 0.028, 0.071) * s, Vector3(0.0, 0.2, 0.38) * s, GLOW, Basis(Vector3.UP, PI * 0.25))
	_box(Vector3(0.28, 0.032, 0.05) * s, Vector3(0.0, 0.2, -0.2) * s, GLOW)
	_box(Vector3(0.05, 0.03, 0.2) * s, Vector3(0.0, 0.2, -0.32) * s, GLOW)
