@tool
class_name GuardRail
extends StagePiece
## Low wall that keeps the ball on the stage. Make it tall to use it as a wall.
## Origin: middle of the bottom of the start end. The rail runs toward -Z, so
## to line an edge, give it the floor's start and length and offset it sideways.

const CAP_HEIGHT: float = 0.1
const CAP_OVERHANG: float = 0.05
## Drawn this much longer at each end: where two rails meet in a corner, the end of
## one would lie exactly in the side of the other and flicker. The cap sticks out
## twice as far. Much more, and the ink outline would draw dashes there.
const END_OVERLAP: float = 0.0002

@export_range(0.2, 200.0, 0.1, "suffix:m") var length: float = 8.0:
	set(value):
		length = value
		queue_rebuild()
## Height above the floor. The ball is 1 m across; 0.6 m stops it without blocking the view.
@export_range(0.1, 20.0, 0.05, "suffix:m") var height: float = 0.6:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.05, 5.0, 0.05, "suffix:m") var thickness: float = 0.2:
	set(value):
		thickness = value
		queue_rebuild()

@export_group("Surface")
## How much the ball bounces off the rail.
@export_range(0.0, 1.0, 0.01) var bounciness: float = 0.4:
	set(value):
		bounciness = value
		_apply_surface()
## Grip along the rail. Low, so the ball slides along it instead of being spun.
@export_range(0.0, 1.0, 0.01) var friction: float = 0.1:
	set(value):
		friction = value
		_apply_surface()

var _wall: MeshInstance3D
var _cap: MeshInstance3D
var _shape: CollisionShape3D
var _start_shift: float = 0.0
var _end_shift: float = 0.0
var _is_fitted: bool = false


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		RailPosts.add_to.call_deferred(get_parent())


## What it's made of.
func get_look() -> Material:
	return _material()


## Moves both ends along the rail, forward if above 0, so that they meet a post.
func fit(start: float, end: float) -> void:
	_start_shift = start
	_end_shift = end
	_is_fitted = true
	_place()


func _build() -> void:
	_apply_surface()
	_wall = _add_box(Vector3(thickness, height, length), Transform3D.IDENTITY)
	_shape = _generated_nodes[0]
	_add_cap()
	_place()


## Only for looks: sticks out a little to the sides, and barely over the top so
## the ball still rolls on the rail itself.
func _add_cap() -> void:
	var mesh := BoxMesh.new()
	mesh.material = _material()
	_cap = MeshInstance3D.new()
	_cap.mesh = mesh
	_cap.set_instance_shader_parameter(&"cap", 1.0)
	_add_generated(_cap)


func _place() -> void:
	var from: float = _start_shift
	var long: float = maxf(length + _end_shift - from, 0.02)
	var middle := Vector3(0.0, height * 0.5, -(from + long * 0.5))
	(_shape.shape as BoxShape3D).size = Vector3(thickness, height, long)
	_shape.position = middle
	(_wall.mesh as BoxMesh).size = Vector3(thickness, height, long + END_OVERLAP * 2.0)
	# On a ramp its ends are drawn upright, so that they stay inside the posts.
	var lean := Basis.IDENTITY
	if _is_fitted:
		var up: Vector3 = basis.inverse() * Vector3.UP
		lean.y = Vector3(0.0, 1.0, up.z / up.y)
	_wall.transform = Transform3D(lean, lean * middle)
	_wall.set_instance_shader_parameter(&"half_size", Vector3(thickness, height, long) * 0.5)
	(_cap.mesh as BoxMesh).size = Vector3(thickness + CAP_OVERHANG * 2.0, CAP_HEIGHT, long + END_OVERLAP * 4.0)
	_cap.transform = Transform3D(lean, lean * Vector3(0.0, height + 0.01 - CAP_HEIGHT * 0.5, middle.z))


func _apply_surface() -> void:
	# Runtime only, so the editor doesn't save a generated material into scenes.
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if physics_material_override == null:
		physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = bounciness
	physics_material_override.friction = friction


func _default_material() -> Material:
	var look := StageLook.of(self)
	if look != null and look.rail_material != null:
		return look.rail_material
	return preload("res://materials/stages/rail_01.tres")
