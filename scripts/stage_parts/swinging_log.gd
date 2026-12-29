@tool
class_name SwingingLog
extends Node3D
## Heavy log on two ropes that swings from side to side across the path, always
## at the same rhythm. It knocks the ball aside, but doesn't hurt. The way past
## it is on the side it has just left. Hang it from a branch: it has none itself.
## Origin: on the floor, below where it hangs. It lies along local Z and swings
## along local X.

const CORNERS: int = 20

@export_group("Shape")
## Along the path.
@export_range(0.5, 20.0, 0.1, "suffix:m") var length: float = 3.4:
	set(value):
		length = value
		_queue_rebuild()
@export_range(0.2, 3.0, 0.05, "suffix:m") var radius: float = 0.75:
	set(value):
		radius = value
		_queue_rebuild()
## Above the floor, when it's at its lowest.
@export_range(0.0, 3.0, 0.05, "suffix:m") var clearance: float = 0.25:
	set(value):
		clearance = value
		_queue_rebuild()
## Where the ropes are tied to, above the floor.
@export_range(2.0, 40.0, 0.1, "suffix:m") var hang_height: float = 9.0:
	set(value):
		hang_height = value
		_queue_rebuild()

@export_group("Swing")
@export_range(0.0, 80.0, 0.5, "suffix:°") var swing_degrees: float = 25.0
## Time there and back.
@export_range(0.5, 20.0, 0.05, "suffix:s") var period: float = 3.4
## How far into the swing it starts (0 to 1), so that neighbours can alternate.
@export_range(0.0, 1.0, 0.01) var start_share: float = 0.0

@export_group("Look")
@export var bark_material: Material = preload("res://materials/stages/log_bark.tres")
@export var wood_material: Material = preload("res://materials/stages/log_wood.tres")
@export var rope_material: Material = preload("res://materials/stages/rope.tres")

@export_group("Sound")
## Each time it swings by. Swap for any AudioStream, or clear it for none.
@export var swing_sound: AudioStream = preload("res://assets/audio/log_swing.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var swing_volume_db: float = -12.0

var _time: float = 0.0
var _rebuild_queued: bool = false

@onready var _log: AnimatableBody3D = $Log
@onready var _shape: CollisionShape3D = $Log/CollisionShape3D
@onready var _mesh: MeshInstance3D = $Log/Wood
@onready var _ropes: MeshInstance3D = $Log/Ropes
@onready var _sound_player: AudioStreamPlayer3D = $Log/Sound


func _ready() -> void:
	_time = start_share * period
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())


## How far to the right (local X) of the middle it is, now or in a while.
func get_offset(seconds_ahead: float = 0.0) -> float:
	return sin(_get_angle(_time + seconds_ahead)) * _rope_length()


func _physics_process(delta: float) -> void:
	var before: float = get_offset()
	_time = fmod(_time + delta, period)
	_log.transform = _get_pose()
	if swing_sound != null and signf(before) != signf(get_offset()):
		_sound_player.stream = swing_sound
		_sound_player.volume_db = swing_volume_db
		_sound_player.play()


func _get_angle(time: float) -> float:
	return deg_to_rad(swing_degrees) * sin(TAU * time / period)


func _get_pose() -> Transform3D:
	var turn := Basis(Vector3.BACK, _get_angle(_time))
	return Transform3D(turn, Vector3.UP * hang_height + turn * Vector3.DOWN * _rope_length())


## From where it hangs to the middle of the log.
func _rope_length() -> float:
	return hang_height - clearance - radius


func _queue_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	var corners := PackedVector3Array()
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := Vector3(0.0, 0.0, length * 0.5)
	for corner: int in CORNERS:
		var from: float = TAU * corner / CORNERS
		var to: float = TAU * (corner + 1) / CORNERS
		var a := Vector3(cos(from), sin(from), 0.0)
		var b := Vector3(cos(to), sin(to), 0.0)
		corners.append(a * radius + half)
		corners.append(a * radius - half)
		for point: Array in [[a, half, from], [b, half, to], [a, -half, from], [b, half, to], [b, -half, to], [a, -half, from]]:
			bark.set_normal(point[0])
			bark.set_uv(Vector2(point[2] * radius, point[1].z))
			bark.add_vertex(point[0] * radius + point[1])
		for side: float in [1.0, -1.0]:
			wood.set_normal(Vector3.BACK * side)
			for point: Vector3 in [Vector3.ZERO, b if side > 0.0 else a, a if side > 0.0 else b]:
				wood.set_uv(Vector2(point.x, point.y) * radius)
				wood.add_vertex(point * radius + half * side)
	var shape := ConvexPolygonShape3D.new()
	shape.points = corners
	_shape.shape = shape
	bark.set_material(bark_material)
	wood.set_material(wood_material)
	_mesh.mesh = wood.commit(bark.commit())

	# Around the log, and up to the branch.
	var ropes := SurfaceTool.new()
	ropes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var line := CylinderMesh.new()
		line.top_radius = 0.07
		line.bottom_radius = 0.07
		line.height = _rope_length() - radius
		line.radial_segments = 8
		MeshBuilder.append(ropes, line, Transform3D(Basis.IDENTITY, Vector3(0.0, radius + line.height * 0.5, side * length * 0.32)))
		var loop := TorusMesh.new()
		loop.inner_radius = radius - 0.04
		loop.outer_radius = radius + 0.1
		loop.rings = 24
		loop.ring_segments = 8
		MeshBuilder.append(ropes, loop, Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled_local(Vector3(1.0, 1.8, 1.0)), Vector3(0.0, 0.0, side * length * 0.32)))
	ropes.set_material(rope_material)
	_ropes.mesh = ropes.commit()
	_log.transform = _get_pose()
