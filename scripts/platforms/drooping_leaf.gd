@tool
class_name DroopingLeaf
extends AnimatableBody3D
## Giant leaf that grows out of a tree. It holds the ball next to the trunk, but
## closer to the tip it goes down, faster and faster, so whoever stays there
## slides off. It springs back up once the ball has left or is near the trunk.
## Meant to be crossed from side to side, along local X.
## Origin: where it grows out of the trunk, middle of the top. It runs toward -Z.

## Emitted each time the ball gets on (hook for effects).
signal boarded

const THICKNESS: float = 0.24
## Points along each side.
const SIDE_POINTS: int = 10
## With less strain than this it still springs back.
const HOLDS: float = 0.1

@export_range(1.0, 30.0, 0.1, "suffix:m") var length: float = 8.0:
	set(value):
		length = value
		_queue_rebuild()
@export_range(1.0, 30.0, 0.1, "suffix:m") var width: float = 5.7:
	set(value):
		width = value
		_queue_rebuild()
## Width where it leaves the trunk.
@export_range(0.2, 30.0, 0.1, "suffix:m") var base_width: float = 3.8:
	set(value):
		base_width = value
		_queue_rebuild()
## Where it's widest, as a share of its length.
@export_range(0.1, 0.9, 0.01) var widest: float = 0.45:
	set(value):
		widest = value
		_queue_rebuild()

@export_group("Drooping")
## How far it points up without the ball.
@export_range(-10.0, 20.0, 0.5, "suffix:°") var rest_degrees: float = 1.0
## How far down it points once it has given way.
@export_range(0.0, 60.0, 0.5, "suffix:°") var max_droop_degrees: float = 36.0
## Up to this share of its length from the trunk it holds. From there on it goes
## down, and from the second one on at full speed.
@export var droop_range := Vector2(0.5, 0.9)
@export_range(1.0, 180.0, 1.0, "suffix:°/s") var droop_speed: float = 40.0
@export_range(1.0, 180.0, 1.0, "suffix:°/s") var return_speed: float = 60.0

@export_group("Look")
@export var leaf_material: Material = preload("res://materials/stages/jungle_leaf.tres")

@export_group("Sound")
## As the ball gets on. Swap for any AudioStream, or clear it for none.
@export var droop_sound: AudioStream = preload("res://assets/audio/leaf_droop.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var droop_volume_db: float = -14.0

## How far down it points now, in degrees.
var droop: float = 0.0

var _rest_transform: Transform3D
var _is_ridden: bool = false
var _rebuild_queued: bool = false
var _generated_nodes: Array[Node] = []
var _trigger: Area3D

@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _init() -> void:
	collision_layer = StagePiece.STAGE_LAYER
	collision_mask = 0
	sync_to_physics = false


func _ready() -> void:
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	_rest_transform = transform
	droop = -rest_degrees
	transform = _pose()
	sync_to_physics = true


func _physics_process(delta: float) -> void:
	var ball: Ball = null
	for body: Node3D in _trigger.get_overlapping_bodies():
		if body is Ball:
			ball = body
	if ball != null and not _is_ridden:
		_play_sound()
		boarded.emit()
	_is_ridden = ball != null
	var strain: float = 0.0
	if ball != null:
		strain = smoothstep(droop_range.x, droop_range.y, -to_local(ball.global_position).z / length)
	var wanted: float = max_droop_degrees if strain > HOLDS else -rest_degrees
	# Slows down as it gets there, like something springy.
	var speed: float = droop_speed * strain if strain > HOLDS else return_speed
	droop = move_toward(droop, wanted, minf(speed, absf(wanted - droop) * 6.0 + 1.0) * delta)
	transform = _pose()


func _pose() -> Transform3D:
	return _rest_transform * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(droop)), Vector3.ZERO)


func _play_sound() -> void:
	if droop_sound == null:
		return
	_sound_player.stream = droop_sound
	_sound_player.volume_db = droop_volume_db
	_sound_player.play()


func _queue_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for node: Node in _generated_nodes:
		remove_child(node)
		node.queue_free()
	_generated_nodes.clear()

	# The mesh and the solid shape share these corners, so what you see holds.
	var top: PackedVector3Array = _outline(1.0, 0.0)
	var bottom: PackedVector3Array = _outline(0.94, -THICKNESS)
	_add_collision(self, top + bottom)
	var leaf := MeshInstance3D.new()
	leaf.mesh = _create_mesh(top, bottom)
	leaf.set_instance_shader_parameter(&"leaf_size", Vector2(width, length))
	_add_generated(leaf)

	# Just above the top, so it feels the ball resting there.
	_trigger = Area3D.new()
	_trigger.collision_layer = 0
	_trigger.collision_mask = 1  # the ball
	_trigger.monitorable = false
	_add_collision(_trigger, top + _outline(1.0, 0.3))
	_add_generated(_trigger)


## Around the leaf, clockwise seen from above, starting at the trunk on the left.
func _outline(size: float, up: float) -> PackedVector3Array:
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i: int in SIDE_POINTS + 1:
		var along: float = float(i) / SIDE_POINTS
		var half: float
		if along < widest:
			half = lerpf(base_width, width, sin(along / widest * PI * 0.5)) * 0.5
		else:
			half = width * 0.5 * cos((along - widest) / (1.0 - widest) * PI * 0.5)
		left.append(Vector3(-half * size, up, -along * length))
		if i < SIDE_POINTS:  # the tip is there already
			right.append(Vector3(half * size, up, -along * length))
	right.reverse()
	return left + right


func _create_mesh(top: PackedVector3Array, bottom: PackedVector3Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)  # flat faces
	var middle := Vector3(0.0, 0.0, -length * widest)
	for i: int in top.size():
		var next: int = (i + 1) % top.size()
		for point: Vector3 in [middle, top[i], top[next],
				top[i], bottom[i], top[next], top[next], bottom[i], bottom[next],
				middle + Vector3.DOWN * THICKNESS, bottom[next], bottom[i]]:
			surface.add_vertex(point)
	surface.generate_normals()
	surface.set_material(leaf_material)
	return surface.commit()


func _add_collision(to: Node3D, points: PackedVector3Array) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var collision := CollisionShape3D.new()
	collision.shape = shape
	if to == self:
		_add_generated(collision)
	else:
		to.add_child(collision)


func _add_generated(node: Node) -> void:
	add_child(node)
	_generated_nodes.append(node)
