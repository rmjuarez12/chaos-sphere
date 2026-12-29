class_name GolemArm
extends AnimatableBody3D
## Forearm and fist of the LavaGolem, which moves it from pose to pose. Planted
## in the floor its flat top is a ramp up to the elbow. It is only solid then:
## swinging, the golem itself decides whom it hits.
## Origin: the top of the elbow. The arm runs toward local +Z.

const MATERIAL: Material = preload("res://materials/stages/golem_rock.tres")
const LENGTH: float = 14.2
const HALF_WIDTH: float = 1.5
const FIST_HALF_WIDTH: float = 2.3
const FIST_LENGTH: float = 4.6

## Where it is as long as the golem's body stands straight.
var pose: Transform3D
## 0 = goes along with the golem's body, 1 = held by the floor, however the body moves.
var hold: float = 0.0

var _from: Transform3D
var _to: Transform3D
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
	_add_rock([Vector4(1.2, 0.7, -0.7, 0.0), Vector4(HALF_WIDTH, 0.95, -0.95, 3.0), Vector4(HALF_WIDTH, 0.95, -0.95, fist_start + 1.0)], 3)
	_add_rock([Vector4(1.7, 1.1, -1.1, fist_start), Vector4(FIST_HALF_WIDTH, 1.5, -1.5, fist_start + 1.0),
		Vector4(FIST_HALF_WIDTH, 1.5, -1.5, LENGTH - 0.9), Vector4(1.9, 1.1, -1.1, LENGTH)], 8)
	set_solid(false)


## `is_swing`: comes down harder and harder, instead of easing in and out.
func move_to(to: Transform3D, duration: float, is_swing: bool = false) -> void:
	_from = pose
	_to = to
	_time = 0.0
	_duration = duration
	_is_swing = is_swing
	if duration <= 0.0:
		pose = to


## `straightened`: undoes the way the body leans.
func advance(delta: float, straightened: Transform3D, wobble: Vector3) -> void:
	if _time < _duration:
		_time = minf(_time + delta, _duration)
		var share: float = _time / _duration
		share = share * share if _is_swing else smoothstep(0.0, 1.0, share)
		pose = Transform3D(_from.basis.slerp(_to.basis, share), _from.origin.lerp(_to.origin, share))
	var loose: Transform3D = pose.translated(wobble * (1.0 - hold))
	transform = loose.interpolate_with(straightened * loose, hold)
	for mesh: MeshInstance3D in _meshes:
		mesh.position = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * _tremble


func set_solid(on: bool) -> void:
	for shape: CollisionShape3D in _shapes:
		shape.disabled = not on


func is_solid() -> bool:
	return not _shapes[0].disabled


## 0 = cold rock, 1 = its cracks are wide open and glow.
func set_heat(heat: float) -> void:
	for mesh: MeshInstance3D in _meshes:
		mesh.set_instance_shader_parameter(&"heat", heat)


## How far it shakes, just before it comes loose.
func set_tremble(distance: float) -> void:
	_tremble = distance


func _add_rock(outlines: Array[Vector4], rock_seed: int) -> void:
	var rings: Array[PackedVector3Array] = RockHull.outline_corners(outlines, Basis.IDENTITY, 0.12, rock_seed)
	var shape := CollisionShape3D.new()
	shape.shape = RockHull.create_shape(rings)
	add_child(shape)
	_shapes.append(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = RockHull.create_mesh(rings, MATERIAL)
	add_child(mesh)
	_meshes.append(mesh)
