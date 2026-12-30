@tool
class_name TrunkWindow
extends TreePiece
## Round window with a light inside and a little roof of dry leaves, in the trunk of
## a giant tree. Origin: middle of the trunk, at the height of the window's middle. It
## looks toward +Z.

## Of the trunk.
@export_range(0.5, 30.0, 0.1, "suffix:m") var trunk_radius: float = 5.5:
	set(value):
		trunk_radius = value
		queue_rebuild()
@export_range(0.2, 5.0, 0.05, "suffix:m") var size: float = 0.9:
	set(value):
		size = value
		queue_rebuild()
@export var paint: Material = TEAL:
	set(value):
		paint = value
		queue_rebuild()


func _build() -> void:
	var out := Vector3.BACK * trunk_radius
	_draw_solid_cone(out + Vector3.FORWARD * 0.6, out + Vector3.BACK * 0.2, size * 1.3, size * 1.3, POST, 16)
	_draw_cone(out, out + Vector3.BACK * 0.26, size * 1.12, size * 1.12, paint, 16)
	_draw_cone(out, out + Vector3.BACK * 0.32, size * 0.92, size * 0.92, EYE, 16)
	_draw_box(Vector3(size * 1.9, 0.12, 0.14), Transform3D(Basis.IDENTITY, out + Vector3.BACK * 0.34), POST)
	_draw_box(Vector3(0.12, size * 1.9, 0.12), Transform3D(Basis.IDENTITY, out + Vector3.BACK * 0.34), POST)
	# The little roof, half of it inside the trunk.
	_draw_solid_cone(out + Vector3.UP * size * 1.25, out + Vector3.UP * size * 2.5, size * 1.9, size * 0.15, THATCH, 14)
	for side: float in [-1.0, 1.0]:
		_draw_lantern(out + Vector3(side * size * 1.35, size * 1.3, size * 0.75), 0.15, 0.4, FADED_RED)
	_finish_drawing()
