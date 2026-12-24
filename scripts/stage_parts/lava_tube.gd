@tool
class_name LavaTube
extends StagePiece
## Tunnel with an arched roof through solid rock. Only the rock: lay a floor in it.
## The roof is solid too, so nobody can fly over what's inside. It casts no
## shadow, so it isn't dark inside.
## Origin: middle of the start edge of the floor. The tunnel runs toward -Z.

## The right half of the arch from the bottom up: share of the half width, and of the height.
const ARCH: PackedVector2Array = [
	Vector2(1.0, 0.0), Vector2(1.0, 0.42), Vector2(0.84, 0.72), Vector2(0.45, 1.0)]

@export_range(1.0, 200.0, 0.1, "suffix:m") var length: float = 20.0:
	set(value):
		length = value
		queue_rebuild()
## Between the walls, inside.
@export_range(2.0, 30.0, 0.1, "suffix:m") var width: float = 8.0:
	set(value):
		width = value
		queue_rebuild()
## The camera is 3 m above the ball, so keep it well above that.
@export_range(2.0, 20.0, 0.1, "suffix:m") var height: float = 5.4:
	set(value):
		height = value
		queue_rebuild()
## How thick the rock is around it.
@export_range(0.2, 10.0, 0.1, "suffix:m") var thickness: float = 1.2:
	set(value):
		thickness = value
		queue_rebuild()
## How far the walls go down below the floor.
@export_range(0.0, 20.0, 0.1, "suffix:m") var depth: float = 3.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	var outside: float = width * 0.5 + thickness
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)  # flat faces
	for side: float in [-1.0, 1.0]:
		var from := Vector2(width * 0.5, -depth)
		for point: Vector2 in ARCH:
			var to := Vector2(point.x * width * 0.5, point.y * height)
			_add_prism(surface, PackedVector2Array([from, Vector2(outside, from.y), Vector2(outside, to.y), to]), side)
			from = to
		_add_prism(surface, PackedVector2Array([Vector2(0.0, height), from, Vector2(outside, height),
			Vector2(outside, height + thickness), Vector2(0.0, height + thickness)]), side)
	surface.generate_normals()
	surface.set_material(_material())
	var rock := MeshInstance3D.new()
	rock.mesh = surface.commit()
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_generated(rock)


## A piece of the rock, all along the tunnel. `outline` goes counterclockwise as
## seen from the start for side 1; -1 mirrors it.
func _add_prism(surface: SurfaceTool, outline: PackedVector2Array, side: float) -> void:
	var points := PackedVector3Array()
	for point: Vector2 in outline:
		points.append(Vector3(point.x * side, point.y, 0.0))
		points.append(Vector3(point.x * side, point.y, -length))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var collision := CollisionShape3D.new()
	collision.shape = shape
	_add_generated(collision)

	var corners: int = outline.size()
	for i in corners:
		var next: int = (i + 1) % corners
		_add_quad(surface, points[i * 2], points[next * 2], points[next * 2 + 1], points[i * 2 + 1], side)
	for i in range(1, corners - 1):
		_add_triangle(surface, points[0], points[i * 2], points[i * 2 + 2], -side)
		_add_triangle(surface, points[1], points[i * 2 + 1], points[i * 2 + 3], side)


func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, side: float) -> void:
	_add_triangle(surface, a, b, c, side)
	_add_triangle(surface, a, c, d, side)


func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, side: float) -> void:
	for point: Vector3 in ([a, b, c] if side > 0.0 else [a, c, b]):
		surface.add_vertex(point)


func _default_material() -> Material:
	return preload("res://materials/stages/cave_rock.tres")
