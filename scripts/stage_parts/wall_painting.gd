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
## follow to the right. From 4 on, how somebody in a ball beat the serpent: 4 = out of its
## way, 5 = its fangs are stuck, 6 = right against its head.
@export_range(0, 6, 1) var first_picture: int = 0:
	set(value):
		first_picture = value
		queue_rebuild()
## Of a round room, if it's on the inside of its wall. 0 = the wall is flat.
@export_range(0.0, 60.0, 0.1, "suffix:m") var room_radius: float = 0.0:
	set(value):
		room_radius = value
		queue_rebuild()


func _build() -> void:
	# Half of it is inside the wall.
	var painting: MeshInstance3D = _box(Vector3(width, height, THICKNESS), Vector3.ZERO, PAINTING)
	painting.set_instance_shader_parameter(&"first_picture", first_picture)
	painting.set_instance_shader_parameter(&"room_radius", room_radius)
	if room_radius > 0.0:
		# The shader bends it, so it needs enough corners. Its shape stays flat: the ends of
		# that are inside the wall.
		var mesh := painting.mesh.duplicate() as BoxMesh
		mesh.subdivide_width = ceili(width / 0.4)
		painting.mesh = mesh
		painting.custom_aabb = AABB(Vector3(-width, -height, -1.0) * 0.5, Vector3(width, height, 1.0 + width * width * 0.25 / room_radius))
