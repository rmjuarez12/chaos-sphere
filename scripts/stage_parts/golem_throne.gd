@tool
class_name GolemThrone
extends ForgePiece
## Throne as tall as a house, for the golem: its back stands against a wall, with
## a way through at its foot, and its arms reach out on both sides of the golem.
## Faces +Z. Origin: middle of the way, on the floor, at the wall.

## Of the way through.
@export var opening := Vector2(5.2, 5.2):
	set(value):
		opening = value
		queue_rebuild()
@export_range(8.0, 80.0, 0.5, "suffix:m") var height: float = 30.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(6.0, 60.0, 0.5, "suffix:m") var width: float = 17.0:
	set(value):
		width = value
		queue_rebuild()
## Free space between the arms.
@export_range(4.0, 60.0, 0.1, "suffix:m") var seat_width: float = 18.0:
	set(value):
		seat_width = value
		queue_rebuild()
@export_range(1.0, 30.0, 0.1, "suffix:m") var arm_length: float = 8.8:
	set(value):
		arm_length = value
		queue_rebuild()
## How far it goes down below the floor.
@export_range(0.0, 40.0, 0.1, "suffix:m") var depth: float = 4.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	var half: float = width * 0.5
	var way: float = opening.x * 0.5
	var shoulder: float = height * 0.72
	# The back, around the way through.
	for side: float in [-1.0, 1.0]:
		_box(Vector3(half - way, shoulder + depth, 1.6), Vector3(side * (half + way) * 0.5, (shoulder - depth) * 0.5, 0.79), BRICK)
		_box(Vector3(1.5, height * 0.86 + depth, 2.2), Vector3(side * half, (height * 0.86 - depth) * 0.5, 1.08), DARK)
		_box(Vector3(2.0, 0.6, 2.7), Vector3(side * half, height * 0.86 + 0.3, 1.3), BRONZE)
		_cone(1.15, 0.05, height * 0.86 + 0.6, height + 1.0, BRONZE, Vector3(side * half, 0.0, 1.08), 4)
		# A frame for the way through.
		_box(Vector3(0.6, opening.y + 0.3, 0.5), Vector3(side * (way + 0.32), opening.y * 0.5 + 0.15, 1.7), BRONZE)
		_box(Vector3(half - way + 0.4, 0.5, 0.5), Vector3(side * (half + way + 0.4) * 0.5, shoulder * 0.42, 1.7), BRONZE)
	_box(Vector3(opening.x + 0.02, shoulder - opening.y, 1.58), Vector3(0.0, (shoulder + opening.y) * 0.5, 0.78), BRICK)
	_box(Vector3(opening.x + 2.2, 0.8, 0.7), Vector3(0.0, opening.y + 0.4, 1.76), BRONZE)
	# Steps up to a point, with a fire in it.
	_box(Vector3(width * 0.74, height * 0.13, 1.7), Vector3(0.0, shoulder + height * 0.065, 0.84), BRICK)
	_box(Vector3(width * 0.8, 0.5, 2.1), Vector3(0.0, shoulder + height * 0.13 + 0.25, 1.04), BRONZE)
	_box(Vector3(width * 0.44, height * 0.13, 1.6), Vector3(0.0, shoulder + height * 0.195 + 0.4, 0.79), BRICK)
	_box(Vector3(width * 0.5, 0.5, 2.1), Vector3(0.0, shoulder + height * 0.26 + 0.6, 1.04), BRONZE)
	_cone(width * 0.16, 0.05, shoulder + height * 0.26 + 0.8, height * 1.18, DARK, Vector3(0.0, 0.0, 0.9), 4)
	_cone_between(Vector3(0.0, shoulder + height * 0.165, 1.6), Vector3(0.0, shoulder + height * 0.165, 1.86), 1.9, 1.9, BRONZE, 8)
	_cone_between(Vector3(0.0, shoulder + height * 0.165, 1.7), Vector3(0.0, shoulder + height * 0.165, 1.98), 1.4, 1.4, GLOW, 8)
	# The arms, with a bowl of fire at each end.
	for side: float in [-1.0, 1.0]:
		var x: float = side * (seat_width * 0.5 + 1.75)
		_box(Vector3(3.5, 4.0 + depth, arm_length), Vector3(x, (4.0 - depth) * 0.5, arm_length * 0.5 + 0.02), BRICK)
		_box(Vector3(4.1, 0.6, arm_length + 0.4), Vector3(x, 4.3, arm_length * 0.5 + 0.22), BRONZE)
		_box(Vector3(2.2, 2.2, 0.3), Vector3(x, 1.9, arm_length + 0.1), BRONZE, Basis(Vector3.BACK, PI * 0.25))
		_box(Vector3(1.3, 1.3, 0.3), Vector3(x, 1.9, arm_length + 0.24), GLOW, Basis(Vector3.BACK, PI * 0.25))
		var end := Vector3(x, 0.0, arm_length - 1.6)
		_cone(0.7, 1.5, 4.6, 5.6, DARK, end, 8)
		_cone(1.3, 0.05, 5.5, 7.6, GLOW, end, 7)
