@tool
class_name WindingKey
extends StagePiece
## Giant key that winds up the clockwork of a floor. It turns bit by bit.
## Origin: where its shaft goes into the wall; the key points along +Z.

@export_range(0.5, 20.0, 0.1, "suffix:m") var size: float = 2.6:
	set(value):
		size = value
		queue_rebuild()
## It turns this far at a time...
@export_range(-180.0, 180.0, 1.0, "suffix:°") var step_degrees: float = 90.0
## ...and rests in between.
@export_range(0.2, 20.0, 0.1, "suffix:s") var step_time: float = 1.8

var _key: MeshInstance3D
var _time: float = 0.0


func _process(delta: float) -> void:
	if _key == null or Engine.is_editor_hint():
		return
	_time += delta
	var steps: float = _time / step_time
	_key.rotation.z = deg_to_rad(step_degrees) * (floorf(steps) + smoothstep(0.0, 0.35, fmod(steps, 1.0)))


func _build() -> void:
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	_add_cylinder(size * 0.2, size * 0.12, Transform3D(flat, Vector3(0.0, 0.0, size * 0.06)), preload("res://materials/stages/clock_iron.tres"))
	_add_cylinder(size * 0.07, size * 0.5, Transform3D(flat, Vector3(0.0, 0.0, size * 0.25)))
	# As thick as it is tall while it turns.
	var shape := CylinderShape3D.new()
	shape.radius = size * 0.5
	shape.height = size * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := TorusMesh.new()
	ring.inner_radius = size * 0.12
	ring.outer_radius = size * 0.27
	ring.rings = 20
	ring.ring_segments = 8
	for side: float in [-1.0, 1.0]:
		MeshBuilder.append(surface, ring, Transform3D(Basis.IDENTITY, Vector3(side * size * 0.24, 0.0, 0.0)))
	surface.set_material(_material())
	_key = _add_shape_and_mesh(shape, surface.commit(), Transform3D(flat, Vector3(0.0, 0.0, size * 0.68)))
	_key.transform.basis = Basis.IDENTITY


func _default_material() -> Material:
	return preload("res://materials/stages/clock_brass.tres")
