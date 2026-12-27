@tool
class_name ClockDial
extends MeshInstance3D
## Face of a clock painted on a floor, with twelve marks. It has no hands of its own:
## put something that turns in its middle.
## Origin: its middle, on the floor. Twelve is toward -Z.

## Just high enough not to flicker.
const LIFT: float = 0.02

@export_range(1.0, 50.0, 0.1, "suffix:m") var radius: float = 9.0:
	set(value):
		radius = value
		_rebuild()
@export var face_material: Material = preload("res://materials/stages/clock_dial.tres"):
	set(value):
		face_material = value
		_rebuild()


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rebuild()


func _rebuild() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = LIFT * 2.0
	disc.radial_segments = 64
	disc.rings = 0
	disc.cap_bottom = false
	disc.material = face_material
	mesh = disc
