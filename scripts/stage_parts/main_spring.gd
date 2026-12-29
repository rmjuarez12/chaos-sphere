@tool
class_name MainSpring
extends StagePiece
## The spring that drives a giant clockwork: a coil of steel in a brass drum, which
## slowly winds up and runs down again. Solid all over.
## Origin: its middle. It stands upright, open toward +Z.

const STEPS_PER_TURN: int = 36

@export_range(1.0, 40.0, 0.1, "suffix:m") var radius: float = 7.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(0.2, 20.0, 0.1, "suffix:m") var thickness: float = 2.4:
	set(value):
		thickness = value
		queue_rebuild()
@export_range(2.0, 12.0, 0.5) var turns: float = 5.0:
	set(value):
		turns = value
		queue_rebuild()
## How far the core turns to and fro, and how long that takes.
@export_range(0.0, 720.0, 5.0, "suffix:°") var wind_degrees: float = 120.0
@export_range(1.0, 60.0, 0.5, "suffix:s") var wind_time: float = 9.0
@export var spring_material: Material = preload("res://materials/stages/clock_steel.tres")
@export var iron_material: Material = preload("res://materials/stages/clock_iron.tres")

var _coil: MeshInstance3D
var _time: float = 0.0


func _process(delta: float) -> void:
	if _coil == null or Engine.is_editor_hint():
		return
	_time += delta
	# Wound up in small clicks, then it runs down in one go.
	var share: float = fmod(_time / wind_time, 1.0)
	var wound: float = floorf(minf(share / 0.8, 1.0) * 12.0) / 12.0 if share < 0.8 else 1.0 - smoothstep(0.8, 1.0, share)
	_coil.rotation.z = -deg_to_rad(wind_degrees) * wound


func _build() -> void:
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	# The drum: a back wall with a toothed rim around it.
	var back: MeshInstance3D = _add_cylinder(radius, thickness * 0.3, Transform3D(flat, Vector3(0.0, 0.0, -thickness * 0.35)), iron_material)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rim := MeshInstance3D.new()
	rim.mesh = GearMesh.create(radius * 1.16, thickness, 30, 0, _material(), radius * 0.95)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_generated(rim)
	var shape := CylinderShape3D.new()
	shape.radius = radius * 1.16
	shape.height = thickness
	_coil = _add_shape_and_mesh(shape, _create_coil(), Transform3D(flat, Vector3.ZERO))
	_coil.transform = Transform3D.IDENTITY
	_coil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_cylinder(radius * 0.13, thickness * 1.3, Transform3D(flat, Vector3(0.0, 0.0, thickness * 0.05)))


## A long strip of steel, wound around the core.
func _create_coil() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = roundi(turns * STEPS_PER_TURN)
	for i: int in steps:
		var share: float = (i + 0.5) / steps
		var turn: float = share * turns * TAU
		var out: float = lerpf(radius * 0.14, radius * 0.9, share)
		var part := BoxMesh.new()
		part.size = Vector3(TAU * out / STEPS_PER_TURN * 1.15, radius * 0.045, thickness * 0.62)
		var basis := Basis(Vector3.BACK, turn)
		MeshBuilder.append(surface, part, Transform3D(basis, basis * Vector3(0.0, out, 0.0) + Vector3(0.0, 0.0, thickness * 0.1)))
	surface.set_material(spring_material)
	return surface.commit()


func _default_material() -> Material:
	return preload("res://materials/stages/clock_brass.tres")
