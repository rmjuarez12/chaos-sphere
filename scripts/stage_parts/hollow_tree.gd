@tool
class_name HollowTree
extends StagePiece
## Trunk of a giant tree that is hollow, with an opening to get in. It has no floor
## and no roof: put a RoundFloor in it and a JungleTree on top.
## Origin: middle of the trunk, at the height of the floor inside. The opening is
## toward +Z, where the ball comes from.

const COLUMNS: int = 72
## The doorstep of an opening is this far below the floor inside: at the same height the
## two would flicker.
const STEP_DEPTH: float = 0.12

## Outside.
@export_range(2.0, 60.0, 0.1, "suffix:m") var radius: float = 15.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(0.2, 10.0, 0.1, "suffix:m") var wall_thickness: float = 1.8:
	set(value):
		wall_thickness = value
		queue_rebuild()
@export_range(1.0, 100.0, 0.5, "suffix:m") var height: float = 34.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 200.0, 0.5, "suffix:m") var depth: float = 50.0:
	set(value):
		depth = value
		queue_rebuild()
## Width and height of the opening.
@export var opening := Vector2(9.0, 9.0):
	set(value):
		opening = value
		queue_rebuild()
## The same for one on the other side. 0 = none.
@export var back_opening := Vector2.ZERO:
	set(value):
		back_opening = value
		queue_rebuild()
@export var inner_material: Material = preload("res://materials/stages/hollow_wood.tres"):
	set(value):
		inner_material = value
		queue_rebuild()


func _build() -> void:
	var outside := SurfaceTool.new()
	outside.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inside := SurfaceTool.new()
	inside.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner: float = radius - wall_thickness
	var front: float = _add_opening(outside, inside, 0.0, opening)
	var back: float = _add_opening(outside, inside, PI, back_opening) if back_opening.x > 0.0 else 0.0
	# The walls between them.
	for side: float in [1.0, -1.0]:
		var count: int = maxi(roundi((PI - front - back) / TAU * COLUMNS), 1)
		for i: int in count:
			var ends: Array[float] = [side * lerpf(front, PI - back, float(i) / count), side * lerpf(front, PI - back, float(i + 1) / count)]
			ends.sort()
			_add_wall(outside, radius, ends[0], ends[1], Vector2(-depth, -depth), Vector2(height, height), false)
			_add_wall(inside, inner, ends[0], ends[1], Vector2(-depth, -depth), Vector2(height, height), true)
	outside.set_material(_material())
	inside.set_material(inner_material)
	_add_shape_and_mesh(MeshBuilder.create_trimesh_shape([outside, inside]), inside.commit(outside.commit()), Transform3D.IDENTITY)


## Around the opening in the middle of `turn`. Returns half its angle.
func _add_opening(outside: SurfaceTool, inside: SurfaceTool, turn: float, size: Vector2) -> float:
	var inner: float = radius - wall_thickness
	# It begins and ends exactly at the edge of a column.
	var half: float = asin(clampf(size.x * 0.5 / radius, 0.0, 1.0))
	var across: int = maxi(roundi(half * 2.0 / TAU * COLUMNS / 2.0) * 2, 8)
	for i: int in across:
		var from: float = turn + lerpf(-half, half, float(i) / across)
		var to: float = turn + lerpf(-half, half, float(i + 1) / across)
		var from_top: float = _get_arch(size.y, 2.0 * i / across - 1.0)
		var to_top: float = _get_arch(size.y, 2.0 * (i + 1) / across - 1.0)
		_add_wall(outside, radius, from, to, Vector2(-depth, -depth), Vector2.ONE * -STEP_DEPTH, false)
		_add_wall(outside, radius, from, to, Vector2(from_top, to_top), Vector2(height, height), false)
		_add_wall(inside, inner, from, to, Vector2(-depth, -depth), Vector2.ONE * -STEP_DEPTH, true)
		_add_wall(inside, inner, from, to, Vector2(from_top, to_top), Vector2(height, height), true)
		# The thickness of the wall, above the opening and below it.
		_add_quad(inside, _at(radius, from, from_top), _at(radius, to, to_top), _at(inner, to, to_top), _at(inner, from, from_top))
		_add_quad(inside, _at(inner, from, -STEP_DEPTH), _at(inner, to, -STEP_DEPTH), _at(radius, to, -STEP_DEPTH), _at(radius, from, -STEP_DEPTH))
	return half


## Height of an opening there: -1 and 1 are its sides, 0 its middle.
func _get_arch(top: float, side: float) -> float:
	return top * pow(maxf(1.0 - side * side, 0.0), 0.4)


func _at(distance: float, angle: float, up: float) -> Vector3:
	return Vector3(sin(angle) * distance, up, cos(angle) * distance)


## `below` and `above`: its lower and upper end at both sides.
func _add_wall(surface: SurfaceTool, distance: float, from: float, to: float, below: Vector2, above: Vector2, faces_in: bool) -> void:
	var points: Array[Vector3] = [_at(distance, from, below.x), _at(distance, from, above.x), _at(distance, to, above.y), _at(distance, to, below.y)]
	var angles: Array[float] = [from, from, to, to]
	for i: int in ([0, 2, 1, 0, 3, 2] if faces_in else [0, 1, 2, 0, 2, 3]):
		surface.set_normal(_at(-1.0 if faces_in else 1.0, angles[i], 0.0))
		surface.add_vertex(points[i])


func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	surface.set_normal((c - a).cross(b - a).normalized() if a.distance_to(c) > 0.001 else Vector3.UP)
	for point: Vector3 in [a, b, c, a, c, d]:
		surface.add_vertex(point)


func _default_material() -> Material:
	return preload("res://materials/stages/jungle_bark.tres")
