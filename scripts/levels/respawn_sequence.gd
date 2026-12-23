class_name RespawnSequence
extends Node
## Short transition after losing the ball: the camera glides from wherever it
## is back to the respawn point, then the ball drops in from above.
## Call `await play(...)`; controls and clock are up to the level.

@export_group("Camera")
## Glide time when the respawn point is close by.
@export_range(0.05, 5.0, 0.05, "suffix:s") var glide_duration: float = 0.45
## Glide time from far_distance or farther.
@export_range(0.05, 5.0, 0.05, "suffix:s") var far_glide_duration: float = 0.7
@export_range(1.0, 500.0, 1.0, "suffix:m") var far_distance: float = 120.0

@export_group("Ball Drop")
## How far above the respawn point the ball starts (out of view at 6 m or more).
@export_range(0.0, 30.0, 0.1, "suffix:m") var drop_height: float = 6.5
## Downward speed it starts with, to keep the drop short.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var drop_speed: float = 8.0
## Longest wait for the landing.
@export_range(0.1, 5.0, 0.05, "suffix:s") var landing_timeout: float = 1.0

var is_playing: bool = false


## Ends as the ball touches down, with the camera in its normal place behind it.
func play(ball: Ball, camera_rig: CameraRig, respawn_at: Transform3D) -> void:
	is_playing = true
	var yaw: float = respawn_at.basis.get_euler().y
	var from: Transform3D = camera_rig.get_view()
	camera_rig.show_scripted_transform(from)
	ball.visible = false

	# Put the ball in place first: it's what the camera's normal view is based on.
	ball.reset_to(respawn_at)
	await ball.teleported
	ball.hold_still()
	camera_rig.snap_to_target(yaw)
	var to: Transform3D = camera_rig.get_view()
	camera_rig.show_scripted_transform(from)

	# 1. The camera returns.
	var distance: float = from.origin.distance_to(to.origin)
	var duration: float = lerpf(glide_duration, far_glide_duration, clampf(distance / far_distance, 0.0, 1.0))
	var tween: Tween = create_tween()
	tween.tween_method(func(progress: float) -> void:
		camera_rig.show_scripted_transform(_view_between(from, to, progress)), 0.0, 1.0, duration)
	await tween.finished

	# 2. The ball drops in.
	ball.reset_to(respawn_at.translated(Vector3.UP * drop_height))
	await ball.teleported
	ball.linear_velocity = Vector3.DOWN * drop_speed
	ball.visible = true
	var time_left: float = landing_timeout
	while time_left > 0.0:
		await get_tree().physics_frame
		time_left -= get_physics_process_delta_time()
		if ball.is_on_ground():
			break
	camera_rig.snap_to_target(yaw)
	is_playing = false


## Climbs early: after a fall the camera is below the stage, and this way the
## stage comes back into view soon, and it rises beside it more than through it.
func _view_between(from: Transform3D, to: Transform3D, progress: float) -> Transform3D:
	var eased: float = smoothstep(0.0, 1.0, progress)
	var climb: float = 1.0 - (1.0 - progress) ** 3.0
	var origin: Vector3 = from.origin.lerp(to.origin, eased)
	origin.y = lerpf(from.origin.y, to.origin.y, climb)
	return Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), eased)), origin)
