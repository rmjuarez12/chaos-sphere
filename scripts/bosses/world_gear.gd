class_name WorldGear
extends Node3D
## Giant cogwheel from the first world that rolls straight across the Warden's hall: a
## strip on the floor shows where, then it drops in over the rail, rolls through and out
## on the other side. Nothing stops it, so it pushes the ball out of its way.

## It hits the ball (hook for damage).
signal struck(ball: Ball)

const RADIUS: float = 2.5
const THICKNESS: float = 1.0
const BRASS: Material = preload("res://materials/stages/clock_brass.tres")
const COPPER: Material = preload("res://materials/stages/clock_copper.tres")
const SHADOW: Material = preload("res://materials/stages/world_shadow.tres")
## How far outside of the hall it comes from, and from how high.
const OUTSIDE: float = 7.0
const DROP: float = 7.0

## Until it's in the middle of its track, where the ball was. The same wherever that is,
## so there's as much time to get out of the way at the rail as in the middle.
@export_range(0.1, 5.0, 0.05, "suffix:s") var arrival_time: float = 1.7
@export_range(1.0, 60.0, 0.5, "suffix:m/s") var roll_speed: float = 15.0
## The ball's middle this close to the middle of its track is hit.
@export_range(0.1, 5.0, 0.05, "suffix:m") var half_width: float = 1.1
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 8.5
@export var land_sound: AudioStream = preload("res://assets/audio/impact_clank.wav")
@export var roll_sound: AudioStream = preload("res://assets/audio/boulder_roll.wav")

var is_rolling: bool = false

## Seen from the hall: the middle of its track, and which way it goes.
var _middle: Vector3
var _way: Vector3
var _half_length: float
## Until it reaches the rail.
var _wait: float
var _time: float = 0.0
var _has_landed: bool = false
var _has_struck: bool = false
var _wheel := MeshInstance3D.new()
var _strip := MeshInstance3D.new()
var _sound := AudioStreamPlayer3D.new()


func _init() -> void:
	_wheel.mesh = GearMesh.create(RADIUS, THICKNESS, 14, 5, BRASS)
	var hub := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = RADIUS * 0.2
	cylinder.bottom_radius = RADIUS * 0.2
	cylinder.height = THICKNESS * 1.5
	cylinder.material = COPPER
	hub.mesh = cylinder
	hub.rotation.x = PI * 0.5
	_wheel.add_child(hub)
	add_child(_wheel)
	var plane := BoxMesh.new()
	plane.material = SHADOW
	_strip.mesh = plane
	_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_strip)
	_sound.bus = &"Sounds"
	_sound.unit_size = 14.0
	_sound.volume_db = -4.0
	_wheel.add_child(_sound)
	hide()


## `middle`, `way`: along the floor of the hall, whose middle is this node's parent's.
## `delay`: it comes this much later.
func roll(middle: Vector3, way: Vector3, hall_radius: float, delay: float = 0.0) -> void:
	_middle = middle
	_way = way.normalized()
	_half_length = sqrt(maxf(hall_radius * hall_radius - middle.length_squared(), 1.0))
	_wait = maxf(arrival_time - _half_length / roll_speed, 0.4) + delay
	_time = 0.0
	_has_landed = false
	_has_struck = false
	is_rolling = true
	# Its axis is local Z.
	basis = Basis(_way, Vector3.UP, _way.cross(Vector3.UP))
	position = _middle
	(_strip.mesh as BoxMesh).size = Vector3(_half_length * 2.0, 0.02, half_width * 2.0)
	_strip.position = Vector3.UP * 0.04
	_strip.show()
	_wheel.hide()
	show()
	reset_physics_interpolation()


func stop() -> void:
	is_rolling = false
	_sound.stop()
	hide()


## How far a place in the hall is from being hit `ahead` seconds from now; INF = no danger
## there anymore.
func get_distance(place: Vector3, ahead: float = 0.0) -> float:
	if not is_rolling:
		return INF
	var at: Vector3 = place - _middle
	if at.dot(_way) < _get_along() + ahead * roll_speed - RADIUS:
		return INF
	return absf(at.dot(basis.z)) - half_width


## `can_hurt`: or else it only pushes the ball.
func advance(delta: float, ball: Ball, can_hit: bool, can_hurt: bool = true) -> void:
	if not is_rolling:
		return
	_time += delta
	var along: float = _get_along()
	var height: float = RADIUS
	var before: float = -_half_length - along
	if before > 0.0:
		height += DROP * (1.0 - pow(1.0 - before / OUTSIDE, 2.0)) if before < OUTSIDE else DROP
	elif not _has_landed:
		_has_landed = true
		_play(land_sound, 0.6)
	elif along > _half_length:
		# Over the rail and down.
		var after: float = along - _half_length
		height += after * 0.8 - after * after * 0.22
	var was_hidden: bool = not _wheel.visible
	_wheel.visible = _time > _wait - 0.45
	_wheel.position = Vector3(along, height, 0.0)
	_wheel.rotation.z = -along / RADIUS
	if was_hidden:
		_wheel.reset_physics_interpolation()
	_strip.visible = along < _half_length
	if _strip.visible:
		# What it has rolled over is safe again.
		var from: float = maxf(along - RADIUS, -_half_length)
		_strip.scale.x = maxf((_half_length - from) / (_half_length * 2.0), 0.001)
		_strip.position.x = (_half_length + from) * 0.5
	if can_hit:
		_push(ball, along, height, can_hurt)
	if along > _half_length + 16.0:
		stop()


## Reaches the rail when the warning is over.
func _get_along() -> float:
	return -_half_length + (_time - _wait) * roll_speed


func _push(ball: Ball, along: float, height: float, can_hurt: bool) -> void:
	var at: Vector3 = transform.affine_inverse() * (get_parent_node_3d().to_local(ball.global_position))
	if absf(at.z) > half_width or Vector2(at.x - along, at.y - height).length() > RADIUS + ball.ball_radius * 0.5:
		return
	var away: Vector3 = global_basis * Vector3(0.35, 0.0, 1.0 if at.z >= 0.0 else -1.0).normalized()
	var missing_speed: float = push_speed * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	if _has_struck:
		return
	# A push without harm counts too: it doesn't hurt later in the same go.
	_has_struck = true
	if not can_hurt:
		return
	ball.take_cut(ball.global_position - away * ball.ball_radius, away, push_speed)
	struck.emit(ball)


func _play(sound: AudioStream, pitch: float) -> void:
	if sound == null:
		return
	_sound.stream = sound
	_sound.pitch_scale = pitch
	_sound.play()
