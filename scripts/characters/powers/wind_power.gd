class_name WindPower
extends CharacterPower
## A wind that carries the ball upward while the button is held. It is a steady
## push and not a jump: it adds to the speed the ball already has, so a fast
## fall is first slowed down and only then turned into rising.
##
## In the air it can be used again and again while there is energy left. Touching
## the ground ends that: from then on it takes a full charge to use it again, and
## that only starts after a while, so a little wind can't be used over and over.

@export_group("Wind")
## Upward push. Has to beat Ball.gravity_strength (24) to lift the ball.
@export_range(0.0, 200.0, 0.5, "suffix:m/s²") var lift: float = 40.0
## The push fades out toward this rising speed.
@export_range(0.0, 40.0, 0.1, "suffix:m/s") var max_rise_speed: float = 5.5
## The fade starts this much below max_rise_speed.
@export_range(0.1, 20.0, 0.1, "suffix:m/s") var fade_range: float = 2.0

@export_group("Energy")
## How long a full charge lasts.
@export_range(0.1, 10.0, 0.05, "suffix:s") var duration: float = 1.0
## Time on the ground after using it before it starts to fill up.
@export_range(0.0, 20.0, 0.1, "suffix:s") var refill_delay: float = 2.0
## Then the time on the ground to fill up from empty. It doesn't refill in the air.
@export_range(0.1, 20.0, 0.1, "suffix:s") var refill_duration: float = 1.5
## Touching the ground ends the wind only after this long in the air, so a bump
## while taking off doesn't cut it short.
@export_range(0.0, 1.0, 0.01, "suffix:s") var takeoff_time: float = 0.15

@export_group("Look")
## How long the gusts around the ball take to appear and to go away.
@export_range(0.0, 1.0, 0.01, "suffix:s") var swirl_fade: float = 0.15

@export_group("Sound")
## Always plays to its end; using the wind again plays it again on top.
@export var wind_sound: AudioStream = preload("res://assets/audio/power_wind.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var wind_volume_db: float = -6.0

var _swirl_strength: float = 0.0
## Landed without a full charge: no wind until it is full.
var _is_recharging: bool = false
var _air_time: float = 0.0
## On the ground since it was last used.
var _rest_time: float = 0.0

@onready var _particles: GPUParticles3D = $Particles
@onready var _puffs: GPUParticles3D = $Puffs
## Gusts drawn around the ball.
@onready var _swirl: MeshInstance3D = $Swirl
@onready var _sound_player: AudioStreamPlayer = $Sound


func can_use() -> bool:
	return super() and energy > 0.0 and not _is_recharging


func reset() -> void:
	_stop()
	_is_recharging = false
	_air_time = 0.0
	super()


func _process(delta: float) -> void:
	super(delta)
	_swirl_strength = move_toward(_swirl_strength, float(is_active), delta / maxf(swirl_fade, 0.001))
	_swirl.visible = _swirl_strength > 0.0
	# Front and back are two passes of the same drawing.
	var front: ShaderMaterial = _swirl.mesh.surface_get_material(0)
	for side: ShaderMaterial in [front, front.next_pass]:
		side.set_shader_parameter(&"strength", _swirl_strength)


func _physics_process(delta: float) -> void:
	var on_ground: bool = ball.is_on_ground()
	var has_landed: bool = on_ground and _air_time > takeoff_time
	_air_time = 0.0 if on_ground else _air_time + delta
	if is_active and has_landed:
		_stop()
	if not is_active:
		if on_ground:
			_rest_time += delta
			if _rest_time >= refill_delay:
				energy = minf(energy + delta / refill_duration, 1.0)
			_is_recharging = energy < 1.0
		return
	_rest_time = 0.0
	energy = maxf(energy - delta / duration, 0.0)
	if energy <= 0.0 or not Input.is_action_pressed(ACTION) or not _is_in_play():
		_stop()
		return
	var strength: float = clampf((max_rise_speed - ball.linear_velocity.y) / fade_range, 0.0, 1.0)
	ball.apply_central_force(Vector3.UP * lift * strength * ball.mass)
	if _character != null:
		_character.keep_upright(0.1)


func _use() -> void:
	is_active = true
	_particles.emitting = true
	_puffs.emitting = true
	if wind_sound != null:
		_sound_player.stream = wind_sound
		_sound_player.volume_db = wind_volume_db
		_sound_player.play()


func _stop() -> void:
	if not is_active:
		return
	is_active = false
	_particles.emitting = false
	_puffs.emitting = false
