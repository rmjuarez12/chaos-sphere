@tool
class_name CrumblingTile
extends StagePiece
## Floor tile that shakes when the ball touches it, drops away shortly after,
## and grows back a little later. Growing back means a player who has to return
## for a coin, or respawns, always finds a way across.
## Origin: centre of the top surface.

## Emitted when the tile gives way.
signal crumbled

enum State { SOLID, SHAKING, GONE }

@export var size: Vector2 = Vector2(2.5, 2.5):
	set(value):
		size = value
		queue_rebuild()
@export_range(0.1, 5.0, 0.05, "suffix:m") var thickness: float = 0.4:
	set(value):
		thickness = value
		queue_rebuild()

@export_group("Crumbling")
## Time between the first touch and the drop.
@export_range(0.05, 10.0, 0.05, "suffix:s") var crumble_delay: float = 0.7
## Time until it's solid again. It waits longer if the ball is in the way.
@export_range(0.1, 30.0, 0.1, "suffix:s") var return_delay: float = 2.5

@export_group("Feedback")
@export_range(0.0, 0.5, 0.01, "suffix:m") var shake_distance: float = 0.06
## Sound when touched. Swap for any AudioStream, or clear it for none.
@export var crumble_sound: AudioStream = preload("res://assets/audio/tile_crumble.wav")

var state: State = State.SOLID

var _time_left: float = 0.0
var _fall_speed: float = 0.0
var _trigger: Area3D
var _tile_shape: CollisionShape3D
var _tile_mesh: MeshInstance3D

@onready var _sound_player: AudioStreamPlayer3D = $CrumbleSound


func _ready() -> void:
	super()
	set_physics_process(not Engine.is_editor_hint())


func _build() -> void:
	var box := Vector3(size.x, thickness, size.y)
	_add_box(box, Transform3D(Basis.IDENTITY, Vector3.DOWN * thickness * 0.5))
	_tile_shape = _generated_nodes[0] as CollisionShape3D
	_tile_mesh = _generated_nodes[1] as MeshInstance3D
	# Moved by this script; physics interpolation would only smear the shaking.
	_tile_mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Reaches from inside the tile to just above it, so it feels the ball resting
	# on top and also notices one that would be trapped when the tile returns.
	_trigger = Area3D.new()
	_trigger.collision_layer = 0
	_trigger.collision_mask = 1  # the ball
	_trigger.monitorable = false
	var trigger_shape := BoxShape3D.new()
	trigger_shape.size = box + Vector3.UP * 0.1
	var trigger_collision := CollisionShape3D.new()
	trigger_collision.shape = trigger_shape
	trigger_collision.position = Vector3.DOWN * (thickness * 0.5 - 0.05)
	_trigger.add_child(trigger_collision)
	_add_generated(_trigger)


func _physics_process(delta: float) -> void:
	_time_left -= delta
	match state:
		State.SOLID:
			if _is_touched():
				state = State.SHAKING
				_time_left = crumble_delay
				if crumble_sound != null:
					_sound_player.stream = crumble_sound
					_sound_player.play()
		State.SHAKING:
			var offset := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * shake_distance
			_tile_mesh.position = _rest_position() + offset
			if _time_left <= 0.0:
				_give_way()
		State.GONE:
			_fall_speed += 24.0 * delta
			_tile_mesh.position.y -= _fall_speed * delta
			_tile_mesh.visible = _tile_mesh.position.y > -12.0
			if _time_left <= 0.0 and not _is_touched():
				_return()


func _give_way() -> void:
	state = State.GONE
	_time_left = return_delay
	_fall_speed = 0.0
	_tile_shape.disabled = true
	crumbled.emit()


func _return() -> void:
	state = State.SOLID
	_tile_shape.disabled = false
	_tile_mesh.position = _rest_position()
	_tile_mesh.show()
	_tile_mesh.scale = Vector3.ONE * 0.2
	create_tween().tween_property(_tile_mesh, "scale", Vector3.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _rest_position() -> Vector3:
	return Vector3.DOWN * thickness * 0.5


func _is_touched() -> bool:
	return _trigger.has_overlapping_bodies()


func _default_material() -> Material:
	return preload("res://materials/cracked_stone.tres")
