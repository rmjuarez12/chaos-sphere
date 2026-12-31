class_name GoalSequence
extends Node
## Scripted goal celebration: the ball stops dead, the camera circles it,
## then the ball floats up out of view. Call `await play(...)`; the level
## decides what happens afterwards (next level, restart, ...).

@export_group("Camera Orbit")
## How long the camera circles the ball.
@export_range(0.1, 10.0, 0.05, "suffix:s") var orbit_duration: float = 2.4
## Total angle the camera travels around the ball.
@export_range(0.0, 1080.0, 5.0, "suffix:°") var orbit_degrees: float = 360.0

@export_group("Ball Float")
## How long the ball takes to float up.
@export_range(0.1, 10.0, 0.05, "suffix:s") var float_duration: float = 1.2
## How high the ball floats.
@export_range(0.0, 50.0, 0.1, "suffix:m") var float_height: float = 6.0

var is_playing: bool = false


func get_total_duration() -> float:
	return orbit_duration + float_duration


func play(ball: Ball, camera_rig: CameraRig, tilt_controller: TiltController) -> void:
	is_playing = true
	tilt_controller.input_enabled = false
	tilt_controller.reset_tilt()
	ball.hold_still()

	# 1. Camera circles the ball.
	if camera_rig != null:
		camera_rig.start_orbit(deg_to_rad(orbit_degrees) / orbit_duration)
	await get_tree().create_timer(orbit_duration, false, true).timeout

	if camera_rig != null:
		camera_rig.stop_orbit()
	await _leave(ball, camera_rig)
	# Input stays disabled; the level re-enables it when the ball respawns.
	is_playing = false


## 2. Camera holds still while the ball floats up and away. Override: another way to go.
func _leave(ball: Ball, camera_rig: CameraRig) -> void:
	if camera_rig != null:
		camera_rig.hold_position = true
	var float_tween: Tween = create_tween()
	float_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	float_tween.tween_property(ball, "global_position",
		ball.global_position + Vector3.UP * float_height, float_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await float_tween.finished
