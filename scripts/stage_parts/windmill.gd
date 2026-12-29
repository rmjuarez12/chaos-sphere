@tool
class_name Windmill
extends StagePiece
## Big windmill that floats in the sky. Solid, its sails too.
## Origin: its middle, at the height of the path that leads past it. Its sails are
## on the +Z side.

@export_range(1.0, 30.0, 0.1, "suffix:m") var radius: float = 5.5:
	set(value):
		radius = value
		queue_rebuild()
@export_range(2.0, 100.0, 0.5, "suffix:m") var height: float = 11.0:
	set(value):
		height = value
		queue_rebuild()
## How far down it goes below the path.
@export_range(0.0, 100.0, 0.5, "suffix:m") var depth: float = 2.0:
	set(value):
		depth = value
		queue_rebuild()
@export_range(1.0, 50.0, 0.1, "suffix:m") var sail_length: float = 6.5:
	set(value):
		sail_length = value
		queue_rebuild()
@export_range(-360.0, 360.0, 1.0, "suffix:°/s") var degrees_per_second: float = -24.0
@export var trim_material: Material = preload("res://materials/stages/clock_brass.tres")
@export var roof_material: Material = preload("res://materials/stages/clock_roof.tres")
@export var sail_material: Material = preload("res://materials/stages/clock_sail.tres")
@export var light_material: Material = preload("res://materials/stages/clock_lamp.tres")
@export var iron_material: Material = preload("res://materials/stages/clock_iron.tres")

var _sails: MeshInstance3D


func _process(delta: float) -> void:
	if _sails != null and not Engine.is_editor_hint():
		_sails.rotate_z(deg_to_rad(degrees_per_second) * delta)


func _build() -> void:
	var top: float = radius * 0.68
	_cone(radius, radius, -depth, 0.0, _material())
	_cone(top, radius, 0.0, height, _material())
	_cone(radius * 1.06, radius * 1.06, -depth - 0.5, -depth, trim_material)
	_cone(radius, radius * 0.1, -depth - 0.5 - radius * 1.1, -depth - 0.5, roof_material, true)
	_cone(radius * 0.88, radius * 0.88, height * 0.45, height * 0.45 + 0.4, trim_material)
	_cone(top * 1.15, top * 1.15, height, height + 0.5, trim_material)
	_cone(0.0, top * 1.12, height + 0.5, height + 0.5 + radius * 0.95, roof_material)
	# Lit windows, all around.
	for i: int in 8:
		var turn := Basis(Vector3.UP, TAU * (i + 0.5) / 8.0)
		var up: float = height * (0.25 if i % 2 == 0 else 0.68)
		var out: float = lerpf(radius, top, up / height)
		for part: int in 2:
			var size: float = 1.0 - part * 0.28
			_no_shadow(_add_box(Vector3(radius * 0.27, radius * 0.42, 0.5) * Vector3(size, size, 1.0),
				Transform3D(turn, turn * Vector3(0.0, up, out - 0.1 + part * 0.08)), trim_material if part == 0 else light_material))
	# The sails turn as one, and so does what stops the ball.
	var axle: float = height * 0.86
	var out_front: float = radius * 1.12
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	_no_shadow(_add_cylinder(radius * 0.09, radius * 0.8, Transform3D(flat, Vector3(0.0, axle, radius * 0.85)), iron_material))
	var disc := CylinderShape3D.new()
	disc.radius = sail_length
	disc.height = 0.4
	_sails = _add_shape_and_mesh(disc, _create_sails(), Transform3D(flat, Vector3(0.0, axle, out_front)))
	_sails.transform.basis = Basis.IDENTITY
	_no_shadow(_sails)


func _cone(top: float, bottom: float, from: float, to: float, material: Material, is_point_down: bool = false) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = to - from
	mesh.radial_segments = 10 if not is_point_down else 7
	mesh.rings = 0
	mesh.material = material
	_no_shadow(_add_shape_and_mesh(MeshBuilder.create_convex_shape(mesh), mesh, Transform3D(Basis.IDENTITY, Vector3.UP * (from + to) * 0.5)))


func _create_sails() -> ArrayMesh:
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arm := BoxMesh.new()
	arm.size = Vector3(sail_length * 0.045, sail_length, 0.3)
	var bar := BoxMesh.new()
	bar.size = Vector3(sail_length * 0.27, sail_length * 0.025, 0.2)
	var sheet := BoxMesh.new()
	sheet.size = Vector3(sail_length * 0.22, sail_length * 0.72, 0.08)
	var hub := CylinderMesh.new()
	hub.top_radius = sail_length * 0.09
	hub.bottom_radius = sail_length * 0.09
	hub.height = 0.6
	MeshBuilder.append(frame, hub, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	for i: int in 4:
		var turn := Basis(Vector3.BACK, TAU * i / 4.0)
		MeshBuilder.append(frame, arm, Transform3D(turn, turn * Vector3(0.0, sail_length * 0.5, 0.0)))
		MeshBuilder.append(cloth, sheet, Transform3D(turn, turn * Vector3(sail_length * 0.13, sail_length * 0.6, 0.0)))
		for rung: int in 5:
			MeshBuilder.append(frame, bar, Transform3D(turn, turn * Vector3(sail_length * 0.12, sail_length * (0.24 + 0.18 * rung), 0.0)))
	frame.set_material(trim_material)
	cloth.set_material(sail_material)
	return cloth.commit(frame.commit())


func _no_shadow(part: MeshInstance3D) -> void:
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _default_material() -> Material:
	return preload("res://materials/stages/clock_stone.tres")
