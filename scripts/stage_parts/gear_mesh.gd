class_name GearMesh
extends RefCounted
## Makes the mesh of a cogwheel: a ring with teeth, spokes and a hub.

## Along one tooth: how far round it (0 to 1), and whether it's out at the tip.
const TOOTH: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.34, 1.0), Vector2(0.66, 1.0), Vector2(0.8, 0.0)]


## Its middle is the origin and it turns around Z. `radius` goes to the tips; `hole` is
## the radius of the hole, if it should have another one than usual.
static func create(radius: float, thickness: float, teeth: int, spokes: int, material: Material, hole: float = 0.0) -> ArrayMesh:
	var tooth_height: float = minf(TAU * radius / teeth * 0.42, (radius - hole) * 0.25 if hole == 0.0 else (radius - hole) * 0.5)
	var foot: float = radius - tooth_height
	var inside: float = hole if hole > 0.0 else foot * (0.72 if spokes > 0 else 0.0)
	var half: float = thickness * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var steps: int = teeth * TOOTH.size()
	for i: int in steps:
		var ends: Array[Vector3] = []
		var out: Array[float] = []
		for step: int in [i, i + 1]:
			var point: Vector2 = TOOTH[step % TOOTH.size()]
			var turn: float = TAU * (floorf(float(step) / TOOTH.size()) + point.x) / teeth
			ends.append(Vector3(sin(turn), cos(turn), 0.0))
			out.append(lerpf(foot, radius, point.y))
		var back := Vector3(0.0, 0.0, -half)
		var front := Vector3(0.0, 0.0, half)
		var a: Vector3 = ends[0] * out[0]
		var b: Vector3 = ends[1] * out[1]
		var c: Vector3 = ends[0] * inside
		var d: Vector3 = ends[1] * inside
		_add_quad(surface, c + front, a + front, b + front, d + front)
		_add_quad(surface, d + back, b + back, a + back, c + back)
		_add_quad(surface, a + front, a + back, b + back, b + front)
		if inside > 0.0:
			_add_quad(surface, d + front, d + back, c + back, c + front)
	for i: int in spokes:
		var basis := Basis(Vector3.BACK, TAU * i / spokes)
		_add_box(surface, basis, Vector3(-radius * 0.075, 0.0, -half * 0.6), Vector3(radius * 0.075, inside * 1.03, half * 0.6))
	surface.generate_normals()
	surface.set_material(material)
	return surface.commit()


## Corners clockwise, seen from outside.
static func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point: Vector3 in [a, b, c, a, c, d]:
		surface.add_vertex(point)


static func _add_box(surface: SurfaceTool, basis: Basis, from: Vector3, to: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = to - from
	var arrays: Array = MeshBuilder.get_arrays(box)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
		surface.add_vertex(basis * (points[index] + (from + to) * 0.5))
