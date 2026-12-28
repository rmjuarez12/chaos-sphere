@tool
class_name SnowPine
extends CampPiece
## Pine with snow on its branches. Origin: foot of the trunk.

@export_range(1.0, 40.0, 0.1, "suffix:m") var height: float = 5.0:
	set(value):
		height = value
		queue_rebuild()

const TIERS: int = 3


func _build() -> void:
	_cone(height * 0.05, height * 0.04, -0.6, height * 0.25, DARK_WOOD)
	for i: int in TIERS:
		var from: float = height * (0.17 + 0.24 * i)
		var tall: float = height * (0.4 - 0.03 * i)
		var wide: float = height * (0.27 - 0.06 * i)
		_cone(wide, 0.0, from, from + tall, _material())
		# The snow lies on the upper part, a bit thicker than the branches.
		_cone(wide * 0.62, 0.0, from + tall * 0.42, from + tall * 1.05, SNOW)


func _default_material() -> Material:
	return preload("res://materials/stages/camp_pine.tres")
