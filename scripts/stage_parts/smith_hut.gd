@tool
class_name SmithHut
extends ForgePiece
## Hut of a smith, with a furnace glowing inside and a chimney. The furnace's
## mouth is on the +Z side. Origin: middle of its floor.

@export var size := Vector3(5.0, 2.8, 4.4):
	set(value):
		size = value
		queue_rebuild()
@export_range(0.5, 12.0, 0.1, "suffix:m") var roof_height: float = 1.8:
	set(value):
		roof_height = value
		queue_rebuild()


func _build() -> void:
	_box(size + Vector3.UP * 0.4, Vector3.UP * (size.y * 0.5 - 0.2), BRICK)
	_gable(size.x, roof_height, size.z, size.y, BRICK)
	_roof_slabs(size.x, roof_height, size.z + 0.9, size.y, 0.3, 0.6, DARK)
	# The furnace's mouth, in a frame.
	var front: float = size.z * 0.5
	var mouth: float = size.y * 0.62
	_box(Vector3(size.x * 0.36, mouth, 0.24), Vector3(0.0, mouth * 0.5, front), GLOW)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.36, mouth + 0.36, 0.6), Vector3(side * size.x * 0.21, mouth * 0.5 + 0.1, front), BRONZE)
		_box(Vector3(0.7, 0.7, 0.2), Vector3(side * size.x * 0.36, size.y * 0.55, front), GLOW)
	_box(Vector3(size.x * 0.5, 0.36, 0.66), Vector3(0.0, mouth + 0.2, front), BRONZE)
	# The chimney.
	var at := Vector3(size.x * 0.27, 0.0, -size.z * 0.2)
	_box(Vector3(1.0, roof_height + 1.9, 1.0), at + Vector3.UP * (size.y + (roof_height + 1.9) * 0.5), BRICK)
	_box(Vector3(1.24, 0.3, 1.24), at + Vector3.UP * (size.y + roof_height + 1.9), BRONZE)
	_box(Vector3(0.7, 0.3, 0.7), at + Vector3.UP * (size.y + roof_height + 2.0), GLOW)
