@tool
class_name Slope
extends StagePiece
## Straight ramp between two flat areas.
## Origin: middle of the low (start) edge of the top surface. The ramp runs
## toward -Z and climbs by angle_degrees (negative angles go downhill).
## A floor whose top is level with the origin joins it without a step.

## Distance along the incline.
@export_range(0.5, 100.0, 0.1, "suffix:m") var length: float = 8.0:
	set(value):
		length = value
		queue_rebuild()
@export_range(0.5, 50.0, 0.1, "suffix:m") var width: float = 4.0:
	set(value):
		width = value
		queue_rebuild()
@export_range(0.1, 5.0, 0.05, "suffix:m") var thickness: float = 0.5:
	set(value):
		thickness = value
		queue_rebuild()
## Incline. Positive climbs, negative descends.
@export_range(-60.0, 60.0, 0.5, "suffix:°") var angle_degrees: float = 15.0:
	set(value):
		angle_degrees = value
		queue_rebuild()


## Local position of the middle of the far edge of the top surface: put the
## next floor's top edge here.
func get_end_position() -> Vector3:
	return _incline_basis() * Vector3(0.0, 0.0, -length)


func _build() -> void:
	var incline: Basis = _incline_basis()
	var center: Vector3 = incline * Vector3(0.0, -thickness * 0.5, -length * 0.5)
	_add_floor_box(Vector3(width, thickness, length), Transform3D(incline, center))


func _incline_basis() -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(angle_degrees))


func _default_material() -> Material:
	var look := StageLook.of(self)
	if look != null and look.floor_material != null:
		return look.floor_material
	return preload("res://materials/stages/floor_01.tres")
