class_name StartSequence
extends Node
## Scripted opening shot of a stage: with the ball hidden, the camera circles
## the spawn point from far away while closing in, then the ball drops in from
## above. Call prepare() as soon as the stage is loaded (so the first frame is
## already the far view), then `await play(...)`.
## Accept (Enter, Space, gamepad A) skips it.

## The camera shot or the drop ended, by itself or by skipping.
signal _step_ended

@export_group("Camera")
## How long the camera takes to circle in.
@export_range(0.1, 10.0, 0.05, "suffix:s") var circle_duration: float = 2.4
## Angle it travels around the spawn point; it always ends behind the ball.
@export_range(-1080.0, 1080.0, 5.0, "suffix:°") var circle_degrees: float = 360.0
## Horizontal distance it starts from.
@export_range(1.0, 200.0, 0.5, "suffix:m") var start_distance: float = 32.0
## Height above the spawn point it starts from.
@export_range(0.0, 100.0, 0.5, "suffix:m") var start_height: float = 18.0

@export_group("Ball Drop")
## How far above the spawn point the ball drops from (out of view at 6 m or more).
@export_range(0.0, 30.0, 0.1, "suffix:m") var drop_height: float = 7.0
## Longest wait for the ball to come to rest after the drop starts.
@export_range(0.1, 5.0, 0.05, "suffix:s") var settle_timeout: float = 1.4

var is_playing: bool = false

var _is_skipped: bool = false
var _tween: Tween
var _camera_rig: CameraRig
var _spawn: Transform3D


## Hides the ball and shows the far end of the shot.
func prepare(ball: Ball, camera_rig: CameraRig, spawn: Transform3D) -> void:
	_camera_rig = camera_rig
	_spawn = spawn
	ball.visible = false
	_show_camera(0.0)


## The ball must already wait at the spawn point. Ends with it at rest there
## and the camera behind it, ready to play.
func play(ball: Ball, camera_rig: CameraRig, spawn: Transform3D) -> void:
	is_playing = true
	_is_skipped = false
	prepare(ball, camera_rig, spawn)
	ball.hold_still()

	# 1. Circle in on the empty spawn point.
	_tween = create_tween()
	_tween.tween_method(_show_camera, 0.0, 1.0, circle_duration)
	_tween.finished.connect(_step_ended.emit)
	await _step_ended
	_show_camera(1.0)

	# 2. The ball drops into view and lands, with its usual impact effects.
	if not _is_skipped:
		ball.reset_to(spawn.translated(Vector3.UP * drop_height))
		await ball.teleported
	ball.visible = true
	if not _is_skipped:
		await _wait_for_landing(ball)
	if _is_skipped:
		ball.reset_to(spawn)
		await ball.teleported
	if camera_rig != null:
		camera_rig.snap_to_target(spawn.basis.get_euler().y)
	is_playing = false


func skip() -> void:
	if not is_playing or _is_skipped:
		return
	_is_skipped = true
	if _tween != null:
		_tween.kill()
	_step_ended.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_playing and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		skip()


func _wait_for_landing(ball: Ball) -> void:
	var time_left: float = settle_timeout
	while time_left > 0.0 and not _is_skipped:
		await get_tree().physics_frame
		time_left -= get_physics_process_delta_time()
		if ball.is_on_ground() and ball.linear_velocity.length() < 0.5:
			return


## Camera pose at `progress` (0 = far away .. 1 = the normal view behind the ball).
func _show_camera(progress: float) -> void:
	if _camera_rig == null:
		return
	# The turn starts at full speed and slows into place; the approach also
	# starts gently, so the first moment still shows the stage from afar.
	var turn: float = sin(progress * PI * 0.5)
	var approach: float = smoothstep(0.0, 1.0, progress)
	_camera_rig.show_scripted_view(_spawn.origin,
		_spawn.basis.get_euler().y - deg_to_rad(circle_degrees) * (1.0 - turn),
		lerpf(start_distance, _camera_rig.follow_distance, approach),
		lerpf(start_height, _camera_rig.follow_height, approach))
