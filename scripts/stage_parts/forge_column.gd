@tool
class_name ForgeColumn
extends ForgePiece
## Brick column from the smiths' halls, with bronze rings around it.
## Origin: its middle, at the height of the floor.

@export_range(0.2, 10.0, 0.05, "suffix:m") var radius: float = 1.5:
	set(value):
		radius = value
		queue_rebuild()
@export_range(1.0, 80.0, 0.1, "suffix:m") var height: float = 14.0:
	set(value):
		height = value
		queue_rebuild()
## How far it goes down below the floor.
@export_range(0.0, 60.0, 0.1, "suffix:m") var depth: float = 0.0:
	set(value):
		depth = value
		queue_rebuild()
## Its top has broken off.
@export var is_broken: bool = false:
	set(value):
		is_broken = value
		queue_rebuild()


func _build() -> void:
	var r: float = radius
	_cone(r * 1.35, r * 1.35, -depth, r * 0.7, DARK, Vector3.ZERO, 8)
	_cone(r * 1.2, r * 1.2, r * 0.7, r * 0.95, BRONZE, Vector3.ZERO, 8)
	if is_broken:
		_cone(r, r * 0.95, r * 0.95, height * 0.86, BRICK, Vector3.ZERO, 10)
		# What's left of the next stones.
		for i: int in 3:
			var turn: float = i * 2.2
			var at := Vector3(cos(turn), 0.0, sin(turn)) * r * 0.42
			var top: float = height * (0.9 + 0.05 * i)
			_box(Vector3(r * 0.8, top - height * 0.8, r * 0.8), at + Vector3.UP * (top + height * 0.8) * 0.5, BRICK, Basis(Vector3.UP, turn))
		return
	_cone(r, r * 0.88, r * 0.95, height - r * 0.9, BRICK, Vector3.ZERO, 10)
	_cone(r * 1.04, r * 1.04, height * 0.5, height * 0.5 + r * 0.24, BRONZE, Vector3.ZERO, 10)
	_cone(r * 0.96, r * 1.4, height - r * 0.9, height - r * 0.35, BRONZE, Vector3.ZERO, 8)
	_box(Vector3(r * 2.9, r * 0.35, r * 2.9), Vector3.UP * (height - r * 0.175), DARK)
