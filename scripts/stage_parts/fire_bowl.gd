@tool
class_name FireBowl
extends TribeTorch
## Bowl of fire on a stone column of the temple. Origin: middle, at the height of the
## floor beside it.


func _build() -> void:
	var foot: float = 0.4
	_box(Vector3(1.0, foot + depth, 1.0), Vector3(0.0, (foot - depth) * 0.5, 0.0), WALL)
	_cone(0.36, 0.27, foot, height - 0.62, STONE, Vector3.ZERO, 10)
	_cone(0.34, 0.34, height - 0.7, height - 0.58, GOLD, Vector3.ZERO, 10)
	# The bowl, rounder below, with a thick rim.
	_cone(0.26, 0.56, height - 0.6, height - 0.36, STONE, Vector3.ZERO, 14)
	_cone(0.56, 0.68, height - 0.36, height - 0.08, STONE, Vector3.ZERO, 14)
	_cone(0.74, 0.74, height - 0.12, height, SHADE, Vector3.ZERO, 14)
	_cone(0.62, 0.4, height - 0.01, height + 0.1, DARK, Vector3.ZERO, 10)
	for i: int in 4:
		var turn := Basis(Vector3.UP, i * TAU / 4.0)
		_box(Vector3(0.24, 0.24, 0.12), turn * Vector3(0.0, height - 0.24, 0.64), TEAL if i % 2 == 0 else FADED_RED, turn)
	_add_flame(1.1, 1.75, height + 0.02)
