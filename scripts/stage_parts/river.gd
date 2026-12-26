@tool
class_name River
extends Node3D
## Shallow water that flows past a stage. Only scenery: it has no collision and
## doesn't move the ball. Lay a bed under it and, where the ball could end up in
## it, a FallZone just below the surface. It can bend.
## Origin: middle of the start edge, on its bed. It flows toward -Z.

## Pieces that a bend is made of.
const STEP: float = 1.5
const LANES: int = 8

@export_range(1.0, 200.0, 0.1, "suffix:m") var length: float = 20.0:
	set(value):
		length = value
		_queue_rebuild()
@export_range(1.0, 60.0, 0.1, "suffix:m") var width: float = 8.0:
	set(value):
		width = value
		_queue_rebuild()
## Total turn over its length: positive turns right. 0 = straight.
@export_range(-360.0, 360.0, 1.0, "suffix:°") var turn_degrees: float = 0.0:
	set(value):
		turn_degrees = value
		_queue_rebuild()
@export_range(0.05, 2.0, 0.01, "suffix:m") var depth: float = 0.24:
	set(value):
		depth = value
		_queue_rebuild()
## Where its pattern starts, to go on from another piece of the same river: the
## length of all the pieces before it.
@export_range(0.0, 1000.0, 0.01, "suffix:m") var pattern_start: float = 0.0:
	set(value):
		pattern_start = value
		_queue_rebuild()

@export_group("Look")
@export var water_material: Material = preload("res://materials/stages/river_water.tres")
## How fast its pattern moves.
@export_range(0.0, 30.0, 0.1, "suffix:m/s") var flow_speed: float = 6.0

@export_group("Sound")
## Should loop. Empty = none.
@export var water_sound: AudioStream = preload("res://assets/audio/river.wav")

var _rebuild_queued: bool = false
var _generated_nodes: Array[Node] = []

@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_rebuild()
	set_process(not Engine.is_editor_hint())
	if not Engine.is_editor_hint() and water_sound != null:
		_sound_player.stream = water_sound
		_sound_player.play()


## Sounds from wherever it's closest to the camera.
func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var at: Vector2 = BendLine.locate(length, turn_degrees, to_local(camera.global_position))
	_sound_player.position = BendLine.get_pose(length, turn_degrees, clampf(at.y, 0.0, length)) * Vector3(clampf(at.x, -width * 0.5, width * 0.5), 0.0, 0.0)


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
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	var rows: int = ceili(length / STEP)
	for row: int in rows:
		for lane: int in LANES:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var along: float = float(row + corner.y) / rows * length
				var across: float = (float(lane + corner.x) / LANES - 0.5) * width
				# In metres. The water runs along v.
				surface.set_uv(Vector2(across, pattern_start + along))
				surface.add_vertex(BendLine.get_pose(length, turn_degrees, along) * Vector3(across, depth, 0.0))
	surface.set_material(water_material)
	var water := MeshInstance3D.new()
	water.mesh = surface.commit()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.set_instance_shader_parameter(&"half_width", width * 0.5)
	water.set_instance_shader_parameter(&"speed", flow_speed)
	_add_generated(water)


func _add_generated(node: Node) -> void:
	add_child(node)
	_generated_nodes.append(node)
