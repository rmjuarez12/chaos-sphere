class_name ChessShape
extends RefCounted
## What the giant chess pieces look like and where they are solid, for those that move
## (ChessPiece), those that just stand around (ChessStatue) and those that were
## taken (BrokenChessPiece).
## They stand on the origin. A knight looks toward +Z.

enum Kind { PAWN, ROOK, KNIGHT, BISHOP, QUEEN, KING }

const BLACK: Material = preload("res://materials/stages/chess_black.tres")
const WHITE: Material = preload("res://materials/stages/chess_white.tres")
const GOLD: Material = preload("res://materials/stages/fortress_gold.tres")
const GLOW: Material = preload("res://materials/stages/fortress_glow.tres")

## Of the foot, the widest part of each of them.
const RADIUS: float = 1.45
const BODY_RADIUS: float = 0.95
const HEIGHTS: Array[float] = [3.4, 4.5, 4.7, 5.3, 6.1, 7.0]
const SIDES: int = 18
## Where each kind breaks, roughly: in its thinnest part.
const BREAKS: Array[float] = [1.45, 2.0, 2.3, 2.1, 2.3, 2.5]
const INSIDE: Material = preload("res://materials/stages/chess_white_inside.tres")
const DARK: Material = preload("res://materials/stages/fortress_iron.tres")

static var _meshes: Dictionary[String, ArrayMesh] = {}


static func get_height(kind: Kind) -> float:
	return HEIGHTS[kind]


## The same mesh for all of a kind and colour.
static func get_mesh(kind: Kind, is_white: bool) -> ArrayMesh:
	var id: String = "%d %s" % [kind, is_white]
	if not _meshes.has(id):
		var surfaces: Array[SurfaceTool] = _create_surfaces(kind)
		var mesh: ArrayMesh = null
		for i: int in 3:
			surfaces[i].set_material([WHITE if is_white else BLACK, GOLD, GLOW][i])
			mesh = surfaces[i].commit(mesh)
		_meshes[id] = mesh
	return _meshes[id]


## A white one broken in two: the corners (to make it solid) and the mesh of the lower
## part, then of the upper one, both where they were before. Its eyes have gone out.
static func create_halves(kind: Kind, number: int) -> Array[Array]:
	var random := RandomNumberGenerator.new()
	random.seed = number
	var teeth := PackedFloat32Array()
	for i: int in SIDES:
		teeth.append(BREAKS[kind] + random.randf_range(-0.28, 0.28) + 0.3 * sin(TAU * i / SIDES))
	var halves: Array[Array] = []
	var surfaces: Array[SurfaceTool] = _create_surfaces(kind)
	for side: float in [-1.0, 1.0]:
		var corners := PackedVector3Array()
		var mesh: ArrayMesh = null
		var rim: Array[Vector3] = []
		for i: int in 3:
			var arrays: Array = surfaces[i].commit_to_arrays()
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var part := SurfaceTool.new()
			part.begin(Mesh.PRIMITIVE_TRIANGLES)
			var is_empty: bool = true
			for corner: int in range(0, points.size(), 3):
				var kept: Array[Vector3] = []
				var facing: Array[Vector3] = []
				for k: int in 3:
					var a: Vector3 = points[corner + k]
					var b: Vector3 = points[corner + (k + 1) % 3]
					var over_a: float = (a.y - _get_break(teeth, a)) * side
					var over_b: float = (b.y - _get_break(teeth, b)) * side
					if over_a >= 0.0:
						kept.append(a)
						facing.append(normals[corner + k])
					if (over_a >= 0.0) != (over_b >= 0.0):
						var share: float = over_a / (over_a - over_b)
						kept.append(a.lerp(b, share))
						facing.append(normals[corner + k].lerp(normals[corner + (k + 1) % 3], share).normalized())
						if i == 0:
							rim.append(kept[-1])
				for k: int in range(1, kept.size() - 1):
					is_empty = false
					for at: int in [0, k, k + 1]:
						part.set_normal(facing[at])
						part.add_vertex(kept[at])
				corners.append_array(kept)
			if not is_empty:
				part.set_material([WHITE, GOLD, DARK][i])
				mesh = part.commit(mesh)
		# The broken face, a bit hollow in the lower part and bulging in the upper.
		rim.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.z, a.x) < atan2(b.z, b.x))
		var middle := Vector3.ZERO
		for point: Vector3 in rim:
			middle += point / rim.size()
		middle.y -= 0.25
		var face := SurfaceTool.new()
		face.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in rim.size():
			var a: Vector3 = rim[k]
			var b: Vector3 = rim[(k + 1) % rim.size()]
			var normal: Vector3 = (a - middle).cross(b - middle)
			if normal.length() < 0.0001:
				continue
			normal = normal.normalized() * -side * signf(normal.y)
			var is_up: bool = (b - middle).cross(a - middle).y > 0.0
			for point: Vector3 in ([middle, a, b] if is_up == (side < 0.0) else [middle, b, a]):
				face.set_normal(normal)
				face.add_vertex(point)
		face.set_material(INSIDE)
		halves.append([corners, face.commit(mesh)])
	return halves


## How high up the break is, on the side where a place is.
static func _get_break(teeth: PackedFloat32Array, place: Vector3) -> float:
	var at: float = fposmod(atan2(place.x, place.z) / TAU, 1.0) * SIDES
	return lerpf(teeth[int(at) % SIDES], teeth[(int(at) + 1) % SIDES], fmod(at, 1.0))


## Solid parts, as shapes with their places: the foot, and the rest.
static func create_collision(kind: Kind) -> Array[CollisionShape3D]:
	var shapes: Array[CollisionShape3D] = []
	for part: Vector3 in [Vector3(RADIUS, 0.0, 0.8), Vector3(BODY_RADIUS, 0.7, get_height(kind))]:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = part.x
		cylinder.height = part.z - part.y
		var shape := CollisionShape3D.new()
		shape.shape = cylinder
		shape.position.y = (part.y + part.z) * 0.5
		shapes.append(shape)
	return shapes


## The body, the gold and the light.
static func _create_surfaces(kind: Kind) -> Array[SurfaceTool]:
	var main := SurfaceTool.new()
	var gold := SurfaceTool.new()
	var glow := SurfaceTool.new()
	for surface: SurfaceTool in [main, gold, glow]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring(main, RADIUS, RADIUS, 0.0, 0.4)
	_ring(gold, 1.3, 1.15, 0.38, 0.75)
	match kind:
		Kind.PAWN:
			_ring(main, 1.0, 0.5, 0.7, 2.0)
			_ring(gold, 0.85, 0.85, 1.95, 2.15)
			_ball(main, 0.78, 2.68)
			_eyes(glow, 2.75, 0.7)
		Kind.ROOK:
			_ring(main, 1.05, 0.85, 0.7, 3.0)
			_ring(gold, 1.15, 1.25, 2.95, 3.25)
			_ring(main, 1.2, 1.2, 3.2, 3.95)
			for i: int in 6:
				var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0)
				_box(main, Vector3(0.62, 0.65, 0.42), out * 0.96 + Vector3.UP * 4.2, Basis(Vector3.UP, TAU * i / 6.0))
			_box(glow, Vector3(0.24, 0.8, 0.2), Vector3(0.0, 2.0, 0.9))
		Kind.KNIGHT:
			_ring(main, 1.05, 0.9, 0.7, 1.3)
			_ring(gold, 1.0, 1.0, 1.25, 1.45)
			_box(main, Vector3(1.0, 2.6, 1.3), Vector3(0.0, 2.5, -0.15), Basis(Vector3.RIGHT, 0.22))
			_box(main, Vector3(0.9, 0.95, 1.9), Vector3(0.0, 3.55, 0.62), Basis(Vector3.RIGHT, 0.38))
			_box(main, Vector3(0.72, 0.62, 0.6), Vector3(0.0, 3.12, 1.42), Basis(Vector3.RIGHT, 0.38))
			for i: int in 4:
				_box(gold, Vector3(0.24, 0.62, 0.5), Vector3(0.0, 4.15 - i * 0.62, -0.62 - i * 0.16), Basis(Vector3.RIGHT, 0.25 - i * 0.1))
			for side: float in [-1.0, 1.0]:
				_cone(main, 0.24, 0.02, Vector3(side * 0.28, 3.9, 0.1), Vector3(side * 0.34, 4.7, 0.05))
				_box(glow, Vector3(0.14, 0.2, 0.34), Vector3(side * 0.43, 3.78, 0.72), Basis(Vector3.RIGHT, 0.38))
		Kind.BISHOP:
			_ring(main, 1.0, 0.48, 0.7, 3.2)
			_ring(gold, 0.9, 0.9, 3.15, 3.4)
			_ring(main, 0.55, 0.85, 3.35, 3.95)
			_ring(main, 0.85, 0.08, 3.95, 5.1)
			_ball(gold, 0.2, 5.12)
			_box(glow, Vector3(0.16, 0.9, 0.3), Vector3(0.18, 4.25, 0.6), Basis(Vector3.BACK, -0.55))
		Kind.QUEEN:
			_ring(main, 1.05, 0.5, 0.7, 3.9)
			_ring(gold, 0.95, 0.95, 3.85, 4.1)
			_ring(main, 0.5, 1.05, 4.05, 5.1)
			for i: int in 8:
				var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 8.0)
				_cone(gold, 0.24, 0.02, out * 0.85 + Vector3.UP * 5.0, out * 1.12 + Vector3.UP * 5.8)
			_ball(main, 0.62, 5.2)
			_ball(glow, 0.24, 5.88)
			_eyes(glow, 4.75, 0.86)
		Kind.KING:
			_ring(main, 1.1, 0.6, 0.7, 4.2)
			_ring(gold, 1.05, 1.05, 4.15, 4.45)
			_ring(main, 0.65, 1.1, 4.4, 5.4)
			_ring(gold, 1.15, 1.15, 5.35, 5.6)
			_ring(main, 1.0, 0.25, 5.55, 6.0)
			_box(gold, Vector3(0.26, 1.1, 0.26), Vector3(0.0, 6.45, 0.0))
			_box(gold, Vector3(0.8, 0.26, 0.24), Vector3(0.0, 6.55, 0.0))
			_eyes(glow, 4.95, 0.92)
	return [main, gold, glow]


static func _eyes(surface: SurfaceTool, height: float, out: float) -> void:
	for side: float in [-1.0, 1.0]:
		_box(surface, Vector3(0.24, 0.13, 0.2), Vector3(side * 0.26, height, out), Basis(Vector3.BACK, side * 0.35))


static func _ring(surface: SurfaceTool, bottom: float, top: float, from: float, to: float) -> void:
	_cone(surface, bottom, top, Vector3.UP * from, Vector3.UP * to)


static func _cone(surface: SurfaceTool, bottom: float, top: float, from: Vector3, to: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = from.distance_to(to)
	mesh.radial_segments = SIDES
	mesh.rings = 0
	MeshBuilder.append(surface, mesh, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5))


static func _ball(surface: SurfaceTool, radius: float, height: float) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = SIDES
	mesh.rings = 9
	MeshBuilder.append(surface, mesh, Transform3D(Basis.IDENTITY, Vector3.UP * height))


static func _box(surface: SurfaceTool, size: Vector3, at: Vector3, turn := Basis.IDENTITY) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	MeshBuilder.append(surface, mesh, Transform3D(turn, at))
