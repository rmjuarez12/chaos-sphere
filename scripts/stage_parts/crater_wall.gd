@tool
class_name CraterWall
extends MeshInstance3D
## The inside of a volcano's crater: a ring of rock around the stage, with lava
## running down it. Only scenery, so keep it well away from where the ball goes.
## With faces_out it's the outside of the mountain instead.
## Origin: middle of the ring, at the height of the lava.

const COLUMNS: int = 96
const ROWS: int = 12
## How far the rock can stand out of the ring.
const BULGE: float = 3.0

@export_range(10.0, 300.0, 1.0, "suffix:m") var radius: float = 55.0:
	set(value):
		radius = value
		_queue_rebuild()
@export_range(1.0, 200.0, 1.0, "suffix:m") var height: float = 26.0:
	set(value):
		height = value
		_queue_rebuild()
## How much further out it is at the top. Below 0 it closes over the stage like
## a cavern with a hole on top.
@export_range(-100.0, 100.0, 1.0, "suffix:m") var lean: float = 14.0:
	set(value):
		lean = value
		_queue_rebuild()
## Seen from outside instead of from inside.
@export var faces_out: bool = false:
	set(value):
		faces_out = value
		_queue_rebuild()
@export var rock_material: Material = preload("res://materials/stages/crater_rock.tres")

var _rebuild_queued: bool = false


func _ready() -> void:
	add_to_group(StageBackdrop.SCENERY_GROUP)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rebuild()


## Opens it up into a wide crater with everything up to this far from the middle
## inside, for a camera that looks at the stage from further away than the wall.
func surround(distance: float) -> void:
	var wide: float = maxf(radius, distance + BULGE)
	height *= wide / radius
	radius = wide
	lean = absf(lean)


## Whether a place is within the ring, seen from above.
func is_around(place: Vector3) -> bool:
	return ((place - global_position) * Vector3(1.0, 0.0, 1.0)).length() < radius


func _queue_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)  # flat faces
	for row in ROWS:
		for column in COLUMNS:
			var corners: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
			if faces_out:
				corners.reverse()
			for corner: Vector2i in corners:
				_add_point(surface, column + corner.x, row + corner.y)
	surface.generate_normals()
	surface.set_material(rock_material)
	mesh = surface.commit()


func _add_point(surface: SurfaceTool, column: int, row: int) -> void:
	var up: float = float(row) / ROWS
	var number: int = column % COLUMNS
	var angle: float = TAU * number / COLUMNS
	var top: float = height * (0.85 + 0.15 * sin(number * 1.9) * sin(number * 0.7))
	var bulge: float = sin(number * 2.3 + row * 1.7) * 1.2 + sin(number * 0.9 - row * 0.6) * 1.8
	var away: float = radius + lean * up * up + bulge
	surface.set_uv(Vector2(TAU * column / COLUMNS * radius, up * height))
	surface.add_vertex(Vector3(sin(angle) * away, up * top - 1.0, cos(angle) * away))
