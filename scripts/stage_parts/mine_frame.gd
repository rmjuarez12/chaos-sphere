@tool
class_name MineFrame
extends ForgePiece
## Timbers that hold up the roof of a mine: two posts and a beam across the way,
## which runs along Z. Boards can close a part of it.
## Origin: middle, on the floor.

## Between the posts.
@export_range(1.0, 30.0, 0.1, "suffix:m") var width: float = 7.6:
	set(value):
		width = value
		queue_rebuild()
## Up to the beam.
@export_range(1.0, 20.0, 0.1, "suffix:m") var height: float = 4.7:
	set(value):
		height = value
		queue_rebuild()
## How much of the way is boarded up, from the left as seen from +Z.
@export_range(0.0, 1.0, 0.01) var closed: float = 0.0:
	set(value):
		closed = value
		queue_rebuild()


func _build() -> void:
	for side: float in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 + 0.2)
		_box(Vector3(0.4, height + 0.4, 0.44), Vector3(x, height * 0.5 - 0.2, 0.0), WOOD)
		_box(Vector3(0.52, 0.16, 0.56), Vector3(x, height * 0.62, 0.0), IRON)
		var brace: float = minf(1.3, height * 0.3)
		_cone_between(Vector3(side * width * 0.5, height - brace, 0.0), Vector3(side * (width * 0.5 - brace), height, 0.0), 0.13, 0.13, DARK_WOOD, 6)
	_box(Vector3(width + 1.2, 0.42, 0.5), Vector3.UP * (height + 0.2), DARK_WOOD)
	if closed <= 0.0:
		return
	var reach: float = width * closed
	var left: float = -width * 0.5
	_box(Vector3(0.3, 2.9, 0.3), Vector3(left + reach - 0.15, 1.35, 0.0), DARK_WOOD)
	for i: int in 4:
		var turn := Basis(Vector3.BACK, [0.05, -0.09, 0.03, 0.12][i])
		_box(Vector3(reach + 0.2, 0.42, 0.14), Vector3(left + reach * 0.5, 0.4 + 0.68 * i, 0.25 + 0.012 * i), WOOD if i % 2 == 0 else DARK_WOOD, turn)
