@tool
class_name SkyEngine
extends StagePiece
## What keeps a floor up in the sky: a brass machine under it, with cogwheels and
## a propeller. Origin: the middle of the floor's underside.

@export_range(0.5, 20.0, 0.1, "suffix:m") var size: float = 4.0:
	set(value):
		size = value
		queue_rebuild()
@export_range(-1080.0, 1080.0, 5.0, "suffix:°/s") var degrees_per_second: float = 200.0
@export var copper_material: Material = preload("res://materials/stages/clock_copper.tres")
@export var iron_material: Material = preload("res://materials/stages/clock_iron.tres")

var _propeller: MeshInstance3D
var _wheels: Array[MeshInstance3D] = []


func _process(delta: float) -> void:
	if _propeller == null or Engine.is_editor_hint():
		return
	_propeller.rotate_y(deg_to_rad(degrees_per_second) * delta)
	for i: int in _wheels.size():
		_wheels[i].rotate_object_local(Vector3.BACK, deg_to_rad(degrees_per_second) * 0.15 * (1.0 if i % 2 == 0 else -1.0) * delta)


func _build() -> void:
	_wheels.clear()
	_drum(size * 0.5, size * 0.5, 0.0, size * 0.14, iron_material)
	_drum(size * 0.4, size * 0.4, size * 0.14, size * 0.36, _material())
	_drum(size * 0.44, size * 0.44, size * 0.5, size * 0.08, iron_material)
	_drum(size * 0.38, size * 0.14, size * 0.58, size * 0.34, copper_material)
	_drum(size * 0.06, size * 0.06, size * 0.92, size * 0.26, iron_material)
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5 + PI * 0.25)
		var shape := CylinderShape3D.new()
		shape.radius = size * 0.17
		shape.height = size * 0.08
		var at: Vector3 = turn * Vector3(0.0, 0.0, size * 0.42) + Vector3.DOWN * size * 0.32
		var wheel: MeshInstance3D = _add_shape_and_mesh(shape,
			GearMesh.create(size * 0.17, size * 0.08, 9, 0, copper_material), Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), at))
		wheel.transform = Transform3D(turn, at)
		wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wheels.append(wheel)
	var disc := CylinderShape3D.new()
	disc.radius = size * 0.62
	disc.height = size * 0.08
	_propeller = _add_shape_and_mesh(disc, _create_propeller(), Transform3D(Basis.IDENTITY, Vector3.DOWN * size * 1.1))
	_propeller.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _drum(top: float, bottom: float, from: float, tall: float, material: Material) -> void:
	var drum: MeshInstance3D = _add_cylinder(maxf(top, bottom), tall, Transform3D(Basis.IDENTITY, Vector3.DOWN * (from + tall * 0.5)), material)
	(drum.mesh as CylinderMesh).top_radius = top
	(drum.mesh as CylinderMesh).bottom_radius = bottom
	(drum.mesh as CylinderMesh).radial_segments = 20
	drum.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Three blades, each at a slant.
func _create_propeller() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade := BoxMesh.new()
	blade.size = Vector3(size * 0.2, size * 0.03, size * 0.56)
	for i: int in 3:
		var turn := Basis(Vector3.UP, TAU * i / 3.0)
		MeshBuilder.append(surface, blade, Transform3D(turn * Basis(Vector3.BACK, 0.4), turn * Vector3(0.0, 0.0, size * 0.32)))
	surface.set_material(_material())
	return surface.commit()


func _default_material() -> Material:
	return preload("res://materials/stages/clock_brass.tres")
