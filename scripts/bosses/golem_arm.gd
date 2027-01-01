class_name GolemArm
extends AnimatableBody3D
## Forearm and fist of the LavaGolem, which moves it from pose to pose. Planted
## in the floor its flat top is a ramp up to the elbow. It is only solid then:
## swinging, the golem itself decides whom it hits.
## Origin: the top of the elbow. The arm runs toward local +Z.

## What it looks like, see source_art/bosses/build_golem.py.
const LOOK: PackedScene = preload("res://assets/bosses/golem_arm.glb")
const LENGTH: float = 14.2
const HALF_WIDTH: float = 1.5
const FIST_HALF_WIDTH: float = 2.3
const FIST_LENGTH: float = 4.6

## Where it is as long as the golem's body stands straight.
var pose: Transform3D
## 0 = goes along with the golem's body, 1 = held by the floor, however the body moves.
var hold: float = 0.0
## What holds its elbow. As solid and as hot as the arm.
var upper_arm: GolemUpperArm

var _from: Transform3D
var _to: Transform3D
## Of the elbow, halfway: how far it swings out.
var _detour: Vector3
var _time: float = 0.0
var _duration: float = 0.0
var _is_swing: bool = false
var _tremble: float = 0.0
var _meshes: Array[MeshInstance3D] = []
var _shapes: Array[CollisionShape3D] = []


func _init() -> void:
	collision_layer = StagePiece.STAGE_LAYER
	collision_mask = 0
	sync_to_physics = false


func _ready() -> void:
	var fist_start: float = LENGTH - FIST_LENGTH
	_add_shape([Vector4(1.2, 0.7, -0.7, 0.0), Vector4(HALF_WIDTH, 0.95, -0.95, 3.0), Vector4(HALF_WIDTH, 0.95, -0.95, fist_start + 1.0)])
	_add_shape([Vector4(1.7, 1.1, -1.1, fist_start), Vector4(FIST_HALF_WIDTH, 1.5, -1.5, fist_start + 1.0),
		Vector4(FIST_HALF_WIDTH, 1.5, -1.5, LENGTH - 0.9), Vector4(1.9, 1.1, -1.1, LENGTH)])
	var look: Node = LOOK.instantiate()
	add_child(look)
	for mesh: Node in look.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mesh as MeshInstance3D)
	set_solid(false)


## `is_swing`: comes down harder and harder, instead of easing in and out.
## `detour`: how far off the straight line the elbow is halfway.
func move_to(to: Transform3D, duration: float, is_swing: bool = false, detour := Vector3.ZERO) -> void:
	_from = pose
	_to = to
	_time = 0.0
	_duration = duration
	_is_swing = is_swing
	_detour = detour
	if duration <= 0.0:
		pose = to


## `straightened`: undoes the way the body leans.
func advance(delta: float, straightened: Transform3D, wobble: Vector3) -> void:
	if _time < _duration:
		_time = minf(_time + delta, _duration)
		var share: float = _time / _duration
		share = share * share if _is_swing else smoothstep(0.0, 1.0, share)
		pose = Transform3D(_from.basis.slerp(_to.basis, share), _from.origin.lerp(_to.origin, share) + _detour * sin(PI * share))
	var loose: Transform3D = pose.translated(wobble * (1.0 - hold))
	transform = loose.interpolate_with(straightened * loose, hold)
	for mesh: MeshInstance3D in _meshes:
		mesh.position = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * _tremble


func set_solid(on: bool) -> void:
	for shape: CollisionShape3D in _shapes:
		shape.disabled = not on
	if upper_arm != null:
		upper_arm.set_solid(on)


func is_solid() -> bool:
	return not _shapes[0].disabled


## 0 = cold rock, 1 = its cracks are wide open and glow.
func set_heat(heat: float) -> void:
	for mesh: MeshInstance3D in _meshes:
		mesh.set_instance_shader_parameter(&"heat", heat)
	if upper_arm != null:
		upper_arm.set_heat(heat)


## Lets the camera see this place through it, this far around. 0 = no hole.
func set_window(place: Vector3, size: float) -> void:
	for mesh: MeshInstance3D in _meshes + upper_arm.get_stones():
		mesh.set_instance_shader_parameter(&"window", Vector4(place.x, place.y, place.z, size))


## How far it shakes, just before it comes loose.
func set_tremble(distance: float) -> void:
	_tremble = distance


func _add_shape(outlines: Array[Vector4]) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = RockHull.create_shape(RockHull.outline_corners(outlines, Basis.IDENTITY, 0.0, 0))
	add_child(shape)
	_shapes.append(shape)
