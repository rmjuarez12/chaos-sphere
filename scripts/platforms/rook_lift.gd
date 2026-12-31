@tool
class_name RookLift
extends PlatformMotion
## White rook that takes the ball up a wall: a tower with a flat top, which rises out of
## the floor and sinks back into it, with a pause at both ends. Get on from local +Z at
## the bottom, and off toward -Z at the top. It needs walls on the other two sides.
## Origin: middle of the top, at the bottom of its way.

const WHITE: Material = preload("res://materials/stages/chess_white.tres")
const BRICK: Material = preload("res://materials/stages/chess_white_brick.tres")
const FLOOR: Material = preload("res://materials/stages/chess_floor.tres")

@export_range(2.0, 20.0, 0.1, "suffix:m") var width: float = 4.0:
	set(value):
		width = value
		_rebuild()
## How much higher the top of its way is.
@export_range(0.5, 60.0, 0.1, "suffix:m") var rise: float = 13.0:
	set(value):
		rise = value
		_rebuild()

@export_group("Rhythm")
## Up and down once, with both pauses.
@export_range(1.0, 60.0, 0.1, "suffix:s") var cycle_duration: float = 9.0
@export_range(0.1, 30.0, 0.1, "suffix:s") var pause_duration: float = 2.0

@export_group("Sound")
@export var move_sound: AudioStream = preload("res://assets/audio/rock_sink.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = -8.0

var _generated_nodes: Array[Node] = []
var _player: AudioStreamPlayer3D
var _was_resting: bool = true


func _ready() -> void:
	collision_layer = StagePiece.STAGE_LAYER
	collision_mask = 0
	rest_transform = transform
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	super()
	_player = AudioStreamPlayer3D.new()
	_player.unit_size = 10.0
	_player.volume_db = volume_db
	_player.bus = &"Sounds"
	add_child(_player)


## 0 = at the bottom, 1 = at the top.
func get_height_share() -> float:
	return (position.y - rest_transform.origin.y) / rise


func _physics_process(delta: float) -> void:
	super(delta)
	var is_resting: bool = get_height_share() < 0.001 or get_height_share() > 0.999
	if _was_resting and not is_resting and move_sound != null:
		_player.stream = move_sound
		_player.play()
	_was_resting = is_resting


func _pose_at(time: float) -> Transform3D:
	return rest_transform.translated(Vector3.UP * rise * ping_pong(time, cycle_duration, pause_duration, Easing.SMOOTH, phase_offset))


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for node: Node in _generated_nodes:
		remove_child(node)
		node.queue_free()
	_generated_nodes.clear()
	var depth: float = rise + 3.0
	# One tile as large as the top, so that its picture is in the middle.
	var top := FLOOR.duplicate() as ShaderMaterial
	top.set_shader_parameter(&"tile_size", width)
	_add_box(Vector3(width, 0.8, width), Vector3.DOWN * 0.4, top)
	_add_box(Vector3(width - 0.12, depth, width - 0.12), Vector3.DOWN * (depth * 0.5 + 0.7), BRICK)
	# The battlements, only at the corners: there's room to roll on and off.
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = corner * (width * 0.5 - 0.35)
		_add_box(Vector3(0.6, 1.3, 0.6), Vector3(at.x, 0.6, at.y), WHITE)


func _add_box(size: Vector3, at: Vector3, material: Material) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var look := MeshInstance3D.new()
	look.mesh = mesh
	look.position = at
	look.set_instance_shader_parameter(&"half_size", size * 0.5)
	for node: Node in [collision, look]:
		add_child(node)
		_generated_nodes.append(node)
