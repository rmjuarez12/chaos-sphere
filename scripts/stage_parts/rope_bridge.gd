@tool
class_name RopeBridge
extends TreePiece
## Bridge of planks that hangs on ropes between two treehouses.
## Origin: middle of the start edge, on top. It runs toward -Z.

const STEP: float = 0.62

@export_range(1.0, 100.0, 0.1, "suffix:m") var length: float = 14.0:
	set(value):
		length = value
		queue_rebuild()
## Of the far end over the start.
@export_range(-40.0, 40.0, 0.1, "suffix:m") var rise: float = 0.0:
	set(value):
		rise = value
		queue_rebuild()
@export_range(0.0, 20.0, 0.1, "suffix:m") var sag: float = 1.6:
	set(value):
		sag = value
		queue_rebuild()
@export_range(0.5, 10.0, 0.1, "suffix:m") var width: float = 1.8:
	set(value):
		width = value
		queue_rebuild()


func _build() -> void:
	var planks: int = maxi(2, roundi(length / STEP))
	for i: int in planks:
		var pose: Transform3D = _pose((i + 0.5) / planks)
		_draw_box(Vector3(width, 0.12, STEP * 0.84), pose.translated_local(Vector3.DOWN * 0.06), PLANKS)
	var parts: int = maxi(2, ceili(length / 2.4))
	for i: int in parts:
		var from: Vector3 = _point(float(i) / parts)
		var to: Vector3 = _point(float(i + 1) / parts)
		for side: float in [-1.0, 1.0]:
			var out := Vector3(side * width * 0.5, 0.0, 0.0)
			_draw_cone(from + out + Vector3.UP * 1.0, to + out + Vector3.UP * 1.0, 0.05, 0.05, ROPE)
			_draw_cone(from + out + Vector3.DOWN * 0.1, to + out + Vector3.DOWN * 0.1, 0.06, 0.06, ROPE)
			_draw_cone(from + out + Vector3.DOWN * 0.1, from + out + Vector3.UP * 1.0, 0.04, 0.04, ROPE)
		# Solid from the planks up to the ropes on both sides.
		var pose: Transform3D = _pose((i + 0.5) / parts)
		pose.origin = (from + to) * 0.5
		var reach: float = from.distance_to(to)
		_add_solid_box(Vector3(width, 0.12, reach), pose.translated_local(Vector3.DOWN * 0.06))
		for side: float in [-1.0, 1.0]:
			_add_solid_box(Vector3(0.12, 1.1, reach), pose.translated_local(Vector3(side * width * 0.5, 0.45, 0.0)))
	_finish_drawing()


func _point(share: float) -> Vector3:
	return Vector3(0.0, rise * share - sag * 4.0 * share * (1.0 - share), -length * share)


func _pose(share: float) -> Transform3D:
	var slope: float = (rise - sag * 4.0 * (1.0 - 2.0 * share)) / length
	return Transform3D(Basis(Vector3.RIGHT, atan(slope)), _point(share))
