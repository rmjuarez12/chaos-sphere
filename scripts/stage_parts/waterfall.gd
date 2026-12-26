@tool
class_name Waterfall
extends Node3D
## Water pouring over an edge. The ball goes right through it, so there can be
## something behind it.
## Origin: middle of the edge it pours over. It faces +Z.

const ROWS: int = 14
const COLUMNS: int = 10

@export_range(0.5, 60.0, 0.1, "suffix:m") var width: float = 8.0:
	set(value):
		width = value
		_queue_rebuild()
@export_range(0.5, 200.0, 0.1, "suffix:m") var height: float = 6.0:
	set(value):
		height = value
		_queue_rebuild()
## How far from the edge it comes down.
@export_range(0.0, 20.0, 0.1, "suffix:m") var reach: float = 1.4:
	set(value):
		reach = value
		_queue_rebuild()
## Foam where it hits the water below.
@export var has_foam: bool = true:
	set(value):
		has_foam = value
		_queue_rebuild()
@export var water_material: Material = preload("res://materials/stages/waterfall.tres")

var _rebuild_queued: bool = false

@onready var _mesh: MeshInstance3D = $Water
@onready var _foam: CPUParticles3D = $Foam


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in ROWS:
		for column: int in COLUMNS:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				# More rows near the top, where it bends.
				var down: float = pow(float(row + corner.y) / ROWS, 1.8)
				var across: float = float(column + corner.x) / COLUMNS - 0.5
				surface.set_uv(Vector2(across * width, down * height))
				surface.add_vertex(Vector3(across * width, -down * height, reach * sqrt(down)))
	surface.generate_normals()
	surface.set_material(water_material)
	_mesh.mesh = surface.commit()
	_foam.emitting = has_foam
	_foam.visible = has_foam
	_foam.position = Vector3(0.0, -height + 0.2, reach)
	_foam.emission_box_extents = Vector3(width * 0.5, 0.1, 0.3)
	_foam.amount = maxi(int(width * 5.0), 8)
