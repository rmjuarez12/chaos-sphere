class_name ChargePower
extends CharacterPower
## A dash like lightning: the ball shoots forward for an instant, to where the player is
## tilting, or else where the character is facing. Takes away most of the speed it is
## falling at, and holds it up a little. When the dash is over the ball stops dead.
## Nothing that's thrown at the ball can hit it meanwhile (see is_shielded()), and it can
## run right into the Warden's own dash (see WardenSphere).
## Only with full energy, and that takes a while: it has to be saved for the right moment.
##
## A wall crash, a hit (bumper, sweeper) or a boost pad ends the dash early and
## decides the speed from there, so the stop never cancels a launch halfway.

@export_group("Dash")
## Least speed it launches at.
@export_range(0.0, 60.0, 0.5, "suffix:m/s") var launch_speed: float = 32.0
## Speed added if the ball already moves that way (when that's faster).
@export_range(0.0, 60.0, 0.5, "suffix:m/s") var extra_speed: float = 6.0
## Share of the falling speed that is left.
@export_range(0.0, 1.0, 0.01) var fall_speed_kept: float = 0.15
## How long the dash lasts, and the share of gravity it holds off in the air.
@export_range(0.0, 3.0, 0.01, "suffix:s") var duration: float = 0.32
@export_range(0.0, 1.0, 0.01) var float_strength: float = 0.7
## It still can't be hit for this long after that.
@export_range(0.0, 1.0, 0.01, "suffix:s") var shield_linger: float = 0.12

@export_group("Energy")
## Time until it can be used again, on the ground or not.
@export_range(0.1, 20.0, 0.1, "suffix:s") var recharge_duration: float = 4.0

@export_group("Sound")
@export var dash_sound: AudioStream = preload("res://assets/audio/lightning_dash.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var dash_volume_db: float = -3.0

## Where the last dash went.
var way := Vector3.FORWARD

var _time_left: float = 0.0
var _shield_left: float = 0.0

@onready var _particles: GPUParticles3D = $Particles
## Dust kicked up at the launch.
@onready var _puffs: GPUParticles3D = $Puffs
@onready var _trail: LightningTrail = $Trail
@onready var _light: OmniLight3D = $Light
@onready var _sound_player: AudioStreamPlayer = $Sound


func _ready() -> void:
	super()
	ball.crashed.connect(func(_position: Vector3, _normal: Vector3, _strength: float) -> void: _end())
	ball.was_hit.connect(_lose)
	ball.boosted.connect(_end)


func can_use() -> bool:
	return super() and energy >= 1.0


func reset() -> void:
	super()
	_lose()
	_trail.clear()


func is_shielded() -> bool:
	return is_active or _shield_left > 0.0


func shrug_off(place: Vector3) -> void:
	_trail.burst(place, 1.1)


## It has met something as strong as itself at `place`, which decides what becomes of the ball.
func clash(place: Vector3) -> void:
	_lose()
	_trail.burst(place, 6.0)
	_light.light_energy = 12.0


func _process(delta: float) -> void:
	super(delta)
	if is_active:
		_trail.reach(global_position)
	if is_shielded():
		_trail.crackle(global_position)
	_light.light_energy = move_toward(_light.light_energy, 5.0 if is_active else 0.0, 40.0 * delta)
	_light.visible = _light.light_energy > 0.0


func _physics_process(delta: float) -> void:
	energy = minf(energy + delta / recharge_duration, 1.0)
	_shield_left = maxf(_shield_left - delta, 0.0)
	if not is_active:
		return
	_time_left -= delta
	if not _is_in_play():
		_lose()
		return
	if _time_left <= 0.0:
		_end()
		ball.linear_velocity = Vector3.ZERO
		ball.angular_velocity = Vector3.ZERO
		return
	if not ball.is_on_ground() and ball.linear_velocity.y < 0.0:
		ball.apply_central_force(Vector3.UP * ball.gravity_strength * float_strength * ball.mass)


func _use() -> void:
	way = _get_direction()
	var velocity: Vector3 = ball.linear_velocity
	var speed: float = maxf(launch_speed, velocity.dot(way) + extra_speed)
	var vertical: float = velocity.y * fall_speed_kept if velocity.y < 0.0 else velocity.y
	ball.linear_velocity = way * speed + Vector3.UP * vertical
	# Spin to match, or friction would eat part of the launch.
	ball.angular_velocity = Vector3.UP.cross(way) * speed / ball.ball_radius
	energy = 0.0
	is_active = true
	_time_left = duration
	if _character != null:
		_character.keep_upright(duration)
	_trail.start(global_position)
	_trail.burst(global_position, 1.8)
	# The sparks and the dust fly out behind (the emitters' -Z).
	_particles.global_basis = Basis.looking_at(-way)
	_particles.emitting = true
	_puffs.global_basis = _particles.global_basis
	_puffs.restart()
	if dash_sound != null:
		_sound_player.stream = dash_sound
		_sound_player.volume_db = dash_volume_db
		_sound_player.play()


func _end() -> void:
	if is_active:
		_shield_left = shield_linger
	is_active = false
	_time_left = 0.0
	_particles.emitting = false
	_trail.finish()


## Without its shield.
func _lose() -> void:
	_end()
	_shield_left = 0.0


func _get_direction() -> Vector3:
	var flat := Vector3(1.0, 0.0, 1.0)
	var tilt: Vector3 = ball.gravity_direction * flat
	if tilt.length() > 0.05:  # about 3 degrees
		return tilt.normalized()
	if _character != null:
		return _character.get_facing()
	var velocity: Vector3 = ball.linear_velocity * flat
	return velocity.normalized() if velocity.length() > 0.5 else Vector3.FORWARD
