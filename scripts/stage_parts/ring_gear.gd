@tool
class_name RingGear
extends StagePiece
## Huge cogwheel without spokes that a path runs through. It turns around the path.
## Origin: its middle. It stands upright and turns around its Z axis.

const PARTS: int = 24

## Up to the tips of its teeth, and of the hole.
@export_range(1.0, 60.0, 0.1, "suffix:m") var radius: float = 11.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(0.5, 60.0, 0.1, "suffix:m") var hole_radius: float = 8.5:
	set(value):
		hole_radius = value
		queue_rebuild()
@export_range(0.1, 20.0, 0.05, "suffix:m") var thickness: float = 1.4:
	set(value):
		thickness = value
		queue_rebuild()
@export_range(5, 80, 1) var teeth: int = 28:
	set(value):
		teeth = value
		queue_rebuild()
@export_range(-360.0, 360.0, 0.5, "suffix:°/s") var degrees_per_second: float = 14.0
@export var rim_material: Material = preload("res://materials/stages/clock_copper.tres")

var _wheel: Node3D


func _process(delta: float) -> void:
	if _wheel != null and not Engine.is_editor_hint():
		_wheel.rotate_z(deg_to_rad(degrees_per_second) * delta)


func _build() -> void:
	_wheel = Node3D.new()
	_add_generated(_wheel)
	_add_ring(GearMesh.create(radius, thickness, teeth, 0, _material(), hole_radius + 0.5))
	# A copper lining with bolts, so that you can see it turn.
	var lining := SurfaceTool.new()
	lining.begin(Mesh.PRIMITIVE_TRIANGLES)
	var part := BoxMesh.new()
	var long: float = TAU * (hole_radius + 0.5) / PARTS
	part.size = Vector3(long * 1.03, 0.5, thickness * 1.35)
	var bolt := BoxMesh.new()
	bolt.size = Vector3(0.7, 0.7, thickness * 1.6)
	for i: int in PARTS:
		var turn := Basis(Vector3.BACK, TAU * i / PARTS)
		MeshBuilder.append(lining, part, Transform3D(turn, turn * Vector3(0.0, hole_radius + 0.25, 0.0)))
		if i % 3 == 0:
			MeshBuilder.append(lining, bolt, Transform3D(turn, turn * Vector3(0.0, hole_radius + 0.45, 0.0)))
		# What stops the ball stands still: a ring looks the same all around.
		var shape := BoxShape3D.new()
		shape.size = Vector3(TAU * radius / PARTS * 1.05, radius - hole_radius, thickness)
		var solid := CollisionShape3D.new()
		solid.shape = shape
		solid.transform = Transform3D(turn, turn * Vector3(0.0, (radius + hole_radius) * 0.5, 0.0))
		_add_generated(solid)
	lining.set_material(rim_material)
	_add_ring(lining.commit())


func _add_ring(mesh: Mesh) -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wheel.add_child(ring)


func _default_material() -> Material:
	return preload("res://materials/stages/clock_brass.tres")
