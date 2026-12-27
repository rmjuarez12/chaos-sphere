@tool
class_name WindingTunnel
extends StagePiece
## Lava tube that winds along a curve: a floor that curves up into the walls, so
## the ball can ride up the outside of a bend, and a solid roof, so nobody can fly
## over what's inside. It casts no shadow, so it isn't dark inside.
## The curve is the middle of the floor. It goes straight from point to point, so
## give it one every metre or two in a bend.

## Strips the floor is made of. More = rounder.
const FLOOR_STRIPS: int = 16
## The right wall and half of the roof from the bottom up: share of the half
## width, and of the height.
const WALL: PackedVector2Array = [Vector2(1.0, 0.42), Vector2(0.86, 0.74), Vector2(0.5, 0.96)]

@export var way: Curve3D:
	set(value):
		way = value
		queue_rebuild()
## Between the walls: metres along the way, and how wide it is there. In between
## it changes evenly.
@export var widths: PackedVector2Array = [Vector2(0.0, 8.0)]:
	set(value):
		widths = value
		queue_rebuild()
@export_range(2.0, 20.0, 0.1, "suffix:m") var height: float = 6.8:
	set(value):
		height = value
		queue_rebuild()
## How far the floor curves up at the walls.
@export_range(0.0, 5.0, 0.1, "suffix:m") var rise: float = 2.2:
	set(value):
		rise = value
		queue_rebuild()
## The floor is flat at both ends, to join flat floors, and curves up from there
## over this distance.
@export_range(0.0, 20.0, 0.1, "suffix:m") var flat_ends: float = 5.0:
	set(value):
		flat_ends = value
		queue_rebuild()
## How thick the rock is around it.
@export_range(0.2, 10.0, 0.1, "suffix:m") var thickness: float = 1.0:
	set(value):
		thickness = value
		queue_rebuild()
@export var rock_material: Material = preload("res://materials/stages/cave_rock.tres"):
	set(value):
		rock_material = value
		queue_rebuild()


## The width after `distance` metres, from a list like `widths`.
static func width_at(list: PackedVector2Array, distance: float) -> float:
	for i in range(1, list.size()):
		if distance < list[i].x:
			return lerpf(list[i - 1].y, list[i].y, clampf(inverse_lerp(list[i - 1].x, list[i].x, distance), 0.0, 1.0))
	return list[-1].y


## Level, at point `index` of the curve, looking along it.
static func pose_at(curve: Curve3D, index: int) -> Transform3D:
	var ahead: Vector3 = curve.get_point_position(mini(index + 1, curve.point_count - 1)) - curve.get_point_position(maxi(index - 1, 0))
	return Transform3D(Basis.looking_at(ahead * Vector3(1.0, 0.0, 1.0)), curve.get_point_position(index))


func _build() -> void:
	if way == null or way.point_count < 2:
		return
	var floor_surface_tool := SurfaceTool.new()
	var rock := SurfaceTool.new()
	floor_surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	rock.set_smooth_group(-1)  # flat faces
	var length: float = 0.0
	for i in way.point_count:
		length += way.get_point_position(i).distance_to(way.get_point_position(maxi(i - 1, 0)))
	var distance: float = 0.0
	var near: PackedVector3Array = _outline(0, 0.0, length)
	var near_outside: PackedVector3Array = _outside(0, near)
	_add_end(rock, near, near_outside, false)
	for i in range(1, way.point_count):
		var next: float = distance + way.get_point_position(i).distance_to(way.get_point_position(i - 1))
		var far: PackedVector3Array = _outline(i, next, length)
		var far_outside: PackedVector3Array = _outside(i, far)
		for k in near.size():
			var after: int = (k + 1) % near.size()
			if k < FLOOR_STRIPS:
				_add_floor_quad(floor_surface_tool, [near[k], far[k], far[after], near[after]], k, distance, next)
			else:
				_add_quad(rock, near[k], far[k], far[after], near[after])
			_add_quad(rock, near_outside[after], far_outside[after], far_outside[k], near_outside[k])
		near = far
		near_outside = far_outside
		distance = next
	_add_end(rock, near, near_outside, true)
	_add_surface(floor_surface_tool, _material())
	_add_surface(rock, rock_material)


## The inside at a point of the way, all around: the floor from left to right,
## then up the right wall, over the roof and down the left one.
func _outline(index: int, distance: float, length: float) -> PackedVector3Array:
	var pose: Transform3D = pose_at(way, index)
	var half: float = width_at(widths, distance) * 0.5
	var curved: float = 1.0 if flat_ends <= 0.0 else smoothstep(0.0, flat_ends, minf(distance, length - distance))
	var points := PackedVector3Array()
	for i in FLOOR_STRIPS + 1:
		var side: float = 2.0 * i / FLOOR_STRIPS - 1.0
		points.append(pose * Vector3(side * half, rise * curved * absf(side) ** 3.0, 0.0))
	for point: Vector2 in WALL:
		points.append(pose * Vector3(point.x * half, point.y * height, 0.0))
	for i in range(WALL.size() - 1, -1, -1):
		points.append(pose * Vector3(-WALL[i].x * half, WALL[i].y * height, 0.0))
	return points


func _outside(index: int, inside: PackedVector3Array) -> PackedVector3Array:
	var middle: Vector3 = way.get_point_position(index) + Vector3.UP * height * 0.45
	var points := PackedVector3Array()
	for point: Vector3 in inside:
		points.append(point + (point - middle).normalized() * thickness)
	return points


## The ring of rock around the opening.
func _add_end(surface: SurfaceTool, inside: PackedVector3Array, outside: PackedVector3Array, is_far: bool) -> void:
	for k in inside.size():
		var after: int = (k + 1) % inside.size()
		if is_far:
			_add_quad(surface, outside[after], inside[after], inside[k], outside[k])
		else:
			_add_quad(surface, outside[k], inside[k], inside[after], outside[after])


func _add_floor_quad(surface: SurfaceTool, corners: Array[Vector3], strip: int, near: float, far: float) -> void:
	surface.set_smooth_group(0)
	var near_width: float = corners[0].distance_to(corners[3]) * FLOOR_STRIPS
	var far_width: float = corners[1].distance_to(corners[2]) * FLOOR_STRIPS
	for corner: int in [0, 1, 2, 0, 2, 3]:
		var is_far: bool = corner == 1 or corner == 2
		var side: float = 2.0 * (strip + int(corner >= 2)) / FLOOR_STRIPS - 1.0
		surface.set_uv(Vector2(side * (far_width if is_far else near_width) * 0.5, far if is_far else near))
		surface.set_uv2(Vector2(side, 1.0))
		surface.add_vertex(corners[corner])


## Corners in clockwise order seen from the front.
func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for corner: Vector3 in [a, b, c, a, c, d]:
		surface.add_vertex(corner)


func _add_surface(surface: SurfaceTool, material: Material) -> void:
	surface.generate_normals()
	surface.set_material(material)
	var mesh: ArrayMesh = surface.commit()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(mesh.get_faces())
	shape.backface_collision = true
	_add_shape_and_mesh(shape, mesh, Transform3D.IDENTITY).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _default_material() -> Material:
	return preload("res://materials/stages/tunnel_track.tres")
