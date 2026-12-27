@tool
class_name ClockGear
extends StagePiece
## Big cogwheel that turns. The ball can't get through it, not even between its
## spokes. When it lies flat, it carries along what lies on it.
## Origin: its middle. It stands upright and turns around its Z axis.

@export_range(0.3, 60.0, 0.1, "suffix:m") var radius: float = 4.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(0.1, 20.0, 0.05, "suffix:m") var thickness: float = 0.8:
	set(value):
		thickness = value
		queue_rebuild()
@export_range(5, 80, 1) var teeth: int = 14:
	set(value):
		teeth = value
		queue_rebuild()
@export_range(0, 12, 1) var spokes: int = 5:
	set(value):
		spokes = value
		queue_rebuild()
## Two that mesh turn against each other, the one with more teeth more slowly.
@export_range(-360.0, 360.0, 0.5, "suffix:°/s") var degrees_per_second: float = 12.0
## Where it starts, so that its teeth fit between another one's.
@export_range(-180.0, 180.0, 0.5, "suffix:°") var start_degrees: float = 0.0:
	set(value):
		start_degrees = value
		queue_rebuild()
## For a wheel on a moving platform: it only turns as far as the platform moves
## along the wheel's X axis, as if it rolled on something below.
@export var rolls: bool = false
@export var hub_material: Material = preload("res://materials/stages/clock_copper.tres"):
	set(value):
		hub_material = value
		queue_rebuild()

var _wheel: MeshInstance3D
var _last_place: Vector3


func _ready() -> void:
	super()
	_last_place = global_position
	if not rolls and not Engine.is_editor_hint():
		constant_angular_velocity = global_basis.z.normalized() * deg_to_rad(degrees_per_second)


func _process(delta: float) -> void:
	if _wheel == null or Engine.is_editor_hint():
		return
	if rolls:
		_wheel.rotate_z(-(global_position - _last_place).dot(global_basis.x) / radius)
		_last_place = global_position
	else:
		_wheel.rotate_z(deg_to_rad(degrees_per_second) * delta)


func _build() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = thickness
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	_wheel = _add_shape_and_mesh(shape, GearMesh.create(radius, thickness, teeth, spokes, _material()), Transform3D(flat, Vector3.ZERO))
	_wheel.transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(start_degrees)), Vector3.ZERO)
	_wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_cylinder(radius * 0.2, thickness * 1.5, Transform3D(flat, Vector3.ZERO), hub_material)


func _default_material() -> Material:
	return preload("res://materials/stages/clock_brass.tres")
