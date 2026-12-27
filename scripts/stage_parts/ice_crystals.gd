@tool
class_name IceCrystals
extends CampPiece
## Cluster of big ice crystals. Origin: middle, on the ground.

@export_range(0.5, 30.0, 0.1, "suffix:m") var height: float = 3.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(1, 12, 1) var count: int = 5:
	set(value):
		count = value
		queue_rebuild()


func _build() -> void:
	for i: int in count:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i * 0.382)
		var tall: float = height * (1.0 if i == 0 else 0.75 - 0.35 * i / count)
		var lean: Vector3 = (Vector3.UP + out * (0.0 if i == 0 else 0.5)).normalized()
		var foot: Vector3 = out * (0.0 if i == 0 else height * 0.16) + Vector3.DOWN * 0.3
		var wide: float = tall * 0.13
		_cone_between(foot, foot + lean * tall * 0.75, wide * 0.8, wide, _material(), 6)
		_cone_between(foot + lean * tall * 0.75, foot + lean * tall, wide, 0.0, _material(), 6)


func _default_material() -> Material:
	return preload("res://materials/stages/icicle.tres")
