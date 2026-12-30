@tool
class_name PlateDriven
extends AnimatableBody3D
## Base for what a PressurePlate opens for a while: Drawbridge and Portcullis. A clock
## on the wall over it shows how long it stays open. Once the ball has made it through,
## it stays open for good, so nobody is locked in, or out from a coin left behind.
## Origin: middle of the opening, on the floor. The ball comes from +Z.

signal opened
signal closed
signal passed

const DIAL_THICKNESS: float = 0.16

## Any of these opens it.
@export var plates: Array[PressurePlate] = []
@export_range(1.0, 40.0, 0.1, "suffix:m") var width: float = 6.0:
	set(value):
		width = value
		queue_rebuild()
@export_range(0.05, 10.0, 0.05, "suffix:s") var open_duration: float = 0.7
@export_range(0.05, 10.0, 0.05, "suffix:s") var close_duration: float = 1.6
## How far behind the origin the ball has made it.
@export_range(0.0, 20.0, 0.1, "suffix:m") var passed_after: float = 1.6

@export_group("Clock")
@export_range(0.0, 5.0, 0.1, "suffix:m") var dial_radius: float = 1.1:
	set(value):
		dial_radius = value
		queue_rebuild()
## Its middle, from the origin. It faces +Z.
@export var dial_place: Vector3 = Vector3(0.0, 8.0, 2.3):
	set(value):
		dial_place = value
		queue_rebuild()

@export_group("Sound")
## Swap for any AudioStream, or clear it for none.
@export var open_sound: AudioStream = preload("res://assets/audio/gate_open.wav")
@export var close_sound: AudioStream = preload("res://assets/audio/rock_sink.wav")

## 0 = closed, 1 = open.
var openness: float = 0.0
var is_passed: bool = false

var _rest: Transform3D
var _dial: MeshInstance3D
var _behind: Area3D
var _generated: Array[Node] = []
var _is_queued: bool = false
var _was_opening: bool = false

@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_rest = transform
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	sync_to_physics = true
	for plate: PressurePlate in plates:
		plate.add_driven(self)
	transform = _pose_at(0.0)


## Override: where it is, in the parent's space, from closed (0) to open (1).
func _pose_at(_openness: float) -> Transform3D:
	return _rest


## Override: adds the shapes and meshes.
func _build() -> void:
	pass


## Override: something is in the way of closing.
func _is_blocked() -> bool:
	return false


func is_opening() -> bool:
	return is_passed or plates.any(func(plate: PressurePlate) -> bool: return plate.is_active())


func _physics_process(delta: float) -> void:
	if not is_passed and openness > 0.5 and _has_ball(_behind):
		is_passed = true
		passed.emit()
	var opening: bool = is_opening()
	if opening != _was_opening:
		_was_opening = opening
		_play(open_sound if opening else close_sound)
	if opening:
		if openness < 1.0:
			openness = minf(openness + delta / open_duration, 1.0)
			if openness >= 1.0:
				opened.emit()
	elif openness > 0.0 and not _is_blocked():
		openness = maxf(openness - delta / close_duration, 0.0)
		if openness <= 0.0:
			closed.emit()
	transform = _pose_at(openness)
	var share: float = 1.0 if is_passed else 0.0
	for plate: PressurePlate in plates:
		share = maxf(share, plate.time_left / plate.hold_duration)
	_dial.set_instance_shader_parameter(&"share", share)


func _has_ball(area: Area3D) -> bool:
	return area.get_overlapping_bodies().any(func(body: Node3D) -> bool: return body is Ball and not (body as Ball).freeze)


func _play(sound: AudioStream) -> void:
	if sound != null:
		_sound_player.stream = sound
		_sound_player.play()


func queue_rebuild() -> void:
	if is_inside_tree() and not _is_queued:
		_is_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_is_queued = false
	for node: Node in _generated:
		node.free()
	_generated.clear()
	_build()
	var color: Color = plates[0].color if not plates.is_empty() and plates[0] != null else Color(1.0, 0.74, 0.2)
	_dial = PressurePlate.create_dial(dial_radius, DIAL_THICKNESS, color)
	_dial.name = "Dial"
	_add_fixed(_dial, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), dial_place))
	_behind = _create_area(Vector3(width + 2.0, 5.0, 3.0))
	_add_fixed(_behind, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.0, -passed_after - 1.5)))


func _create_area(size: Vector3) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 1
	area.monitorable = false
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	area.add_child(collision)
	return area


## Stays where it is while the rest moves.
func _add_fixed(node: Node3D, at: Transform3D) -> void:
	_add_generated(node)
	node.top_level = true
	node.global_transform = (get_parent() as Node3D).global_transform * _rest * at if get_parent() is Node3D else _rest * at


func _add_generated(node: Node) -> void:
	add_child(node)
	_generated.append(node)


func _add_mesh(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	_add_generated(instance)
	return instance


func _add_solid(size: Vector3, at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	_add_generated(collision)
