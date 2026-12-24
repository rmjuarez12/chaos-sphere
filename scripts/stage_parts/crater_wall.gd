@tool
class_name CraterWall
extends MeshInstance3D
## The inside of a volcano's crater: a ring of rock around the stage, with lava
## running down it. Only scenery, so keep it well away from where the ball goes.
## Origin: middle of the ring, at the height of the lava.

const COLUMNS: int = 96
const ROWS: int = 12

@export_range(10.0, 300.0, 1.0, "suffix:m") var radius: float = 55.0:
	set(value):
		radius = value
		_rebuild()
@export_range(1.0, 200.0, 1.0, "suffix:m") var height: float = 26.0:
	set(value):
		height = value
		_rebuild()
## How much further out it is at the top.
@export_range(0.0, 100.0, 1.0, "suffix:m") var lean: float = 14.0:
	set(value):
		lean = value
		_rebuild()
@export var rock_material: Material = preload("res://materials/stages/crater_rock.tres")


func _ready() -> void:
	add_to_group(StageBackdrop.SCENERY_GROUP)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rebuild()


func _rebuild() -> void:
	if not is_node_ready():
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)  # flat faces
	for row in ROWS:
		for column in COLUMNS:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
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
