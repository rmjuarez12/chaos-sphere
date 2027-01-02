class_name CameraRig
extends Node3D
## Chase camera for the ball. Purely visual: it never affects the ball.
##
## Hierarchy:  CameraRig (position + yaw)  ->  TiltPivot (visual tilt)  ->  Camera3D
## - CameraRig smoothly follows the ball and turns to face its direction of travel.
##   It carries no tilt, so it is the reference the TiltController uses for
##   camera-relative input.
## - TiltPivot rotates the view by (part of) the stage tilt, so the world appears
##   to tilt around the ball while gravity looks "down" on screen.
##
## The player can turn it with look() and recenter() (see CameraLook). It leaves
## the view alone for a while then, and eases back behind a rolling ball.
##
## With focus_on() it faces something big instead, e.g. a boss, from further back.

@export_group("References")
@export var target: RigidBody3D
## Optional. Without it the view does not tilt.
@export var tilt_controller: TiltController

@export_group("Follow")
## Horizontal distance behind the ball.
@export_range(1.0, 30.0, 0.1, "suffix:m") var follow_distance: float = 6.0
## Height above the ball.
@export_range(0.0, 20.0, 0.1, "suffix:m") var follow_height: float = 3.0
## Height above the ball centre the camera aims at.
@export_range(-5.0, 5.0, 0.05, "suffix:m") var look_height: float = 0.5
## How tightly the camera tracks the ball's position. Higher = less lag.
@export_range(0.5, 40.0, 0.1) var position_follow_rate: float = 10.0

@export_group("Yaw")
## How fast the camera swings behind the ball's direction of travel.
@export_range(0.0, 20.0, 0.1) var yaw_follow_rate: float = 2.5
## Below this horizontal speed the camera does not turn at all.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var yaw_min_speed: float = 1.0
## At or above this speed the camera turns at the full yaw_follow_rate.
@export_range(0.1, 50.0, 0.1, "suffix:m/s") var yaw_full_speed: float = 8.0
## Turn-rate multiplier when the ball rolls toward the camera (0 = never swing around).
@export_range(0.0, 1.0, 0.01) var backward_turn_factor: float = 0.25

@export_group("Look Around")
## Turn back behind the ball by itself. Off = only when the player asks for it.
@export var auto_follow: bool = true
## How long the ball has to roll before it touches a view the player chose.
@export_range(0.0, 10.0, 0.1, "suffix:s") var follow_delay: float = 1.5
## How long it takes after that to follow at full strength again.
@export_range(0.0, 10.0, 0.1, "suffix:s") var follow_return_duration: float = 1.5
## How fast recenter() swings behind the ball.
@export_range(1.0, 40.0, 0.5) var recenter_rate: float = 12.0

@export_group("Focus")
## Where it stands and looks while it focuses on something: level, so that there's
## room for it above the ball.
@export_range(1.0, 30.0, 0.1, "suffix:m") var focus_distance: float = 10.0
@export_range(0.0, 20.0, 0.1, "suffix:m") var focus_height: float = 4.6
@export_range(-5.0, 20.0, 0.05, "suffix:m") var focus_look_height: float = 3.7
## The same from high above, for when what matters is on the floor.
@export_range(1.0, 30.0, 0.1, "suffix:m") var high_focus_distance: float = 8.0
@export_range(0.0, 30.0, 0.1, "suffix:m") var high_focus_height: float = 14.0
@export_range(-5.0, 20.0, 0.05, "suffix:m") var high_focus_look_height: float = 1.0
## How fast it turns to face it.
@export_range(0.0, 20.0, 0.1) var focus_yaw_rate: float = 4.0
## To move back, and to come close again.
@export_range(0.01, 5.0, 0.05, "suffix:s") var focus_duration: float = 1.0

@export_group("Visual Tilt")
## Share of the stage tilt shown by the camera (0 = none, 1 = full physical angle).
@export_range(0.0, 1.0, 0.01) var visual_tilt_amount: float = 0.6
## How smoothly the view follows tilt changes. Higher = snappier.
@export_range(0.5, 40.0, 0.1) var tilt_smoothing_rate: float = 12.0

@export_group("Wall Avoidance")
## Pull the camera in front of stage geometry that would hide the ball.
@export var wall_avoidance_enabled: bool = true
## Layers the camera treats as walls (default: layer 2, solid stage).
@export_flags_3d_physics var wall_collision_mask: int = 2
## Bodies in this group never pull the camera in, even on a wall layer
## (e.g. the goal posts, which the camera circles during the goal sequence).
@export var wall_ignore_group: StringName = &"camera_ignore"
## Radius of the probe swept from the ball to the camera. Keep it a little
## larger than the near clipping plane so walls never clip into view.
@export_range(0.05, 2.0, 0.01, "suffix:m") var wall_probe_radius: float = 0.3
## How fast the camera eases back out once the wall is gone. Pulling in is instant.
@export_range(0.1, 40.0, 0.1) var wall_release_rate: float = 4.0

## When true the rig stops moving (it still turns), e.g. to watch the ball float away.
## Cleared by snap_to_target().
var hold_position: bool = false
## The rig doesn't follow the ball further down than this, e.g. to stay above lava
## it sinks into. Cleared by snap_to_target().
var lowest_height: float = -INF

var _yaw: float = 0.0
## Rolling time since the player last turned the camera.
var _time_since_look: float = INF
var _is_recentering: bool = false
## The way the ball rolls, or last rolled.
var _travel_yaw: float = 0.0
var _visual_tilt: Quaternion = Quaternion.IDENTITY
var _focus: Node3D
## 0 = the usual view, 1 = all the way back for the focus.
var _focus_share: float = 0.0
var _is_focus_high: bool = false
## 0 = level with it, 1 = as far up as it should go.
var _high_share: float = 0.0
## How far up that is: 1 = all the way to the view from above.
var _high_amount: float = 1.0
var _is_orbiting: bool = false
var _orbit_yaw_speed: float = 0.0
var _is_scripted: bool = false
## Share of the full follow offset the camera currently uses (1 = no wall).
var _wall_fraction: float = 1.0
var _probe_query: PhysicsShapeQueryParameters3D
var _shake_distance: float = 0.0
var _shake_duration: float = 1.0
var _shake_left: float = 0.0

@onready var _tilt_pivot: Node3D = $TiltPivot
@onready var _camera: Camera3D = $TiltPivot/Camera3D


func _ready() -> void:
	# Moved in _process from the ball's interpolated transform; engine
	# interpolation on top of that would add lag and jitter.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_yaw = global_rotation.y
	snap_to_target()


## Jumps straight to the ideal pose (use after a respawn to avoid a camera whip).
## Pass face_yaw (radians) to also set the heading, e.g. the spawn point's facing.
func snap_to_target(face_yaw: float = NAN) -> void:
	if target == null:
		return
	if not is_nan(face_yaw):
		_yaw = face_yaw
	_travel_yaw = _yaw
	_time_since_look = INF
	_is_recentering = false
	stop_orbit()
	_is_scripted = false
	hold_position = false
	lowest_height = -INF
	_focus_share = 1.0 if is_instance_valid(_focus) else 0.0
	_high_share = 1.0 if is_instance_valid(_focus) and _is_focus_high else 0.0
	global_position = target.get_global_transform_interpolated().origin
	_visual_tilt = _target_visual_tilt()
	_apply_pose(1.0)


## The player turns the view: to the right is positive (radians).
func look(right: float) -> void:
	if _is_scripted or _is_orbiting:
		return
	_yaw = wrapf(_yaw - right, -PI, PI)
	_time_since_look = 0.0
	_is_recentering = false


## Swings behind the ball, whichever way it rolls or last rolled.
func recenter() -> void:
	_is_recentering = not _is_scripted and not _is_orbiting


## Faces this from now on, instead of the way the ball rolls, and steps back to show
## it whole. The player can still turn the view. Null = back to normal.
## `from_above`: looks down steeply, or only `how_far` of the way (0..1).
func focus_on(what: Node3D, from_above: bool = false, how_far: float = 1.0) -> void:
	_focus = what
	_is_focus_high = from_above
	if from_above:
		_high_amount = how_far


## Scripted shot: circle the target at a constant yaw speed (radians/second),
## replacing the automatic yaw until stop_orbit() or snap_to_target().
func start_orbit(yaw_speed: float) -> void:
	_orbit_yaw_speed = yaw_speed
	_is_orbiting = true


func stop_orbit() -> void:
	_is_orbiting = false


## Scripted shot: look at `center` from the given heading (radians), distance and
## height, ignoring the target and walls. Holds until snap_to_target().
func show_scripted_view(center: Vector3, yaw: float, distance: float, height: float) -> void:
	_is_scripted = true
	_yaw = yaw
	_visual_tilt = Quaternion.IDENTITY
	_wall_fraction = 1.0
	global_position = center
	global_basis = Basis(Vector3.UP, _yaw)
	_tilt_pivot.basis = Basis.IDENTITY
	_place_camera(Vector3(0.0, look_height, 0.0), Vector3(0.0, height, distance))


## A blow nearby: shakes the view this far (metres), less and less.
func shake(distance: float, duration: float) -> void:
	_shake_distance = distance
	_shake_duration = maxf(duration, 0.01)
	_shake_left = _shake_duration


func _process(delta: float) -> void:
	_apply_shake(delta)
	if target == null or _is_scripted:
		return
	if not hold_position:
		var ball_position: Vector3 = target.get_global_transform_interpolated().origin
		ball_position.y = maxf(ball_position.y, lowest_height)
		global_position = global_position.lerp(ball_position, _smooth(position_follow_rate, delta))
	if _is_orbiting:
		_yaw = wrapf(_yaw + _orbit_yaw_speed * delta, -PI, PI)
	else:
		_update_yaw(delta)
	_focus_share = move_toward(_focus_share, 1.0 if is_instance_valid(_focus) else 0.0, delta / focus_duration)
	_high_share = move_toward(_high_share, 1.0 if is_instance_valid(_focus) and _is_focus_high else 0.0, delta / focus_duration)
	_visual_tilt = _visual_tilt.slerp(_target_visual_tilt(), _smooth(tilt_smoothing_rate, delta))
	_apply_pose(_smooth(wall_release_rate, delta))


func _apply_shake(delta: float) -> void:
	_shake_left = maxf(_shake_left - delta, 0.0)
	var strength: float = _shake_distance * _shake_left / _shake_duration
	_camera.h_offset = randf_range(-1.0, 1.0) * strength
	_camera.v_offset = randf_range(-1.0, 1.0) * strength


func _update_yaw(delta: float) -> void:
	var flat_velocity := Vector3(target.linear_velocity.x, 0.0, target.linear_velocity.z)
	var speed: float = flat_velocity.length()
	if speed >= yaw_min_speed:
		_travel_yaw = atan2(-flat_velocity.x, -flat_velocity.z)
		_time_since_look += delta
	if is_instance_valid(_focus):
		_face_focus(delta)
		return
	if _is_recentering:
		_yaw = lerp_angle(_yaw, _travel_yaw, _smooth(recenter_rate, delta))
		if absf(angle_difference(_yaw, _travel_yaw)) < 0.01:
			_is_recentering = false
			_time_since_look = INF
		return
	var strength: float = _get_follow_strength()
	if speed < yaw_min_speed or strength <= 0.0:
		return
	var direction: Vector3 = flat_velocity / speed

	var speed_factor: float = clampf(
		(speed - yaw_min_speed) / maxf(yaw_full_speed - yaw_min_speed, 0.001), 0.0, 1.0
	)
	# 1 when rolling away from the camera, backward_turn_factor when rolling toward it.
	var camera_forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var away_factor: float = (camera_forward.dot(direction) + 1.0) * 0.5
	var direction_factor: float = lerpf(backward_turn_factor, 1.0, away_factor)

	var rate: float = yaw_follow_rate * speed_factor * direction_factor * strength
	_yaw = lerp_angle(_yaw, _travel_yaw, _smooth(rate, delta))


func _face_focus(delta: float) -> void:
	if _is_recentering:
		_is_recentering = false
		_time_since_look = INF
	var to: Vector3 = _focus.global_position - global_position
	if Vector2(to.x, to.z).length() > 1.0:
		_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), _smooth(focus_yaw_rate * _get_follow_strength(), delta))


## 0 while the player's own view holds, then up to 1.
func _get_follow_strength() -> float:
	if not auto_follow:
		return 0.0
	if follow_return_duration <= 0.0:
		return 1.0 if _time_since_look >= follow_delay else 0.0
	return smoothstep(0.0, 1.0, (_time_since_look - follow_delay) / follow_return_duration)


## release_weight: how far (0..1) the camera may ease back out toward its full
## distance this frame; 1 jumps straight there.
func _apply_pose(release_weight: float) -> void:
	var yaw_basis := Basis(Vector3.UP, _yaw)
	global_basis = yaw_basis
	# The tilt is defined in world space; express it in the yawed rig's local frame.
	_tilt_pivot.basis = yaw_basis.inverse() * Basis(_visual_tilt) * yaw_basis
	var focused: float = smoothstep(0.0, 1.0, _focus_share)
	var high: float = smoothstep(0.0, 1.0, _high_share) * _high_amount
	var look_offset := Vector3(0.0, look_height, 0.0)
	var full_offset := Vector3(0.0, lerpf(follow_height, lerpf(focus_height, high_focus_height, high), focused),
			lerpf(follow_distance, lerpf(focus_distance, high_focus_distance, high), focused))
	var free_fraction: float = _unblocked_fraction(look_offset, full_offset)
	if free_fraction < _wall_fraction:
		_wall_fraction = free_fraction  # snap in: never show the wall from behind
	else:
		_wall_fraction = lerpf(_wall_fraction, free_fraction, release_weight)
	# The sweep starts at the ball; where it aims is something else.
	var aim := Vector3(0.0, lerpf(look_height, lerpf(focus_look_height, high_focus_look_height, high), focused * _wall_fraction), 0.0)
	_place_camera(aim, look_offset.lerp(full_offset, _wall_fraction))


## Where the camera is right now (global).
func get_view() -> Transform3D:
	return _camera.global_transform


## Scripted shot: put the camera exactly there. Holds until snap_to_target().
func show_scripted_transform(view: Transform3D) -> void:
	_is_scripted = true
	_camera.global_transform = view


## Both in TiltPivot space.
func _place_camera(look_offset: Vector3, camera_offset: Vector3) -> void:
	_camera.position = camera_offset
	_camera.look_at(_tilt_pivot.to_global(look_offset), _tilt_pivot.global_basis.y)


## Sweeps a small sphere from the look point to the ideal camera spot (both in
## TiltPivot space) and returns how much of that path is clear (0..1).
func _unblocked_fraction(from_local: Vector3, to_local: Vector3) -> float:
	if not wall_avoidance_enabled or not is_inside_tree():
		return 1.0
	if _probe_query == null:
		_probe_query = PhysicsShapeQueryParameters3D.new()
		_probe_query.shape = SphereShape3D.new()
	(_probe_query.shape as SphereShape3D).radius = wall_probe_radius
	_probe_query.collision_mask = wall_collision_mask
	_probe_query.exclude = _ignored_bodies()
	var from: Vector3 = _tilt_pivot.to_global(from_local)
	_probe_query.transform = Transform3D(Basis.IDENTITY, from)
	_probe_query.motion = _tilt_pivot.to_global(to_local) - from
	# [safe, unsafe] fractions; [1, 1] when nothing is in the way.
	var result: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(_probe_query)
	return result[0] if result.size() > 0 else 1.0


func _ignored_bodies() -> Array[RID]:
	var rids: Array[RID] = []
	# From above it looks past what it watches, which may lean over the ball.
	if _focus != null and _high_share > 0.5:
		for body: Node in _focus.find_children("*", "CollisionObject3D", true, false):
			rids.append((body as CollisionObject3D).get_rid())
	if wall_ignore_group.is_empty():
		return rids
	for node: Node in get_tree().get_nodes_in_group(wall_ignore_group):
		if node is CollisionObject3D:
			rids.append((node as CollisionObject3D).get_rid())
	return rids


func _target_visual_tilt() -> Quaternion:
	if tilt_controller == null:
		return Quaternion.IDENTITY
	return Quaternion.IDENTITY.slerp(tilt_controller.tilt_basis.get_rotation_quaternion(),
		visual_tilt_amount)


## Frame-rate independent smoothing weight.
func _smooth(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)
