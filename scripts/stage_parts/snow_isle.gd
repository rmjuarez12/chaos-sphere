@tool
class_name SnowIsle
extends CampPiece
## Floating island under a cap of snow, for things that stand beside the way.
## Its top slopes down a little, so a ball that ends up there can roll off.
## Origin: middle of the top.

@export_range(1.0, 60.0, 0.1, "suffix:m") var radius: float = 6.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(1.0, 80.0, 0.1, "suffix:m") var depth: float = 8.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	var slope: float = radius * 0.08
	_cone(radius, radius * 0.2, -slope, 0.0, SNOW, Vector3.ZERO, 20)
	_cone(radius * 0.96, radius, -slope - 0.9, -slope, SNOW, Vector3.ZERO, 20)
	_cone(radius * 0.55, radius * 0.92, -slope - 0.9 - depth * 0.45, -slope - 0.9, _material(), Vector3.ZERO, 9)
	_cone(0.0, radius * 0.55, -slope - 0.9 - depth, -slope - 0.9 - depth * 0.45, _material(), Vector3.ZERO, 7)


func _default_material() -> Material:
	return ROCK
