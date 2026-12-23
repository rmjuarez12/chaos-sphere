@tool
class_name SurfacePatch
extends Area3D
## A patch of another surface lying on a floor, like snow on ice. Not solid: the
## ball rolls on the floor below, but handles as on the patch.
## Origin: the middle, on top of the floor. Turn it along with a sloped floor.

const EDGE_HEIGHT: float = 0.05
const EDGE_POINTS: int = 56
## Rings of the mesh between the middle and the edge.
const RINGS: int = 4

@export var floor_surface: FloorSurface:
	set(value):
		floor_surface = value
		_queue_rebuild()
@export var size: Vector2 = Vector2(4.0, 3.0):
	set(value):
		size = value
		_queue_rebuild()
## Height in the middle. Only for looks: the ball sinks into it.
@export_range(0.0, 0.5, 0.01, "suffix:m") var height: float = 0.13:
	set(value):
		height = value
		_queue_rebuild()
## Another number gives another outline.
@export_range(0, 100, 1) var shape: int = 0:
	set(value):
		shape = value
		_queue_rebuild()

@export_group("Spray")
## Rolling faster than this throws up bits of it.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var spray_min_speed: float = 2.5

var _is_rebuild_queued: bool = false
var _ball: Ball

@onready var _mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var _collision_shape: CollisionShape3D = $CollisionShape3D
@onready var _spray: CPUParticles3D = $Spray


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _physics_process(_delta: float) -> void:
	if _ball == null:
		return
	var contact: Vector3 = _ball.global_position + Vector3.DOWN * _ball.ball_radius
	_spray.emitting = _ball.is_on_ground() and covers(contact) and _ball.linear_velocity.length() > spray_min_speed
	_spray.global_position = contact


## Whether a point (on the floor) lies in the patch.
func covers(point: Vector3) -> bool:
	var local: Vector3 = to_local(point)
	var flat := Vector2(local.x, local.z)
	return absf(local.y) < 0.5 and flat.length() <= _get_edge(flat.angle())


func _on_body_entered(body: Node3D) -> void:
	if body is Ball:
		_ball = body as Ball
		_ball.add_patch(self)


func _on_body_exited(body: Node3D) -> void:
	if body == _ball:
		_ball.remove_patch(self)
		_ball = null
		_spray.emitting = false


## Distance from the middle to the edge: a rounded rectangle with bumps. Never
## outside of `size`.
func _get_edge(angle: float) -> float:
	var half: Vector2 = size * 0.5
	var across: float = pow(absf(cos(angle)) / half.x, 4.0) + pow(absf(sin(angle)) / half.y, 4.0)
	var bumps: float = sin(angle * 5.0 + shape * 1.7) * 0.5 + sin(angle * 8.0 + shape * 2.9) * 0.3 + sin(angle * 3.0 + shape) * 0.2
	return pow(across, -0.25) * (0.93 + 0.07 * bumps)


func _queue_rebuild() -> void:
	if not is_node_ready() or _is_rebuild_queued:
		return
	_is_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_is_rebuild_queued = false
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 1.0, size.y)
	_collision_shape.shape = box
	_mesh_instance.mesh = _build_mesh()


## A low mound with an upright edge.
func _build_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for i in EDGE_POINTS:
		var from: float = TAU * i / EDGE_POINTS
		var to: float = TAU * (i + 1) / EDGE_POINTS
		for ring in RINGS:
			var inner: float = float(ring) / RINGS
			var outer: float = float(ring + 1) / RINGS
			_add_triangle(tool, [_mound(from, inner), _mound(from, outer), _mound(to, outer)])
			if ring > 0:
				_add_triangle(tool, [_mound(from, inner), _mound(to, outer), _mound(to, inner)])
	tool.set_smooth_group(1)
	for i in EDGE_POINTS:
		var from: Vector3 = _mound(TAU * i / EDGE_POINTS, 1.0)
		var to: Vector3 = _mound(TAU * (i + 1) / EDGE_POINTS, 1.0)
		var down := Vector3.DOWN * EDGE_HEIGHT
		_add_triangle(tool, [from, from + down, to + down], Color.RED)
		_add_triangle(tool, [from, to + down, to], Color.RED)
	tool.generate_normals()
	if floor_surface != null:
		tool.set_material(floor_surface.material)
	return tool.commit()


func _mound(angle: float, share: float) -> Vector3:
	var away: float = _get_edge(angle) * share
	return Vector3(cos(angle) * away, EDGE_HEIGHT + (height - EDGE_HEIGHT) * (1.0 - share * share), sin(angle) * away)


func _add_triangle(tool: SurfaceTool, points: Array[Vector3], color := Color.BLACK) -> void:
	for point: Vector3 in points:
		tool.set_color(color)
		tool.add_vertex(point)
