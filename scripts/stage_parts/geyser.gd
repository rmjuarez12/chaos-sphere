@tool
class_name Geyser
extends Area3D
## Hot spring that throws the ball up to a higher floor. It works on a fixed
## rhythm: calm, then a warning with bubbles, then it erupts. A ball on it then,
## or rolling onto it until it's over, flies along local -Z to the same spot every
## time, however it got there. Tilting still steers it, but more gently than usual.
## The floor above has to start far enough away for the ball to get past its
## edge: at least 4 m from here for a rise of 6 m.
## Origin: middle of the spring, on the floor.

## Emitted each time it throws the ball (hook for effects).
signal launched(ball: Ball)
## It erupts (hook for effects).
signal erupted

enum Phase { CALM, WARNING, ERUPTING }

## How fast the water shoots up and falls back.
const GROW_TIME: float = 0.15

@export_range(0.5, 5.0, 0.05, "suffix:m") var radius: float = 1.3:
	set(value):
		radius = value
		_apply_size()

@export_group("Throw")
## How much higher the floor is that the ball should land on.
@export_range(0.5, 25.0, 0.1, "suffix:m") var rise: float = 6.0:
	set(value):
		rise = value
		_apply_size()
## How far ahead the ball lands there, without steering.
@export_range(0.0, 20.0, 0.1, "suffix:m") var carry: float = 6.0
## How far above that floor the arc goes.
@export_range(0.5, 10.0, 0.1, "suffix:m") var clearance: float = 2.0
## How much of the usual steering works until the ball lands. With all of it, a
## player who keeps tilting forward flies right over the floor above.
@export_range(0.0, 1.0, 0.01) var steering: float = 0.35

@export_group("Rhythm")
@export_range(0.0, 20.0, 0.05, "suffix:s") var calm_time: float = 0.9
@export_range(0.0, 5.0, 0.05, "suffix:s") var warning_time: float = 0.7
@export_range(0.1, 20.0, 0.05, "suffix:s") var erupt_time: float = 0.9
## How far into the rhythm it starts, so that neighbours can take turns.
@export_range(0.0, 20.0, 0.05, "suffix:s") var start_time: float = 0.0

@export_group("Sound")
## Starts with the eruption. Swap for any AudioStream, or clear it for none.
@export var erupt_sound: AudioStream = preload("res://assets/audio/geyser.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var erupt_volume_db: float = -14.0

var phase: Phase = Phase.CALM

var _time: float = 0.0
var _has_thrown: bool = false
## The ball while it's in the air, and how long that may take at most.
var _flying_ball: Ball
var _flight_left: float = 0.0
## 0 = calm, 1 = full height.
var _water_size: float = 0.0

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _water: MeshInstance3D = $Water
@onready var _spring: Node3D = $Spring
@onready var _pool: MeshInstance3D = $Spring/Pool
@onready var _bubbles: GPUParticles3D = $Bubbles
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_shape.shape = _shape.shape.duplicate()  # its own size
	_apply_size()
	_time = start_time
	set_physics_process(not Engine.is_editor_hint())
	set_process(not Engine.is_editor_hint())
	if not Engine.is_editor_hint():
		_show_water()


## The velocity that takes a ball from here to where it should land.
func get_launch_velocity(from: Vector3, gravity: float) -> Vector3:
	var up_speed: float = sqrt(2.0 * gravity * (rise + clearance))
	var landing: Vector3 = global_position - global_basis.z.normalized() * carry
	return Vector3.UP * up_speed + (landing - from) * Vector3(1.0, 0.0, 1.0) / _get_air_time(gravity)


func _get_air_time(gravity: float) -> float:
	return sqrt(2.0 * (rise + clearance) / gravity) + sqrt(2.0 * clearance / gravity)


func _physics_process(delta: float) -> void:
	_time = fmod(_time + delta, calm_time + warning_time + erupt_time)
	var now := Phase.CALM
	if _time >= calm_time + warning_time:
		now = Phase.ERUPTING
	elif _time >= calm_time:
		now = Phase.WARNING
	if now != phase:
		_set_phase(now)
	if _flying_ball != null:
		_hold_steering(delta)
	if phase != Phase.ERUPTING or _has_thrown:
		return
	for body: Node3D in get_overlapping_bodies():
		# A held ball (game over, time over) can't be thrown.
		if body is Ball and not (body as Ball).freeze:
			_throw(body as Ball)


func _process(delta: float) -> void:
	_water_size = move_toward(_water_size, 1.0 if phase == Phase.ERUPTING else 0.0, delta / GROW_TIME)
	_show_water()


func _set_phase(to: Phase) -> void:
	phase = to
	_has_thrown = false
	_bubbles.emitting = phase == Phase.WARNING
	if phase == Phase.ERUPTING:
		if erupt_sound != null:
			_sound_player.stream = erupt_sound
			_sound_player.volume_db = erupt_volume_db
			_sound_player.play()
		erupted.emit()


func _throw(ball: Ball) -> void:
	_has_thrown = true
	ball.linear_velocity = get_launch_velocity(ball.global_position, ball.gravity_strength)
	_flying_ball = ball
	_flight_left = _get_air_time(ball.gravity_strength) + 0.2
	ball.boosted.emit()
	launched.emit(ball)


## Takes back part of the sideways pull of the tilt until the ball lands.
func _hold_steering(delta: float) -> void:
	_flight_left -= delta
	var is_rising: bool = _flying_ball.linear_velocity.y > 1.0  # still touching the floor as it leaves
	if _flight_left <= 0.0 or _flying_ball.freeze or (_flying_ball.is_on_ground() and not is_rising):
		_flying_ball = null
		return
	var pull: Vector3 = _flying_ball.gravity_direction * Vector3(1.0, 0.0, 1.0) \
			* _flying_ball.gravity_strength * _flying_ball.air_control
	_flying_ball.apply_central_force(-pull * (1.0 - steering) * _flying_ball.mass)


func _show_water() -> void:
	_water.visible = _water_size > 0.0
	_water.scale = Vector3(radius * 0.8, rise * maxf(_water_size, 0.01), radius * 0.8)
	var warned: float = clampf((_time - calm_time) / maxf(warning_time, 0.01), 0.0, 1.0)
	_pool.set_instance_shader_parameter(&"heat", 1.0 if phase == Phase.ERUPTING else warned)


func _apply_size() -> void:
	if not is_node_ready():
		return
	var shape := _shape.shape as CylinderShape3D
	# The middle of the ball has to be about over it.
	shape.radius = maxf(radius - 0.6, 0.2)
	shape.height = 1.0
	_shape.position = Vector3.UP * 0.5
	_spring.scale = Vector3(radius, 1.0, radius)
	_water.scale = Vector3(radius * 0.8, rise, radius * 0.8)
