@tool
class_name CastleTower
extends CampPiece
## Round tower of the ice castle, with battlements, windows and a pointed roof.
## Solid all over. Origin: its middle, at the height of the floor beside it.

const SIDES: int = 20

@export_range(0.5, 30.0, 0.1, "suffix:m") var radius: float = 4.0:
	set(value):
		radius = value
		queue_rebuild()
## Up to the battlements, and down below the origin.
@export_range(1.0, 100.0, 0.5, "suffix:m") var height: float = 16.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 100.0, 0.5, "suffix:m") var depth: float = 4.0:
	set(value):
		depth = value
		queue_rebuild()
@export_range(0.5, 60.0, 0.5, "suffix:m") var roof_height: float = 7.0:
	set(value):
		roof_height = value
		queue_rebuild()
## Ends in a point below, for one that sticks out of a wall.
@export var hangs: bool = false:
	set(value):
		hangs = value
		queue_rebuild()
## Rows of windows, this far apart, down from the top. 0 = none.
@export_range(0, 10, 1) var window_rows: int = 2:
	set(value):
		window_rows = value
		queue_rebuild()
@export var roof_material: Material = preload("res://materials/stages/castle_roof.tres"):
	set(value):
		roof_material = value
		queue_rebuild()
@export var window_material: Material = preload("res://materials/stages/castle_window.tres"):
	set(value):
		window_material = value
		queue_rebuild()


func _build() -> void:
	_drum(radius, radius, -depth, height)
	if hangs:
		_drum(0.0, radius, -depth - radius * 1.6, -depth)
	var wide: float = radius * 1.2
	var tooth: float = radius * 0.28
	_drum(radius, wide, height, height + tooth)
	_drum(wide, wide, height + tooth, height + tooth * 2.4)
	var count: int = 10
	for i: int in count:
		var turn := Basis(Vector3.UP, TAU * i / count)
		_box(Vector3(wide * 0.34, tooth * 1.3, tooth), turn * Vector3(0.0, height + tooth * 3.0, wide - tooth * 0.56), _material(), turn)
	# The part under the roof stands back a little.
	var up: float = height + tooth * 4.4
	_drum(radius * 0.82, radius * 0.82, height + tooth * 2.4, up)
	_cone(radius * 1.12, 0.0, up, up + roof_height, roof_material, Vector3.ZERO, 12).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball(radius * 0.09, Vector3.UP * (up + roof_height), LIGHT)
	var size := Vector3(radius * 0.36, radius * 0.95, radius * 0.12)
	for row: int in window_rows:
		for side: int in 4:
			var turn := Basis(Vector3.UP, (side + row * 0.5) * PI * 0.5 + PI * 0.25)
			_box(size, turn * Vector3(0.0, height - radius * (1.0 + row * 1.7), radius - size.z * 0.5 + 0.06), window_material, turn)


func _drum(bottom: float, top: float, from: float, to: float) -> void:
	var drum: MeshInstance3D = _cone(bottom, top, from, to, _material(), Vector3.ZERO, SIDES)
	drum.set_instance_shader_parameter(&"round_radius", maxf(bottom, top))
	drum.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _default_material() -> Material:
	return preload("res://materials/stages/castle_brick.tres")
