@tool
class_name TempleGateway
extends TribePiece
## High front of the temple with a passage through it, below the head of a stone
## serpent. Around a SectionGate it leaves no way over or around it, not even for whom
## a boulder has flung into the air. Looks toward +Z. Origin: middle of the passage,
## on the floor.

const DEPTH: float = 1.8

## Of the passage.
@export_range(1.0, 20.0, 0.1, "suffix:m") var width: float = 4.8:
	set(value):
		width = value
		queue_rebuild()
@export_range(1.0, 20.0, 0.1, "suffix:m") var height: float = 5.9:
	set(value):
		height = value
		queue_rebuild()
## Of the whole front, over the floor.
@export_range(2.0, 60.0, 0.1, "suffix:m") var total_height: float = 14.0:
	set(value):
		total_height = value
		queue_rebuild()
## Of the wall on either side of the passage.
@export_range(1.0, 30.0, 0.1, "suffix:m") var side_width: float = 6.0:
	set(value):
		side_width = value
		queue_rebuild()
@export_range(0.0, 100.0, 0.5, "suffix:m") var depth: float = 40.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	var half: float = width * 0.5
	# Next to the passage, and lower further out.
	var inner: float = side_width * 0.55
	for side: float in [-1.0, 1.0]:
		_box(Vector3(inner, total_height + depth, DEPTH), Vector3(side * (half + inner * 0.5), (total_height - depth) * 0.5, 0.0), WALL)
		var outer: float = side_width - inner
		var tall: float = total_height - 2.2
		_box(Vector3(outer, tall + depth, DEPTH - 0.2), Vector3(side * (half + inner + outer * 0.5), (tall - depth) * 0.5, 0.0), WALL)
		_box(Vector3(0.4, height, DEPTH + 0.3), Vector3(side * (half + 0.3), height * 0.5, 0.0), FADED_RED)
		_box(Vector3(outer + 0.2, 0.3, DEPTH + 0.1), Vector3(side * (half + inner + outer * 0.5), tall - 1.6, 0.0), TEAL)
	_box(Vector3(width, total_height - height, DEPTH - 0.02), Vector3(0.0, (total_height + height) * 0.5, 0.0), WALL)
	_box(Vector3(width + 1.0, 0.5, DEPTH + 0.36), Vector3(0.0, height + 0.27, 0.0), GOLD)
	_box(Vector3(width + inner * 2.0 + 0.5, 0.7, DEPTH + 0.5), Vector3(0.0, total_height + 0.3, 0.0), WALL)
	_build_face(height + 0.55, DEPTH * 0.5)


## The serpent looks down at whoever wants to come in.
func _build_face(up: float, front: float) -> void:
	for feather: int in 9:
		var turn: float = (feather - 4) * 0.34
		_box(Vector3(1.0, 3.4, 0.4), Vector3(sin(turn) * 2.7, up + 1.6 + cos(turn) * 2.5, front + 0.1 - (feather % 3) * 0.06), PAINTS[feather % 3], Basis(Vector3.FORWARD, turn))
	_box(Vector3(3.6, 2.5, 1.2), Vector3(0.0, up + 1.75, front + 0.5), STONE)
	_box(Vector3(2.4, 1.2, 1.2), Vector3(0.0, up + 0.75, front + 1.2), STONE)
	_box(Vector3(2.6, 0.3, 1.5), Vector3(0.0, up + 0.2, front + 0.9), FADED_RED)
	_ball(0.45, Vector3(0.0, up + 2.55, front + 1.05), JEWEL)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.95, 0.6, 0.3), Vector3(side * 1.05, up + 1.85, front + 1.05), EYE, Basis(Vector3.BACK, side * 0.28))
		_box(Vector3(1.4, 0.35, 0.7), Vector3(side * 1.05, up + 2.35, front + 1.05), STONE, Basis(Vector3.BACK, side * 0.28))
		_box(Vector3(0.25, 0.2, 0.1), Vector3(side * 0.45, up + 1.05, front + 1.82), DARK)
		_cone(0.03, 0.24, up - 0.6, up + 0.25, SNOW, Vector3(side * 0.85, 0.0, front + 1.35), 8)
