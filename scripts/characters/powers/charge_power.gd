class_name ChargePower
extends CharacterPower
## Launches the ball forward: where the player is tilting, or else where the
## character is facing. Takes away most of the speed it is falling at, and holds
## it up a little for a moment. When the charge is over the ball stops dead.
##
## A wall crash, a hit (bumper, sweeper) or a boost pad ends the charge early and
## decides the speed from there, so the stop never cancels a launch halfway.

@export_group("Charge")
## Least speed it launches at.
@export_range(0.0, 60.0, 0.5, "suffix:m/s") var launch_speed: float = 18.0
## Speed added if the ball already moves that way (when that's faster).
@export_range(0.0, 60.0, 0.5, "suffix:m/s") var extra_speed: float = 6.0
## Share of the falling speed that is left.
@export_range(0.0, 1.0, 0.01) var fall_speed_kept: float = 0.15
## How long the charge lasts, and the share of gravity it holds off in the air.
@export_range(0.0, 3.0, 0.05, "suffix:s") var duration: float = 0.5
@export_range(0.0, 1.0, 0.01) var float_strength: float = 0.7

@export_group("Energy")
## Time until it can be used again, on the ground or not.
@export_range(0.1, 20.0, 0.1, "suffix:s") var recharge_duration: float = 2.5

@export_group("Sound")
@export var charge_sound: AudioStream = preload("res://assets/audio/power_charge.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var charge_volume_db: float = -3.0

var _time_left: float = 0.0

@onready var _particles: GPUParticles3D = $Particles
## Dust kicked up at the launch.
@onready var _puffs: GPUParticles3D = $Puffs
@onready var _sound_player: AudioStreamPlayer = $Sound


func _ready() -> void:
	super()
	ball.crashed.connect(func(_position: Vector3, _normal: Vector3, _strength: float) -> void: _end())
	ball.was_hit.connect(_end)
	ball.boosted.connect(_end)


func can_use() -> bool:
	return super() and energy >= 1.0


func reset() -> void:
	super()
	_end()


func _physics_process(delta: float) -> void:
	energy = minf(energy + delta / recharge_duration, 1.0)
	if not is_active:
		return
	_time_left -= delta
	if not _is_in_play():
		_end()
		return
	if _time_left <= 0.0:
		_end()
		ball.linear_velocity = Vector3.ZERO
		ball.angular_velocity = Vector3.ZERO
		return
	if not ball.is_on_ground() and ball.linear_velocity.y < 0.0:
		ball.apply_central_force(Vector3.UP * ball.gravity_strength * float_strength * ball.mass)


func _use() -> void:
	var direction: Vector3 = _get_direction()
	var velocity: Vector3 = ball.linear_velocity
	var speed: float = maxf(launch_speed, velocity.dot(direction) + extra_speed)
	var vertical: float = velocity.y * fall_speed_kept if velocity.y < 0.0 else velocity.y
	ball.linear_velocity = direction * speed + Vector3.UP * vertical
	# Spin to match, or friction would eat part of the launch.
	ball.angular_velocity = Vector3.UP.cross(direction) * speed / ball.ball_radius
	energy = 0.0
	is_active = true
	_time_left = duration
	if _character != null:
		_character.keep_upright(duration)
	# The speed lines and the dust fly out behind (the emitters' -Z).
	_particles.global_basis = Basis.looking_at(-direction)
	_particles.emitting = true
	_puffs.global_basis = _particles.global_basis
	_puffs.restart()
	if charge_sound != null:
		_sound_player.stream = charge_sound
		_sound_player.volume_db = charge_volume_db
		_sound_player.play()


func _end() -> void:
	is_active = false
	_time_left = 0.0
	_particles.emitting = false


func _get_direction() -> Vector3:
	var flat := Vector3(1.0, 0.0, 1.0)
	var tilt: Vector3 = ball.gravity_direction * flat
	if tilt.length() > 0.05:  # about 3 degrees
		return tilt.normalized()
	if _character != null:
		return _character.get_facing()
	var velocity: Vector3 = ball.linear_velocity * flat
	return velocity.normalized() if velocity.length() > 0.5 else Vector3.FORWARD
