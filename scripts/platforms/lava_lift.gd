@tool
class_name LavaLift
extends PlatformMotion
## Rock on top of a column of lava that pushes it up and lets it down again, on a
## fixed rhythm: a pause at the bottom, up, a pause at the top, down. The rock is
## safe; the column under it costs HP (Level.fire_damage) and throws the ball away.
## It may stand in lava or come out of a floor. Two of them half a cycle apart
## (phase_offset 0.5) meet where one ends and the next begins, like stairs.
## Origin: middle of the top, at the bottom of its way.

## Emitted every time the column burns the ball (hook for damage or effects).
signal burned(ball: Ball)

## The column is this much narrower than the rock on each side, so waiting right
## next to a lift is safe.
const OVERHANG: float = 0.5
const ROCK_MATERIAL: Material = preload("res://materials/stages/basalt_platform.tres")
const LAVA_MATERIAL: Material = preload("res://materials/stages/lava_column.tres")

@export var size: Vector2 = Vector2(4.0, 4.0):
	set(value):
		size = value
		_queue_rebuild()
## How much higher the top of its way is.
@export_range(0.5, 40.0, 0.1, "suffix:m") var rise: float = 6.0:
	set(value):
		rise = value
		_queue_rebuild()
@export_range(0.2, 3.0, 0.05, "suffix:m") var thickness: float = 0.8:
	set(value):
		thickness = value
		_queue_rebuild()
## How far below the origin the column starts. It stays there and stretches as the
## rock goes up, so put it a little below the surface of the lava (or the floor)
## that it shoots out of.
@export_range(1.0, 60.0, 0.1, "suffix:m") var depth: float = 2.0:
	set(value):
		depth = value
		_queue_rebuild()

@export_group("Rhythm")
## One full trip up and down, including both pauses.
@export_range(0.2, 60.0, 0.1, "suffix:s") var cycle_duration: float = 6.0
@export_range(0.0, 30.0, 0.05, "suffix:s") var pause_duration: float = 1.0

@export_group("Burn")
## Speed the ball leaves the column at (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 5.0
## Minimum time between two burns.
@export_range(0.05, 5.0, 0.05, "suffix:s") var cooldown: float = 0.7

@export_group("Sound")
## As it starts to rise. Swap for any AudioStream, or clear it for none.
@export var rise_sound: AudioStream = preload("res://assets/audio/rock_sink.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var rise_volume_db: float = -12.0

var _cooldown_left: float = 0.0
var _was_low: bool = false
## The column: what's solid, what burns and what you see of it.
var _column_shape: CollisionShape3D
var _heat_shape: CollisionShape3D
var _column_mesh: MeshInstance3D
var _heat: Area3D
var _rebuild_queued: bool = false
var _generated_nodes: Array[Node] = []

@onready var _sound_player: AudioStreamPlayer3D = $RiseSound


func _ready() -> void:
	rest_transform = transform
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())
	if not Engine.is_editor_hint():
		super()


## How far up it is: 0 = at the bottom, 1 = at the top.
func get_height_share() -> float:
	return (position.y - rest_transform.origin.y) / rise


func _physics_process(delta: float) -> void:
	super(delta)
	_stretch_column()
	var is_low: bool = get_height_share() < 0.001
	if _was_low and not is_low and rise_sound != null:
		_sound_player.stream = rise_sound
		_sound_player.volume_db = rise_volume_db
		_sound_player.play()
	_was_low = is_low
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _cooldown_left > 0.0:
		return
	for body: Node3D in _heat.get_overlapping_bodies():
		# A held ball (fallen in, game over) can't be thrown.
		if body is Ball and not (body as Ball).freeze:
			_burn(body as Ball)


func _pose_at(time: float) -> Transform3D:
	var share: float = ping_pong(time, cycle_duration, pause_duration, Easing.SMOOTH, phase_offset)
	return rest_transform.translated(Vector3.UP * rise * share)


## Straight away from the side it touched, keeping its speed in every other direction.
func _burn(ball: Ball) -> void:
	var from_middle: Vector3 = to_local(ball.global_position) / Vector3(size.x, 1.0, size.y)
	var side := Vector3(signf(from_middle.x), 0.0, 0.0)
	if absf(from_middle.z) > absf(from_middle.x) or side.is_zero_approx():
		side = Vector3(0.0, 0.0, 1.0 if from_middle.z >= 0.0 else -1.0)
	var away: Vector3 = (global_basis * side).normalized()
	var missing_speed: float = push_speed * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	_cooldown_left = cooldown
	ball.take_hit()
	burned.emit(ball)


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for node: Node in _generated_nodes:
		remove_child(node)
		node.queue_free()
	_generated_nodes.clear()
	_add_box(Vector3(size.x, thickness, size.y), -thickness * 0.5, ROCK_MATERIAL)
	# The column is solid all the way, so nothing gets under the rock.
	_column_mesh = _add_box(Vector3(size.x - OVERHANG * 2.0, 1.0, size.y - OVERHANG * 2.0), 0.0, LAVA_MATERIAL)
	_column_shape = _generated_nodes[-2] as CollisionShape3D
	_heat = Area3D.new()
	_heat.collision_layer = 0
	_heat.collision_mask = 1  # the ball
	_heat.monitorable = false
	_heat_shape = CollisionShape3D.new()
	_heat_shape.shape = BoxShape3D.new()
	_heat.add_child(_heat_shape)
	_add_generated(_heat)
	_stretch_column()


## From where the lava comes out up to the rock, wherever that is now.
func _stretch_column() -> void:
	var lifted: float = 0.0 if Engine.is_editor_hint() else position.y - rest_transform.origin.y
	var length: float = maxf(depth + lifted - thickness, 0.05)
	var column := Vector3(size.x - OVERHANG * 2.0, length, size.y - OVERHANG * 2.0)
	var middle: float = -thickness - length * 0.5
	(_column_shape.shape as BoxShape3D).size = column
	_column_shape.position.y = middle
	_column_mesh.scale.y = length
	_column_mesh.position.y = middle
	# Not quite up to the rock, so standing on that is safe.
	(_heat_shape.shape as BoxShape3D).size = Vector3(column.x + 0.2, maxf(length - 0.2, 0.05), column.z + 0.2)
	_heat_shape.position.y = middle - 0.1


func _add_box(box: Vector3, height: float, material: Material) -> MeshInstance3D:
	var shape := BoxShape3D.new()
	shape.size = box
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = height
	_add_generated(collision)
	var mesh := BoxMesh.new()
	mesh.size = box
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position.y = height
	if material == ROCK_MATERIAL:
		instance.set_instance_shader_parameter(&"half_size", box * 0.5)
	else:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_generated(instance)
	return instance


func _add_generated(node: Node) -> void:
	add_child(node)
	_generated_nodes.append(node)
