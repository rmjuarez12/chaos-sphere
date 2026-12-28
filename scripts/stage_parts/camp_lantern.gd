@tool
class_name CampLantern
extends CampPiece
## Lantern on a wooden post with a cap of snow. Goes on the corner of a floor,
## over the rails. Origin: middle, at the height of the floor.

@export_range(1.0, 20.0, 0.1, "suffix:m") var height: float = 2.6:
	set(value):
		height = value
		queue_rebuild()
## How far its foot goes down along the side of the floor.
@export_range(0.0, 10.0, 0.05, "suffix:m") var depth: float = 1.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	_box(Vector3(0.34, depth + height - 0.7, 0.34), Vector3.UP * (height - 0.7 - depth) * 0.5, _material())
	_box(Vector3(0.62, 0.1, 0.62), Vector3.UP * (height - 0.67), DARK_WOOD)
	_box(Vector3(0.42, 0.52, 0.42), Vector3.UP * (height - 0.36), LIGHT)
	_box(Vector3(0.62, 0.1, 0.62), Vector3.UP * (height - 0.05), DARK_WOOD)
	_cone(0.5, 0.08, height, height + 0.32, SNOW, Vector3.ZERO, 8)


func _default_material() -> Material:
	return WOOD
