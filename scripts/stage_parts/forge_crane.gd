@tool
class_name ForgeCrane
extends ForgePiece
## Crane that holds a pot of molten metal. Its arm points towards +Z.
## Origin: foot of the mast.

@export_range(2.0, 40.0, 0.1, "suffix:m") var height: float = 8.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(1.0, 30.0, 0.1, "suffix:m") var reach: float = 5.0:
	set(value):
		reach = value
		queue_rebuild()
## How far the pot hangs below the arm.
@export_range(0.5, 30.0, 0.1, "suffix:m") var hang: float = 3.0:
	set(value):
		hang = value
		queue_rebuild()


func _build() -> void:
	_box(Vector3(1.8, 0.8, 1.8), Vector3.UP * 0.2, BRICK)
	_box(Vector3(0.6, height, 0.6), Vector3.UP * height * 0.5, DARK_WOOD)
	_box(Vector3(0.5, 0.5, reach + 2.4), Vector3(0.0, height - 0.5, reach * 0.5 - 0.6), WOOD)
	_box(Vector3(1.1, 1.1, 1.1), Vector3(0.0, height - 0.9, -1.4), IRON)
	var brace: float = minf(reach * 0.55, height * 0.4)
	_cone_between(Vector3(0.0, height - 0.6 - brace, 0.0), Vector3(0.0, height - 0.6, brace), 0.16, 0.16, DARK_WOOD, 8)
	_cone_between(Vector3(0.0, height - 0.6, reach), Vector3(0.0, height - 0.5 - hang + 0.7, reach), 0.07, 0.07, IRON, 8)
	var pot: float = height - 0.5 - hang
	_cone(0.55, 0.95, pot - 1.1, pot, IRON, Vector3(0.0, 0.0, reach), 14)
	_cone(1.05, 1.05, pot, pot + 0.2, BRONZE, Vector3(0.0, 0.0, reach), 14)
	_cone(0.85, 0.85, pot + 0.1, pot + 0.28, GLOW, Vector3(0.0, 0.0, reach), 14)
	for side: float in [-1.0, 1.0]:
		_cone_between(Vector3(side * 0.95, pot + 0.1, reach), Vector3(0.0, pot + 0.8, reach), 0.07, 0.07, IRON, 8)
