class_name RollSound
extends AudioStreamPlayer
## The sound of the ball rolling: one short sound played over and over, like
## footsteps, faster the faster the ball rolls. Silent in the air, at rest and
## while the ball is held (goal, game over).

## Emitted with every step.
signal stepped

@export_group("References")
@export var ball: Ball

@export_group("Steps")
## Played once per step. Swap for any short AudioStream, or clear it for none.
@export var step_sound: AudioStream = preload("res://assets/audio/ball_step.wav")
## Slower rolling than this is silent.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var min_speed: float = 0.7
## Rolling speed from which the steps don't get any faster.
@export_range(1.0, 60.0, 0.5, "suffix:m/s") var full_speed: float = 24.0
## Steps per second at min_speed and at full_speed.
@export_range(0.1, 30.0, 0.1) var slow_rate: float = 1.8
@export_range(0.1, 30.0, 0.1) var fast_rate: float = 11.0

@export_group("Sound")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var slow_volume_db: float = -14.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var fast_volume_db: float = -7.0
## Pitch at full_speed (1 = the same as when slow).
@export_range(0.5, 2.0, 0.01) var fast_pitch: float = 1.2
## Random pitch change per step, so they don't sound identical.
@export_range(0.0, 0.5, 0.01) var pitch_variation: float = 0.05

## How far along the next step is; it sounds at 1.
var _progress: float = 1.0


func _physics_process(delta: float) -> void:
	if ball.freeze:
		_progress = 1.0
		return
	if not ball.is_on_ground():
		return
	var speed: float = get_roll_speed()
	if speed < min_speed:
		_progress = 1.0  # setting off again starts with a step
		return
	var weight: float = clampf(inverse_lerp(min_speed, full_speed, speed), 0.0, 1.0)
	_progress += lerpf(slow_rate, fast_rate, weight) * delta
	if _progress >= 1.0:
		_progress = fmod(_progress, 1.0)
		_step(weight)


## Speed the ball rolls over the surface at. From its spin, so standing on a
## moving platform is silent.
func get_roll_speed() -> float:
	return Vector2(ball.angular_velocity.x, ball.angular_velocity.z).length() * ball.ball_radius


func _step(weight: float) -> void:
	stepped.emit()
	if step_sound == null:
		return
	stream = step_sound
	volume_db = lerpf(slow_volume_db, fast_volume_db, weight)
	pitch_scale = lerpf(1.0, fast_pitch, weight) * (1.0 + randf_range(-pitch_variation, pitch_variation))
	play()
