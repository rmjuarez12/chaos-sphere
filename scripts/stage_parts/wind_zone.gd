@tool
class_name WindZone
extends Area3D
## Wind that pushes the ball, in a box. Either in gusts, on a fixed rhythm: calm,
## then a warning with light snow and the sound of the wind picking up, then the
## gust. Or all the time (calm_time 0), like an updraft that lifts the ball to a
## higher floor.
## Like bumpers, it throws light characters further than heavy ones.
## Origin: middle of the bottom of the box.

## A gust starts blowing (hook for effects).
signal gust_started

enum Phase { CALM, WARNING, BLOWING }

@export var size: Vector3 = Vector3(5.0, 4.0, 5.0):
	set(value):
		size = value
		_apply_look()
## Which way it blows: a local axis, or anything in between.
@export var direction: Vector3 = Vector3.FORWARD:
	set(value):
		direction = value
		_apply_look()

@export_group("Wind")
## An updraft has to beat Ball.gravity_strength (24).
@export_range(0.0, 200.0, 0.5, "suffix:m/s²") var push: float = 7.0
## The push fades out toward this speed along the wind.
@export_range(0.1, 40.0, 0.1, "suffix:m/s") var max_speed: float = 12.0
## The fade starts this much below max_speed.
@export_range(0.1, 20.0, 0.1, "suffix:m/s") var fade_range: float = 3.0

@export_group("Rhythm")
## Time between a gust and the next warning. 0 = blows all the time.
@export_range(0.0, 20.0, 0.05, "suffix:s") var calm_time: float = 1.6
@export_range(0.0, 5.0, 0.05, "suffix:s") var warning_time: float = 0.8
@export_range(0.1, 20.0, 0.05, "suffix:s") var blow_time: float = 1.2
## How far into the rhythm it starts, so that neighbours can take turns.
@export_range(0.0, 20.0, 0.05, "suffix:s") var start_time: float = 0.0

@export_group("Look")
## A hole in the wall that a gust comes out of.
@export var show_vent: bool = true:
	set(value):
		show_vent = value
		_apply_look()

@export_group("Sound")
## Gusts play it from the warning on; a steady wind plays it all the time, so
## it should loop. Empty = none.
@export var wind_sound: AudioStream

var phase: Phase = Phase.CALM

var _time: float = 0.0

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _streaks: GPUParticles3D = $Streaks
@onready var _flakes: GPUParticles3D = $Flakes
@onready var _vent: Node3D = get_node_or_null(^"Vent")
## Rise through an updraft, one after the other.
@onready var _rings: GPUParticles3D = get_node_or_null(^"Rings")
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	# Own copies, so resizing one never changes another.
	_shape.shape = _shape.shape.duplicate()
	_streaks.process_material = _streaks.process_material.duplicate()
	_flakes.process_material = _flakes.process_material.duplicate()
	if _rings != null:
		_rings.draw_pass_1 = _rings.draw_pass_1.duplicate()
	_apply_look()
	_time = start_time
	set_physics_process(not Engine.is_editor_hint())
	if is_steady():
		_set_phase(Phase.BLOWING)


func is_steady() -> bool:
	return calm_time <= 0.0


## Time until the next gust starts; 0 while it's blowing.
func get_time_to_gust() -> float:
	if phase == Phase.BLOWING:
		return 0.0
	return calm_time + warning_time - _time


## Direction of the wind in the world.
func get_wind_direction() -> Vector3:
	return (global_basis * direction).normalized()


func _physics_process(delta: float) -> void:
	if not is_steady():
		_time = fmod(_time + delta, calm_time + warning_time + blow_time)
		var now := Phase.CALM
		if _time >= calm_time + warning_time:
			now = Phase.BLOWING
		elif _time >= calm_time:
			now = Phase.WARNING
		if now != phase:
			_set_phase(now)
	if phase != Phase.BLOWING:
		return
	var toward: Vector3 = get_wind_direction()
	for body: Node3D in get_overlapping_bodies():
		if body is Ball:
			var ball := body as Ball
			var share: float = clampf((max_speed - ball.linear_velocity.dot(toward)) / fade_range, 0.0, 1.0)
			ball.apply_central_force(toward * push * ball.knockback * share * ball.mass)


func _set_phase(to: Phase) -> void:
	phase = to
	_flakes.emitting = phase != Phase.CALM
	_streaks.emitting = phase == Phase.BLOWING
	if wind_sound != null and (phase == Phase.WARNING or is_steady()):
		_sound_player.stream = wind_sound
		_sound_player.play()
	if phase == Phase.BLOWING:
		gust_started.emit()


func _apply_look() -> void:
	if not is_node_ready() or direction.is_zero_approx():
		return
	(_shape.shape as BoxShape3D).size = size
	_shape.position = Vector3.UP * size.y * 0.5
	var toward: Vector3 = direction.normalized()
	var way: float = toward.abs().dot(size)
	# They start in the first part of the box and fly to its end.
	var start_share: float = 0.35
	var start: Vector3 = Vector3.UP * size.y * 0.5 - toward * way * (1.0 - start_share) * 0.5
	var extents: Vector3 = (size - toward.abs() * way * (1.0 - start_share)) * 0.5 * 0.95
	for particles: GPUParticles3D in [_streaks, _flakes]:
		var process := particles.process_material as ParticleProcessMaterial
		process.direction = toward
		process.emission_shape_offset = start
		process.emission_box_extents = extents
		particles.lifetime = way * (1.0 - start_share * 0.5) / process.initial_velocity_max
		particles.visibility_aabb = AABB(Vector3(-size.x * 0.5, 0.0, -size.z * 0.5), size).grow(1.0)
	if _vent != null:
		_vent.visible = show_vent
		_vent.position = Vector3.UP * minf(size.y * 0.5, 1.5) - toward * way * 0.5
		_vent.basis = Basis.looking_at(toward) if absf(toward.y) < 0.9 else Basis.IDENTITY
	if _rings != null:
		var ring := _rings.draw_pass_1 as TorusMesh
		ring.outer_radius = minf(size.x, size.z) * 0.5
		ring.inner_radius = ring.outer_radius - 0.12
		_rings.lifetime = size.y / (_rings.process_material as ParticleProcessMaterial).initial_velocity_max
		_rings.visibility_aabb = AABB(Vector3(-size.x * 0.5, 0.0, -size.z * 0.5), size).grow(1.0)
