@tool
class_name SinkingRock
extends AnimatableBody3D
## Rock floating on lava. It sinks under the weight of the ball and glows hotter
## the deeper it is, then floats back up once the ball has left. Put it in a
## LavaPool with its top a little above the surface: the lava does the burning.
## With a drift it also floats back and forth, and carries the ball along.
## Origin: middle of the top.

## Emitted each time the ball gets on (hook for effects).
signal boarded

const CORNERS: int = 13
## The edge slopes down this far (in and down), so the ball can roll onto the
## rock from one that has sunk a little.
const BEVEL := Vector2(0.3, 0.14)
const MATERIAL: Material = preload("res://materials/stages/lava_rock.tres")

@export_range(0.5, 10.0, 0.05, "suffix:m") var radius: float = 1.9:
	set(value):
		radius = value
		_queue_rebuild()
@export_range(0.2, 5.0, 0.05, "suffix:m") var thickness: float = 1.4:
	set(value):
		thickness = value
		_queue_rebuild()

@export_group("Sinking")
@export_range(0.1, 5.0, 0.05, "suffix:m") var sink_depth: float = 1.3
## Time from the surface to sink_depth, with the ball on it. Slow at first.
@export_range(0.1, 20.0, 0.05, "suffix:s") var sink_time: float = 4.2
## Time to float all the way back up.
@export_range(0.1, 20.0, 0.05, "suffix:s") var rise_time: float = 1.6

@export_group("Drift")
## Far end of the way it floats back and forth, from where it is. Zero = it stays.
@export var drift := Vector3.ZERO
## One full there-and-back trip, including both pauses.
@export_range(0.2, 60.0, 0.1, "suffix:s") var drift_cycle: float = 6.0
@export_range(0.0, 30.0, 0.05, "suffix:s") var drift_pause: float = 0.5

@export_group("Sound")
## As the ball gets on. Swap for any AudioStream, or clear it for none.
@export var sink_sound: AudioStream = preload("res://assets/audio/rock_sink.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var sink_volume_db: float = -10.0

## How far through sink_time it is: 0 = afloat, 1 = at sink_depth.
var sunk: float = 0.0

var _rest_position: Vector3
var _is_ridden: bool = false
var _drift_elapsed: float = 0.0
var _rebuild_queued: bool = false
var _generated_nodes: Array[Node] = []
var _mesh: MeshInstance3D
var _trigger: Area3D

@onready var _sound_player: AudioStreamPlayer3D = $SinkSound


func _init() -> void:
	collision_layer = StagePiece.STAGE_LAYER
	collision_mask = 0
	sync_to_physics = false


func _ready() -> void:
	_rebuild()
	_rest_position = position
	sync_to_physics = not Engine.is_editor_hint()
	set_physics_process(not Engine.is_editor_hint())


func _physics_process(delta: float) -> void:
	var is_ridden: bool = _trigger.has_overlapping_bodies()
	if is_ridden and not _is_ridden:
		_play_sound()
		boarded.emit()
	_is_ridden = is_ridden
	sunk = move_toward(sunk, 1.0 if is_ridden else 0.0, delta / (sink_time if is_ridden else rise_time))
	_drift_elapsed += delta
	var drifted: float = PlatformMotion.ping_pong(_drift_elapsed, drift_cycle, drift_pause, PlatformMotion.Easing.SMOOTH)
	position = _rest_position + drift * drifted + Vector3.DOWN * sink_depth * sunk * sunk
	_mesh.set_instance_shader_parameter(&"heat", sunk)


func _play_sound() -> void:
	if sink_sound == null:
		return
	_sound_player.stream = sink_sound
	_sound_player.volume_db = sink_volume_db
	_sound_player.play()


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

	# The mesh and the solid shape share these corners, so what you see holds.
	var top := PackedVector3Array()
	var edge := PackedVector3Array()
	var bottom := PackedVector3Array()
	for i in CORNERS:
		var angle: float = TAU * (i + 0.2 * sin(i * 2.4)) / CORNERS
		var out := Vector3(sin(angle), 0.0, cos(angle)) * radius * (0.98 + 0.02 * sin(i * 4.1))
		top.append(out - out.normalized() * BEVEL.x)
		edge.append(out + Vector3.DOWN * BEVEL.y)
		bottom.append(out * 0.8 + Vector3.DOWN * thickness)
	var shape := ConvexPolygonShape3D.new()
	shape.points = top + edge + bottom
	var collision := CollisionShape3D.new()
	collision.shape = shape
	_add_generated(collision)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _create_mesh(top, edge, bottom)
	_add_generated(_mesh)

	# Just above the top, so it feels the ball resting there.
	_trigger = Area3D.new()
	_trigger.collision_layer = 0
	_trigger.collision_mask = 1  # the ball
	_trigger.monitorable = false
	var trigger_shape := CylinderShape3D.new()
	trigger_shape.radius = radius
	trigger_shape.height = 0.3
	var trigger_collision := CollisionShape3D.new()
	trigger_collision.shape = trigger_shape
	_trigger.add_child(trigger_collision)
	_add_generated(_trigger)


func _create_mesh(top: PackedVector3Array, edge: PackedVector3Array, bottom: PackedVector3Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)  # flat faces
	for i in top.size():
		var next: int = (i + 1) % top.size()
		for point: Vector3 in [Vector3.ZERO, top[next], top[i]]:
			surface.add_vertex(point)
		for ring: Array[PackedVector3Array] in [[top, edge] as Array[PackedVector3Array], [edge, bottom] as Array[PackedVector3Array]]:
			for point: Vector3 in [ring[0][i], ring[0][next], ring[1][i], ring[0][next], ring[1][next], ring[1][i]]:
				surface.add_vertex(point)
	surface.generate_normals()
	surface.set_material(MATERIAL)
	return surface.commit()


func _add_generated(node: Node) -> void:
	add_child(node)
	_generated_nodes.append(node)
