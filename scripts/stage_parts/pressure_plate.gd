@tool
class_name PressurePlate
extends Area3D
## Golden plate in the floor of the fortress: rolling over it opens the drawbridges
## and portcullises that name it (see PlateDriven). It counts down once the ball is
## off it, and its light drains like a clock; then they close again.
## Origin: its middle, on the floor. The ball rolls over it without a bump.

signal pressed
signal ran_out

const DIAL: Shader = preload("res://materials/plate_dial.gdshader")
const RISE: float = 0.05
const TICK_FROM: float = 3.0

@export_range(0.5, 6.0, 0.1, "suffix:m") var radius: float = 1.5:
	set(value):
		radius = value
		_rebuild()
## How long what it opens stays open after the ball has left it.
@export_range(0.5, 60.0, 0.5, "suffix:s") var hold_duration: float = 7.0
## What it opens shows the same colour.
@export var color: Color = Color(1.0, 0.74, 0.2):
	set(value):
		color = value
		_rebuild()

@export_group("Sound")
## Swap for any AudioStream, or clear it for none.
@export var press_sound: AudioStream = preload("res://assets/audio/impact_clank.wav")
## In the last seconds, faster and faster.
@export var tick_sound: AudioStream = preload("res://assets/audio/menu_move.wav")

var time_left: float = 0.0
## Everything it opens has been passed and stays open: nothing left to count.
var is_done: bool = false

var _is_down: bool = false
var _next_tick: float = 0.0
var _dial: MeshInstance3D
var _driven: Array[PlateDriven] = []

@onready var _press_player: AudioStreamPlayer3D = $PressSound
@onready var _tick_player: AudioStreamPlayer = $TickSound


## The clock on a plate, or on the wall over what it opens. Lies flat, facing up.
static func create_dial(dial_radius: float, thickness: float, dial_color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = dial_radius
	mesh.bottom_radius = dial_radius
	mesh.height = thickness
	mesh.radial_segments = 40
	mesh.rings = 0
	var material := ShaderMaterial.new()
	material.shader = DIAL
	material.set_shader_parameter(&"light_color", dial_color)
	material.set_shader_parameter(&"radius", dial_radius)
	mesh.material = material
	var dial := MeshInstance3D.new()
	dial.mesh = mesh
	dial.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return dial


func _ready() -> void:
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())


func add_driven(piece: PlateDriven) -> void:
	_driven.append(piece)


func is_active() -> bool:
	return time_left > 0.0


## 1 = just pressed, 0 = run out.
func get_share() -> float:
	return 1.0 if is_done else clampf(time_left / hold_duration, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if not is_done and not _driven.is_empty() and _driven.all(func(piece: PlateDriven) -> bool: return piece.is_passed):
		is_done = true
	var was_active: bool = is_active()
	var is_down: bool = get_overlapping_bodies().any(func(body: Node3D) -> bool: return body is Ball and not (body as Ball).freeze)
	if is_down:
		time_left = hold_duration
		_next_tick = minf(TICK_FROM, hold_duration)
		if not _is_down:
			_play(_press_player, press_sound)
			pressed.emit()
	elif was_active:
		time_left = maxf(time_left - delta, 0.0)
		if not is_done and time_left <= _next_tick and time_left > 0.0:
			_play(_tick_player, tick_sound)
			_next_tick = time_left - lerpf(0.18, 0.5, time_left / TICK_FROM)
		if not is_active():
			ran_out.emit()
	_is_down = is_down
	_dial.position.y = move_toward(_dial.position.y, RISE * (-0.3 if is_down else 0.5), delta * 0.5)
	_dial.set_instance_shader_parameter(&"share", get_share())


func _play(player: Node, sound: AudioStream) -> void:
	if sound != null:
		player.set(&"stream", sound)
		player.call(&"play")


func _rebuild() -> void:
	if not is_node_ready() and not is_inside_tree():
		return
	if _dial != null:
		_dial.free()
	_dial = create_dial(radius, RISE, color)
	_dial.name = "Dial"
	_dial.position.y = RISE * 0.5
	add_child(_dial)
	var shape := CylinderShape3D.new()
	shape.radius = radius * 0.95
	shape.height = 0.6
	($Shape as CollisionShape3D).shape = shape
	($Shape as CollisionShape3D).position.y = 0.3
