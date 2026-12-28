@tool
class_name Snowman
extends CampPiece
## Snowman with a scarf, looking towards +Z. Origin: between his feet, if he had any.

@export_range(0.5, 10.0, 0.1, "suffix:m") var height: float = 2.4:
	set(value):
		height = value
		queue_rebuild()


func _build() -> void:
	var unit: float = height / 2.4
	_ball(0.62 * unit, Vector3.UP * 0.48 * unit, SNOW)
	_ball(0.46 * unit, Vector3.UP * 1.25 * unit, SNOW)
	_ball(0.34 * unit, Vector3.UP * 1.86 * unit, SNOW)
	_cone(0.36 * unit, 0.33 * unit, 1.55 * unit, 1.7 * unit, RED)
	_cone(0.42 * unit, 0.42 * unit, 2.08 * unit, 2.14 * unit, DARK_WOOD)
	_cone(0.27 * unit, 0.25 * unit, 2.14 * unit, 2.5 * unit, DARK_WOOD)
	_cone_between(Vector3(0.0, 1.86, 0.3) * unit, Vector3(0.0, 1.82, 0.75) * unit, 0.08 * unit, 0.0, preload("res://materials/stages/camp_flame.tres"), 8)
	for side: float in [-1.0, 1.0]:
		_ball(0.05 * unit, Vector3(0.13 * side, 1.95, 0.31) * unit, DARK_WOOD)
		_cone_between(Vector3(0.38 * side, 1.35, 0.0) * unit, Vector3(1.0 * side, 1.75, 0.1) * unit, 0.05 * unit, 0.03 * unit, DARK_WOOD, 6)
	for i: int in 2:
		_ball(0.05 * unit, Vector3(0.0, 1.15 + 0.22 * i, 0.45) * unit, DARK_WOOD)
