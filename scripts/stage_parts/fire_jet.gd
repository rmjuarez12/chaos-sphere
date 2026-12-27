@tool
class_name FireJet
extends Area3D
## A nozzle that spits fire on a fixed rhythm: calm, then a warning in which it
## glows and splutters, then the flame. Touching the flame costs HP
## (Level.fire_damage) and throws the ball out of it, but never along it.
## Origin: the nozzle. The flame shoots along +Y, so turn it to shoot sideways.

## Emitted every time the flame burns the ball (hook for damage or effects).
signal burned(ball: Ball)
## The flame starts (hook for effects).
signal fire_started

enum Phase { CALM, WARNING, BURNING }

## How fast the flame shoots out and dies down.
const GROW_TIME: float = 0.12

@export_range(0.5, 20.0, 0.1, "suffix:m") var length: float = 3.5:
	set(value):
		length = value
		_apply_size()
@export_range(0.1, 5.0, 0.05, "suffix:m") var radius: float = 0.8:
	set(value):
		radius = value
		_apply_size()

@export_group("Rhythm")
## Time between a flame and the next warning.
@export_range(0.0, 20.0, 0.05, "suffix:s") var calm_time: float = 1.8
@export_range(0.0, 5.0, 0.05, "suffix:s") var warning_time: float = 0.8
@export_range(0.1, 20.0, 0.05, "suffix:s") var burn_time: float = 1.2
## How far into the rhythm it starts, so that neighbours can take turns.
@export_range(0.0, 20.0, 0.05, "suffix:s") var start_time: float = 0.0

@export_group("Kick")
## Speed the ball leaves the flame at (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 6.0
## Minimum time between two burns.
@export_range(0.05, 5.0, 0.05, "suffix:s") var cooldown: float = 0.7

@export_group("Sound")
## Starts with the flame. Swap for any AudioStream, or clear it for none.
@export var fire_sound: AudioStream = preload("res://assets/audio/fire_jet.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var fire_volume_db: float = -14.0

var phase: Phase = Phase.CALM

var _time: float = 0.0
var _cooldown_left: float = 0.0
## 0 = out, 1 = full length.
var _flame_size: float = 0.0

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _flame: MeshInstance3D = $Flame
@onready var _nozzle: Node3D = $Nozzle
@onready var _glow: MeshInstance3D = $Nozzle/Glow
@onready var _sparks: GPUParticles3D = $Sparks
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_shape.shape = _shape.shape.duplicate()  # its own size
	_apply_size()
	_time = start_time
	set_physics_process(not Engine.is_editor_hint())
	set_process(not Engine.is_editor_hint())
	if not Engine.is_editor_hint():
		_show_flame()


## Turns it off, or on again from the start of its rhythm. The nozzle stays.
func set_running(on: bool) -> void:
	_time = start_time
	_cooldown_left = 0.0
	_flame_size = 0.0
	_set_phase(Phase.CALM)
	_show_flame()
	set_physics_process(on)
	set_process(on)


## Time until the next flame; 0 while it's burning.
func get_time_to_fire() -> float:
	return 0.0 if phase == Phase.BURNING else calm_time + warning_time - _time


func _physics_process(delta: float) -> void:
	_time = fmod(_time + delta, calm_time + warning_time + burn_time)
	var now := Phase.CALM
	if _time >= calm_time + warning_time:
		now = Phase.BURNING
	elif _time >= calm_time:
		now = Phase.WARNING
	if now != phase:
		_set_phase(now)
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if phase != Phase.BURNING or _cooldown_left > 0.0:
		return
	for body: Node3D in get_overlapping_bodies():
		# A held ball (game over, time over) can't be thrown.
		if body is Ball and not (body as Ball).freeze:
			_burn(body as Ball)


func _process(delta: float) -> void:
	_flame_size = move_toward(_flame_size, 1.0 if phase == Phase.BURNING else 0.0, delta / GROW_TIME)
	_show_flame()


func _set_phase(to: Phase) -> void:
	phase = to
	_sparks.emitting = phase == Phase.WARNING
	if phase == Phase.BURNING:
		if fire_sound != null:
			_sound_player.stream = fire_sound
			_sound_player.volume_db = fire_volume_db
			_sound_player.play()
		fire_started.emit()


## Out of the flame sideways, keeping its speed in every other direction.
func _burn(ball: Ball) -> void:
	var along: Vector3 = global_basis.y.normalized()
	var away: Vector3 = ball.global_position - global_position
	away = (away - along * away.dot(along)) * Vector3(1.0, 0.0, 1.0)
	if away.length_squared() < 0.0001:
		away = -ball.linear_velocity * Vector3(1.0, 0.0, 1.0)  # dead centre: back where it came from
	if away.length_squared() < 0.0001:
		away = global_basis.z
	away = away.normalized()
	var missing_speed: float = push_speed * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	_cooldown_left = cooldown
	ball.take_hit()
	burned.emit(ball)


func _show_flame() -> void:
	_flame.visible = _flame_size > 0.0
	_flame.scale = Vector3(radius, length * maxf(_flame_size, 0.01), radius)
	var warned: float = clampf((_time - calm_time) / maxf(warning_time, 0.01), 0.0, 1.0)
	_glow.set_instance_shader_parameter(&"heat", 1.0 if phase == Phase.BURNING else warned)


func _apply_size() -> void:
	if not is_node_ready():
		return
	var shape := _shape.shape as CylinderShape3D
	shape.radius = radius * 0.85  # a near miss stays a miss
	shape.height = length * 0.95
	_shape.position = Vector3.UP * shape.height * 0.5
	_nozzle.scale = Vector3(radius, 1.0, radius)
	_flame.scale = Vector3(radius, length, radius)
