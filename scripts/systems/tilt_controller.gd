class_name TiltController
extends Node
## Turns player input into a smoothed "stage tilt".
##
## The stage itself never moves. Instead this node produces a tilt Basis that
## other systems consume: the level feeds it to the ball as a rotated gravity
## direction, and (in a later step) the camera will use it to tilt the view.
## This node knows nothing about the ball or the camera rig.

## Emitted every physics tick in which the tilt changed.
signal tilt_changed(tilt_basis: Basis)

@export_group("Tilt")
## Maximum stage tilt at full stick deflection.
@export_range(0.0, 45.0, 0.5, "suffix:°") var max_tilt_degrees: float = 23.0
## How fast the tilt moves toward the stick position (fraction of full tilt per second).
@export_range(0.1, 30.0, 0.1) var tilt_response_speed: float = 7.0
## How fast the tilt returns to level when the stick is released.
@export_range(0.1, 30.0, 0.1) var return_speed: float = 5.0
## Radial stick deadzone (0..1).
@export_range(0.0, 0.9, 0.01) var input_deadzone: float = 0.15

@export_group("References")
## Input is interpreted relative to this node's facing (usually the camera),
## so "forward" always means "away from the camera". If empty, world axes are used.
@export var reference_camera: Node3D

## When false, stick input is ignored and the tilt eases back to level.
var input_enabled: bool = true

## Current tilt as a rotation. Gravity direction = tilt_basis * Vector3.DOWN.
var tilt_basis: Basis = Basis.IDENTITY

## Current tilt as a horizontal world-space vector, length 0..1 (1 = max tilt).
var _current_tilt: Vector3 = Vector3.ZERO


func _ready() -> void:
	# Run before other physics callbacks so consumers see this tick's tilt.
	process_physics_priority = -10


func _physics_process(delta: float) -> void:
	var input_vector := Vector2.ZERO
	if input_enabled:
		input_vector = Input.get_vector(
			"tilt_left", "tilt_right", "tilt_back", "tilt_forward", input_deadzone
		)
	var target_tilt: Vector3 = _input_to_world(input_vector)
	var speed: float = return_speed if target_tilt.is_zero_approx() else tilt_response_speed

	var previous_tilt: Vector3 = _current_tilt
	_current_tilt = _current_tilt.move_toward(target_tilt, speed * delta)
	if _current_tilt.is_equal_approx(previous_tilt):
		return

	tilt_basis = _build_tilt_basis(_current_tilt)
	tilt_changed.emit(tilt_basis)


## Instantly levels the stage (e.g. on respawn).
func reset_tilt() -> void:
	_current_tilt = Vector3.ZERO
	tilt_basis = Basis.IDENTITY
	tilt_changed.emit(tilt_basis)


## Unit vector gravity should point along for the current tilt.
func get_gravity_direction() -> Vector3:
	return tilt_basis * Vector3.DOWN


func _input_to_world(input_vector: Vector2) -> Vector3:
	var right := Vector3.RIGHT
	var forward := Vector3.FORWARD
	if reference_camera != null:
		var camera_basis: Basis = reference_camera.global_basis
		var flat_right := Vector3(camera_basis.x.x, 0.0, camera_basis.x.z)
		var flat_forward := Vector3(-camera_basis.z.x, 0.0, -camera_basis.z.z)
		if flat_right.length_squared() > 0.0001 and flat_forward.length_squared() > 0.0001:
			right = flat_right.normalized()
			forward = flat_forward.normalized()
	return right * input_vector.x + forward * input_vector.y


## Rotates "down" toward the tilt direction by an angle proportional to its strength.
func _build_tilt_basis(tilt: Vector3) -> Basis:
	var strength: float = tilt.length()
	if strength < 0.0001:
		return Basis.IDENTITY
	var axis: Vector3 = Vector3.DOWN.cross(tilt / strength).normalized()
	return Basis(axis, deg_to_rad(max_tilt_degrees) * strength)
