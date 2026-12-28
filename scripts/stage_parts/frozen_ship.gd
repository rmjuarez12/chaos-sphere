@tool
class_name FrozenShip
extends CampPiece
## Half of the expedition's ship, which the ice has crushed and broken in two:
## the bow with two masts, or the stern with the cabin. It lies on its side, so
## nobody can stay on its deck.
## Origin: where it broke off, in the middle of the deck. It runs toward +X.

enum Half { BOW, STERN }

const SAIL: Shader = preload("res://materials/torn_sail.gdshader")
const WINDOW: Material = preload("res://materials/stages/camp_window.tres")
## From the break to the end: how far, half the width, and how much higher the
## deck is there.
const BOW: Array[Vector3] = [Vector3(0.0, 6.0, 0.0), Vector3(8.0, 6.0, 0.0), Vector3(16.0, 5.2, 0.5), Vector3(22.0, 3.3, 1.3), Vector3(27.0, 0.4, 2.4)]
const STERN: Array[Vector3] = [Vector3(0.0, 6.0, 0.0), Vector3(9.0, 5.8, 0.1), Vector3(14.0, 5.3, 0.6), Vector3(19.0, 4.6, 1.4)]
const BULWARK: float = 1.2

@export var half := Half.BOW:
	set(value):
		half = value
		queue_rebuild()
## From the deck down to the keel.
@export_range(2.0, 40.0, 0.5, "suffix:m") var depth: float = 13.0:
	set(value):
		depth = value
		queue_rebuild()
## How far it leans over: positive = its -Z side is lower.
@export_range(-60.0, 60.0, 1.0, "suffix:°") var lean_degrees: float = 30.0:
	set(value):
		lean_degrees = value
		queue_rebuild()
## How far its end sticks up.
@export_range(-30.0, 30.0, 0.5, "suffix:°") var rise_degrees: float = 0.0:
	set(value):
		rise_degrees = value
		queue_rebuild()


func _build() -> void:
	var line: Array[Vector3] = BOW if half == Half.BOW else STERN
	for i: int in line.size() - 1:
		_segment(line[i], line[i + 1], 0.0, depth, i == 0, i == line.size() - 2)
		_bulwark(line[i], line[i + 1])
	_break_planks()
	if half == Half.BOW:
		_segment(BOW[2] + Vector3.RIGHT * 3.0 + Vector3(0.0, -0.95, 0.4), BOW[3], 1.7, 0.0, true, false)
		_segment(BOW[3], BOW[4], 1.7, 0.0, false, true)
		_cone_between(Vector3(23.0, 3.0, 0.0), Vector3(35.0, 8.4, 0.0), 0.34, 0.16, DARK_WOOD, 8)
		_mast(6.0, 22.0, 11.0, 0.0)
		_mast(15.5, 17.0, 8.6, 1.7)
	else:
		_mast(6.0, 19.0, 10.0, 0.8)
		_cabin()
	var pose := Transform3D(Basis(Vector3.BACK, deg_to_rad(rise_degrees)) * Basis(Vector3.RIGHT, -deg_to_rad(lean_degrees)))
	for part: Node in _generated_nodes:
		(part as Node3D).transform = pose * (part as Node3D).transform


## A slice of the hull between two of the points above.
func _segment(from: Vector3, to: Vector3, above: float, below: float, is_open: bool, is_last: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var start: PackedVector3Array = _ring(from, above, below)
	var end: PackedVector3Array = _ring(to, above, below)
	var points: PackedVector3Array = start + end
	for i: int in start.size():
		var next: int = (i + 1) % start.size()
		var is_deck: bool = i == start.size() - 1
		_quad(surface, [start[i], end[i], end[next], start[next]], is_deck)
	if is_open:
		_cap(surface, start, from, below > 0.0)
	if is_last:
		var back: PackedVector3Array = end.duplicate()
		back.reverse()
		_cap(surface, back, to, false)
	surface.generate_normals()
	surface.set_material(_material())
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)


## Around the hull: down the one side, up the other. The last edge is the deck.
func _ring(at: Vector3, above: float, below: float) -> PackedVector3Array:
	var ring: PackedVector3Array = [Vector3(at.x, at.z + above, -at.y)]
	if below > 0.0:
		ring.append_array([Vector3(at.x, at.z - below * 0.5, -at.y * 0.92), Vector3(at.x, -below, -at.y * 0.35),
			Vector3(at.x, -below, at.y * 0.35), Vector3(at.x, at.z - below * 0.5, at.y * 0.92)])
	else:
		ring.append_array([Vector3(at.x, at.z - 0.3, -at.y), Vector3(at.x, at.z - 0.3, at.y)])
	ring.append(Vector3(at.x, at.z + above, at.y))
	return ring


func _quad(surface: SurfaceTool, corners: Array, is_deck: bool) -> void:
	for index: int in [0, 1, 2, 0, 2, 3]:
		var point: Vector3 = corners[index]
		# The planks of the deck run along the ship, too.
		surface.set_uv(Vector2(point.x, point.z + 40.0 if is_deck else -point.y))
		surface.set_uv2(Vector2.ZERO)
		surface.add_vertex(point)


func _cap(surface: SurfaceTool, ring: PackedVector3Array, at: Vector3, is_break: bool) -> void:
	var middle := Vector3(at.x, (ring[0].y + ring[2].y) * 0.5, 0.0)
	for i: int in ring.size():
		for point: Vector3 in [middle, ring[i], ring[(i + 1) % ring.size()]]:
			surface.set_uv(Vector2(point.z, -point.y))
			surface.set_uv2(Vector2(1.0 if is_break else 0.0, 0.0 if point == middle else 1.0))
			surface.add_vertex(point)


## Along the upper side only: the lower one was torn off.
func _bulwark(from: Vector3, to: Vector3) -> void:
	var side: float = signf(lean_degrees) if lean_degrees != 0.0 else 1.0
	var a := Vector3(from.x, from.z, (from.y - 0.2) * side)
	var b := Vector3(to.x, to.z, (to.y - 0.2) * side)
	var along: Vector3 = (b - a).normalized()
	var across: Vector3 = along.cross(Vector3.UP).normalized()
	var turn := Basis(along, across.cross(along), across)
	_box(Vector3(a.distance_to(b) + 0.1, BULWARK, 0.3), (a + b) * 0.5 + Vector3.UP * BULWARK * 0.5, DARK_WOOD, turn)


## Splintered ends of planks all around the break.
func _break_planks() -> void:
	var rows: int = int(depth * 0.55 / 0.8)
	for side: float in [-1.0, 1.0]:
		for row: int in rows:
			var long: float = 0.6 + 1.3 * absf(sin(row * 2.4 + side + half * 2.0))
			_box(Vector3(long + 0.6, 0.62, 0.36), Vector3(0.6 - (long + 0.6) * 0.5, -0.4 - row * 0.8, side * (5.9 - row * 0.05)),
				WOOD if row % 2 == 0 else DARK_WOOD, Basis(Vector3.UP, side * 0.05))
	for i: int in 7:
		var long: float = 0.5 + 1.2 * absf(sin(i * 1.9 + half))
		_box(Vector3(long + 0.6, 0.3, 1.1), Vector3(0.6 - (long + 0.6) * 0.5, -0.1, -4.5 + i * 1.5), DARK_WOOD if i % 2 == 0 else WOOD)


func _mast(at: float, tall: float, wide: float, foot: float) -> void:
	_cone(0.5, 0.26, foot - 1.0, foot + tall, DARK_WOOD, Vector3.RIGHT * at, 10)
	var top: float = foot + tall
	# The crow's nest.
	_cone(0.75, 1.15, top - 2.6, top - 1.6, WOOD, Vector3.RIGHT * at, 12)
	var upper: float = top - 3.6
	var tall_sail: float = (tall - 5.5) * 0.5
	_yard(Vector3(at, upper, 0.0), wide * 0.72)
	_yard(Vector3(at, upper - tall_sail, 0.0), wide)
	_sail(Vector3(at, upper, 0.0), Vector2(wide * 0.66, tall_sail - 0.3), 0.15, at)
	_sail(Vector3(at, upper - tall_sail, 0.0), Vector2(wide * 0.92, tall_sail), 0.4, at + 1.7)
	for side: float in [-1.0, 1.0]:
		for way: float in [-3.4, 3.4]:
			_cone_between(Vector3(maxf(at + way, 0.6), foot, side * 4.4), Vector3(at, top - 2.7, 0.0), 0.06, 0.06, DARK_WOOD, 6)


func _yard(at: Vector3, wide: float) -> void:
	_cone_between(at + Vector3(0.45, 0.0, -wide * 0.5), at + Vector3(0.45, 0.0, wide * 0.5), 0.2, 0.2, DARK_WOOD, 8)
	# Snow has settled on it.
	_cone_between(at + Vector3(0.45, 0.16, -wide * 0.46), at + Vector3(0.45, 0.16, wide * 0.46), 0.19, 0.19, SNOW, 8)


## It hangs from a yard and is full of wind that blew long ago.
func _sail(at: Vector3, size: Vector2, torn: float, seed_value: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = SAIL
	material.set_shader_parameter(&"size", size)
	material.set_shader_parameter(&"torn", torn)
	material.set_shader_parameter(&"seed", seed_value)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS: int = 10
	for row: int in STEPS + 1:
		for column: int in STEPS + 1:
			var share := Vector2(float(column) / STEPS, float(row) / STEPS)
			surface.set_uv(share)
			surface.add_vertex(at + Vector3(0.6 + sin(share.y * PI) * 1.1 * (0.5 + 0.5 * sin(share.x * PI)), -0.15 - share.y * size.y, (share.x - 0.5) * size.x))
	for row: int in STEPS:
		for column: int in STEPS:
			var corner: int = row * (STEPS + 1) + column
			for index: int in [0, 1, STEPS + 1, 1, STEPS + 2, STEPS + 1]:
				surface.add_index(corner + index)
	surface.generate_normals()
	surface.set_material(material)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, size.y * (1.0 - torn * 0.6), size.x)
	_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)
	(_generated_nodes[-2] as Node3D).position = at + Vector3(1.0, -0.15 - shape.size.y * 0.5, 0.0)


func _cabin() -> void:
	var size := Vector3(7.0, 3.6, 8.6)
	var at := Vector3(15.2, 2.2, 0.0)
	_box(size, at, WOOD)
	_box(Vector3(size.x + 0.6, 0.5, size.z + 0.6), at + Vector3.UP * (size.y * 0.5 + 0.25), SNOW)
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		for i: int in 3:
			_box(Vector3(1.3, 1.3, 0.06), at + Vector3((i - 1) * 2.1, 0.5, side * size.z * 0.5), WINDOW, turn)
	for i: int in 3:
		_box(Vector3(1.6, 1.5, 0.06), at + Vector3(size.x * 0.5, 0.5, (i - 1) * 2.5), WINDOW, Basis(Vector3.UP, PI * 0.5))


func _default_material() -> Material:
	return preload("res://materials/stages/ship_hull.tres")
