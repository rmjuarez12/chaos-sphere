@tool
class_name ForgeBellows
extends ForgePiece
## Big leather bellows on a stand, which keep blowing by themselves. The nozzle
## points towards +Z. Origin: middle, on the ground.

@export_range(0.5, 20.0, 0.1, "suffix:m") var length: float = 3.0:
	set(value):
		length = value
		queue_rebuild()
## From one breath to the next.
@export_range(0.5, 20.0, 0.1, "suffix:s") var breath_duration: float = 3.2

const HINGE := Vector3(0.0, 0.62, 0.42)

var _lid: Node3D
var _elapsed: float = 0.0


func _process(delta: float) -> void:
	if _lid == null or Engine.is_editor_hint():
		return
	_elapsed += delta
	# Only ever closes from here: what's solid is the bellows at their fullest.
	_lid.scale.y = lerpf(0.45, 1.0, 0.5 + 0.5 * cos(TAU * _elapsed / breath_duration))


func _build() -> void:
	var s: float = length
	for along: float in [-0.3, 0.3]:
		_box(Vector3(0.5, 0.56, 0.1) * s, Vector3(0.0, 0.28, along) * s, DARK_WOOD)
	_box(Vector3(0.6, 0.07, 0.86) * s, Vector3(0.0, 0.59, 0.0) * s, WOOD)
	_cone_between(Vector3(0.0, 0.64, 0.4) * s, Vector3(0.0, 0.64, 0.68) * s, 0.12 * s, 0.05 * s, BRONZE)
	_lid = Node3D.new()
	_lid.position = HINGE * s
	_add_generated(_lid)
	var tilt := Basis(Vector3.RIGHT, 0.5)
	for layer: int in 5:
		var share: float = (layer + 0.5) / 5.0
		var turn := Basis(Vector3.RIGHT, 0.5 * share)
		var fold := Vector3(0.56 if layer % 2 == 0 else 0.46, 0.09, 0.8 if layer % 2 == 0 else 0.74) * s
		_add_to_lid(fold, turn * (Vector3(0.0, 0.02, -0.41) * s), turn, RED)
	_add_to_lid(Vector3(0.6, 0.07, 0.86) * s, tilt * (Vector3(0.0, 0.06, -0.42) * s), tilt, WOOD)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.6, 0.4, 0.7) * s
	var solid := CollisionShape3D.new()
	solid.shape = shape
	solid.position = Vector3(0.0, 0.82, -0.05) * s
	_add_generated(solid)


func _add_to_lid(size: Vector3, at: Vector3, turn: Basis, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = Transform3D(turn, at)
	instance.set_instance_shader_parameter(&"half_size", size * 0.5)
	_lid.add_child(instance)
