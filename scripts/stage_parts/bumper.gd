@tool
class_name Bumper
extends StagePiece
## Spiked mine that kicks the ball away on contact.
## Origin: centre of the base; place it on top of a floor.
##
## A slightly larger trigger around the post detects the ball every physics
## tick (so a ball resting against it still gets kicked), then the ball's speed
## straight away from the post is raised to at least push_speed. Speed along
## the post is kept, so glancing hits deflect instead of stopping dead.
##
## The ball always hits a plain cylinder of radius x height. The iron ball and
## spikes drawn over it follow that size; surface_material replaces the spikes'.

## Emitted on every kick (hook for sound or effects).
signal bumped(ball: Ball)

## Rings of spikes, from the lowest up: how many, how far out their tips reach
## (times radius) and how high (times height). The low ones may reach further
## without stabbing the ball, because it curves away from the floor there.
const SPIKE_RINGS: Array[Dictionary] = [
	{"count": 8, "reach": 1.45, "height": 0.34},
	{"count": 8, "reach": 1.2, "height": 0.92},
	{"count": 4, "reach": 0.62, "height": 1.22},
	{"count": 1, "reach": 0.0, "height": 1.32},
]

const BASE_MATERIAL: Material = preload("res://materials/hazard_iron.tres")

@export_range(0.1, 10.0, 0.05, "suffix:m") var radius: float = 0.6:
	set(value):
		radius = value
		queue_rebuild()
@export_range(0.1, 10.0, 0.05, "suffix:m") var height: float = 0.8:
	set(value):
		height = value
		queue_rebuild()

@export_group("Kick")
## Speed the ball leaves at, straight away from the post (times Ball.knockback).
@export_range(0.0, 60.0, 0.5, "suffix:m/s") var push_speed: float = 12.0
## Minimum time between two kicks.
@export_range(0.0, 2.0, 0.01, "suffix:s") var cooldown: float = 0.15
## How far out from the post the trigger reaches.
@export_range(0.01, 1.0, 0.01, "suffix:m") var trigger_margin: float = 0.12:
	set(value):
		trigger_margin = value
		queue_rebuild()

@export_group("Feedback")
## Size the spikes briefly jab out to when it kicks (1 = no pulse).
@export_range(1.0, 2.0, 0.01) var pulse_scale: float = 1.25
@export_range(0.0, 1.0, 0.01, "suffix:s") var pulse_duration: float = 0.35
## Sound on a kick. Swap for any AudioStream, or clear it for none.
@export var bump_sound: AudioStream = preload("res://assets/audio/bumper.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var bump_volume_db: float = 0.0
## Random pitch change per kick, so quick bounces don't sound identical.
@export_range(0.0, 0.5, 0.01) var bump_pitch_variation: float = 0.06

var _trigger: Area3D
var _spikes: MeshInstance3D
var _cooldown_left: float = 0.0
var _pulse_tween: Tween

@onready var _sound_player: AudioStreamPlayer3D = $BumpSound


func _ready() -> void:
	super()
	# The kick is the bumper's own reaction; hitting the post is never a wall crash.
	add_to_group(&"crash_ignore")
	set_physics_process(not Engine.is_editor_hint())


func _build() -> void:
	var centre := Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.5, 0.0))
	var post_shape := CylinderShape3D.new()
	post_shape.radius = radius
	post_shape.height = height
	var post_collision := CollisionShape3D.new()
	post_collision.shape = post_shape
	post_collision.transform = centre
	_add_generated(post_collision)
	_build_iron_ball()
	_build_spikes()

	_trigger = Area3D.new()
	_trigger.collision_layer = 0
	_trigger.collision_mask = 1  # the ball
	_trigger.monitorable = false
	var trigger_shape := CylinderShape3D.new()
	trigger_shape.radius = radius + trigger_margin
	trigger_shape.height = height + trigger_margin * 2.0
	var trigger_collision := CollisionShape3D.new()
	trigger_collision.shape = trigger_shape
	trigger_collision.transform = centre
	_trigger.add_child(trigger_collision)
	_add_generated(_trigger)


func _build_iron_ball() -> void:
	var foot_mesh := CylinderMesh.new()
	foot_mesh.top_radius = radius * 0.65
	foot_mesh.bottom_radius = radius * 0.8
	foot_mesh.height = height * 0.14
	foot_mesh.material = BASE_MATERIAL
	var foot := MeshInstance3D.new()
	foot.mesh = foot_mesh
	foot.position.y = foot_mesh.height * 0.5
	_add_generated(foot)

	var ball_mesh := SphereMesh.new()
	ball_mesh.radius = radius * 0.7
	ball_mesh.height = height
	ball_mesh.material = BASE_MATERIAL
	var iron_ball := MeshInstance3D.new()
	iron_ball.mesh = ball_mesh
	iron_ball.position = _middle()
	_add_generated(iron_ball)


## All spikes in one mesh, around the middle of the iron ball so they jab out from it.
func _build_spikes() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring_index: int in SPIKE_RINGS.size():
		var ring: Dictionary = SPIKE_RINGS[ring_index]
		var count: int = ring["count"]
		for i: int in count:
			# Every other ring is turned by half a step, to fill the gaps.
			var turn: float = TAU * (i + 0.5 * (ring_index % 2)) / count
			var tip: Vector3 = Vector3(0.0, height * ring["height"], radius * ring["reach"]).rotated(Vector3.UP, turn)
			_append_spike(surface, tip - _middle())
	_spikes = MeshInstance3D.new()
	_spikes.mesh = surface.commit()
	_spikes.mesh.surface_set_material(0, _material())
	_spikes.position = _middle()
	_add_generated(_spikes)


## Adds a cone that starts inside the iron ball and ends at tip.
func _append_spike(surface: SurfaceTool, tip: Vector3) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius * 0.24
	cone.height = tip.length() - radius * 0.5
	cone.radial_segments = 16
	cone.rings = 1
	cone.cap_bottom = false
	var direction: Vector3 = tip.normalized()
	var upright := Basis(Quaternion(Vector3.UP, direction))
	MeshBuilder.append(surface, cone, Transform3D(upright, tip - direction * cone.height * 0.5))


func _middle() -> Vector3:
	return Vector3(0.0, height * 0.55, 0.0)


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _cooldown_left > 0.0 or _trigger == null:
		return
	for body: Node3D in _trigger.get_overlapping_bodies():
		# A held ball (game over, time over) can't be kicked away.
		if body is Ball and not (body as Ball).freeze:
			_kick(body as Ball)


func _kick(ball: Ball) -> void:
	var up: Vector3 = global_basis.y.normalized()
	var offset: Vector3 = ball.global_position - global_position
	var away: Vector3 = offset - up * offset.dot(up)
	if away.length_squared() < 0.0001:
		away = global_basis.z  # dead centre on top: pick any side
	away = away.normalized()
	var outward_speed: float = ball.linear_velocity.dot(away)
	var kick_speed: float = push_speed * ball.knockback
	if outward_speed >= kick_speed:
		return  # already flying away
	ball.apply_central_impulse(away * (kick_speed - outward_speed) * ball.mass)
	_cooldown_left = cooldown
	_pulse()
	_play_sound()
	ball.take_hit()
	bumped.emit(ball)


func _play_sound() -> void:
	if bump_sound == null:
		return
	_sound_player.stream = bump_sound
	_sound_player.volume_db = bump_volume_db
	_sound_player.pitch_scale = 1.0 + randf_range(-bump_pitch_variation, bump_pitch_variation)
	_sound_player.play()


func _pulse() -> void:
	if _spikes == null or pulse_duration <= 0.0:
		return
	if _pulse_tween != null:
		_pulse_tween.kill()
	_spikes.scale = Vector3.ONE * pulse_scale
	_set_flash(1.0)
	_pulse_tween = create_tween().set_parallel()
	_pulse_tween.tween_property(_spikes, "scale", Vector3.ONE, pulse_duration) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_method(_set_flash, 1.0, 0.0, pulse_duration)


func _set_flash(amount: float) -> void:
	_spikes.set_instance_shader_parameter(&"flash", amount)


func _default_material() -> Material:
	return preload("res://materials/hazard_edge.tres")
