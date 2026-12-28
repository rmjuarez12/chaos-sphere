@tool
class_name BasaltIsle
extends ForgePiece
## Column of basalt that stands in the lava, for things beside the way.
## Origin: middle of the top.

@export_range(1.0, 60.0, 0.1, "suffix:m") var radius: float = 6.0:
	set(value):
		radius = value
		queue_rebuild()
## Down into the lava.
@export_range(1.0, 80.0, 0.5, "suffix:m") var depth: float = 14.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	_cone(radius, radius * 0.97, -0.7, 0.0, STONE, Vector3.ZERO, 11)
	_cone(radius * 1.15, radius * 0.93, -depth, -0.7, _material(), Vector3.ZERO, 11)
	# Shorter columns against it.
	for i: int in 4:
		var turn: float = i * 1.7 + 0.5
		var low: float = 1.6 + 1.3 * (i % 3)
		if low < depth:
			_cone(radius * 0.34, radius * 0.3, -depth, -low, _material(), Vector3(sin(turn), 0.0, cos(turn)) * radius * 0.92, 6)


func _default_material() -> Material:
	return preload("res://materials/stages/cave_rock.tres")
