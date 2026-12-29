@tool
class_name WallPainting
extends TribePiece
## Faded pictures on a wall of the temple. A long one tells a longer story.
## Origin: middle, on the wall. It looks toward +Z.

const PAINTING: Material = preload("res://materials/stages/wall_painting.tres")
const THICKNESS: float = 0.12

@export_range(0.5, 60.0, 0.1, "suffix:m") var width: float = 6.0:
	set(value):
		width = value
		queue_rebuild()
@export_range(0.5, 20.0, 0.1, "suffix:m") var height: float = 3.0:
	set(value):
		height = value
		queue_rebuild()
## 0 = the serpent, 1 = people under the sun, 2 = the temple, 3 = a bird. The next ones
## follow to the right.
@export_range(0, 3, 1) var first_picture: int = 0:
	set(value):
		first_picture = value
		queue_rebuild()


func _build() -> void:
	# Half of it is inside the wall.
	_box(Vector3(width, height, THICKNESS), Vector3.ZERO, PAINTING).set_instance_shader_parameter(&"first_picture", first_picture)
