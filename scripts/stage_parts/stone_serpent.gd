@tool
class_name StoneSerpent
extends TribePiece
## Long serpent carved out of a wall: half of its body is inside. It follows a line of
## points, with its head at the first one, looking the way the line comes from.
## Origin: wherever the points count from.

const CORNERS: int = 12

@export var points: PackedVector3Array = [Vector3.ZERO, Vector3(-4.0, 0.8, 0.0), Vector3(-8.0, -0.8, 0.0), Vector3(-12.0, 0.0, 0.0)]:
	set(value):
		points = value
		queue_rebuild()
@export_range(0.1, 5.0, 0.05, "suffix:m") var thickness: float = 0.8:
	set(value):
		thickness = value
		queue_rebuild()
@export var has_head: bool = true:
	set(value):
		has_head = value
		queue_rebuild()
@export var skin_material: Material = preload("res://materials/stages/tribe_serpent.tres")


func _build() -> void:
	if points.size() < 2:
		return
	var surface: SurfaceTool = build_tube(points, thickness)
	surface.set_material(skin_material)
	_add_shape_and_mesh(MeshBuilder.create_trimesh_shape([surface]), surface.commit(), Transform3D.IDENTITY)
	if has_head:
		var ahead: Vector3 = (points[0] - points[1]).normalized()
		_build_head(points[0], Basis.looking_at(-ahead, Vector3.UP), thickness / 0.8)


## Looks toward its own +Z.
func _build_head(at: Vector3, turn: Basis, s: float) -> void:
	_part(at, turn, Vector3(2.0, 1.5, 2.6) * s, Vector3(0.0, 0.1, 0.6) * s, STONE)
	_part(at, turn, Vector3(1.6, 0.9, 1.4) * s, Vector3(0.0, 0.05, 2.3) * s, STONE)
	_part(at, turn, Vector3(1.7, 0.3, 3.0) * s, Vector3(0.0, -0.72, 1.3) * s, FADED_RED)
	_part(at, turn, Vector3(0.9, 0.35, 1.6) * s, Vector3(0.0, 0.95, 0.9) * s, GOLD)
	for side: float in [-1.0, 1.0]:
		_part(at, turn, Vector3(0.24, 0.55, 0.7) * s, Vector3(side * 0.95, 0.4, 1.2) * s, EYE)
		_part(at, turn, Vector3(0.28, 0.5, 0.2) * s, Vector3(side * 0.97, 0.4, 1.3) * s, DARK)
	for feather: int in 5:
		var fan: float = (feather - 2) * 0.5
		_part(at, turn * Basis(Vector3.FORWARD, fan), Vector3(0.6, 2.0, 0.3) * s, Vector3(0.0, 1.5, -0.5 - (feather % 2) * 0.08) * s, PAINTS[feather % 3])


func _part(at: Vector3, turn: Basis, size: Vector3, place: Vector3, material: Material) -> void:
	_box(size, at + turn * place, material, turn)


## Round body along these points, thinner toward the end.
static func build_tube(places: PackedVector3Array, radius: float, tail: float = 6.0) -> SurfaceTool:
	var line := Curve3D.new()
	line.bake_interval = 0.3
	for i: int in places.size():
		var before: Vector3 = places[maxi(i - 1, 0)]
		var after: Vector3 = places[mini(i + 1, places.size() - 1)]
		line.add_point(places[i], (before - after) / 6.0, (after - before) / 6.0)
	var total: float = line.get_baked_length()
	var rings: int = maxi(4, roundi(total / (radius * 0.8)))
	var circles: Array[PackedVector3Array] = []
	var middles := PackedVector3Array()
	for ring: int in rings + 1:
		var along: float = total * ring / rings
		var middle: Vector3 = line.sample_baked(along)
		var ahead: Vector3 = (line.sample_baked(minf(along + 0.3, total)) - line.sample_baked(maxf(along - 0.3, 0.0))).normalized()
		var side: Vector3 = ahead.cross(Vector3.UP if absf(ahead.y) < 0.95 else Vector3.BACK).normalized()
		var circle := PackedVector3Array()
		for corner: int in CORNERS + 1:
			var turn: float = TAU * corner / CORNERS
			circle.append((side * sin(turn) - side.cross(ahead) * cos(turn)) * radius * clampf((total - along) / tail, 0.05, 1.0))
		circles.append(circle)
		middles.append(middle)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in rings:
		for corner: int in CORNERS:
			for at: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)] as Array[Vector2i]:
				var out: Vector3 = circles[ring + at.x][corner + at.y]
				surface.set_normal(out.normalized())
				surface.set_uv(Vector2(float(corner + at.y) / CORNERS, total * (ring + at.x) / rings * 1.6 / radius))
				surface.add_vertex(middles[ring + at.x] + out)
	return surface
