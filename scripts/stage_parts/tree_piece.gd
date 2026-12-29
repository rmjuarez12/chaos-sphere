@tool
class_name TreePiece
extends TribePiece
## Base for the treehouse village. A treehouse has many small bits: they're drawn
## as one mesh per material, and only the big ones get a shape of their own.

const CANES: Material = preload("res://materials/stages/tribe_canes.tres")
const THATCH: Material = preload("res://materials/stages/tribe_thatch.tres")
const PLANKS: Material = preload("res://materials/stages/tribe_planks.tres")
const POST: Material = preload("res://materials/stages/tribe_wood.tres")
const ROPE: Material = preload("res://materials/stages/rope.tres")

var _surfaces: Dictionary[Material, SurfaceTool] = {}


## Put the parts into these, then call _finish_drawing().
func _draw_box(size: Vector3, at: Transform3D, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	MeshBuilder.append(_surface(material), mesh, at)


func _draw_cone(from: Vector3, to: Vector3, bottom: float, top: float, material: Material, sides: int = 6) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = from.distance_to(to)
	mesh.radial_segments = sides
	mesh.rings = 0
	MeshBuilder.append(_surface(material), mesh, _between(from, to))
	return mesh


## The same, but the ball can't go through it.
func _draw_solid_cone(from: Vector3, to: Vector3, bottom: float, top: float, material: Material, sides: int = 6) -> void:
	_add_shape(MeshBuilder.create_convex_shape(_draw_cone(from, to, bottom, top, material, sides)), _between(from, to))


## A lamp on a cord, with its light in a cage of canes. Hangs down from `at`.
func _draw_lantern(at: Vector3, cord: float, size: float, paint: Material) -> void:
	draw_lantern(_surface(ROPE), _surface(paint), _surface(EYE), at, cord, size)


static func draw_lantern(rope: SurfaceTool, cap: SurfaceTool, light: SurfaceTool, at: Vector3, cord: float, size: float) -> void:
	var top: Vector3 = at + Vector3.DOWN * cord
	for part: Array in [[rope, 0.0, -cord, 0.03, 0.03], [cap, -cord, -cord - size * 0.35, size * 0.08, size * 0.62],
			[light, -cord - size * 0.35, -cord - size * 0.8, size * 0.38, size * 0.5], [light, -cord - size * 0.8, -cord - size * 1.25, size * 0.5, size * 0.34],
			[cap, -cord - size * 1.25, -cord - size * 1.42, size * 0.42, size * 0.25]]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = part[3]
		mesh.bottom_radius = part[4]
		mesh.height = part[1] - part[2]
		mesh.radial_segments = 6
		mesh.rings = 0
		MeshBuilder.append(part[0], mesh, Transform3D(Basis.IDENTITY, Vector3(top.x, at.y + (part[1] + part[2]) * 0.5, top.z)))


func _finish_drawing() -> void:
	var mesh := ArrayMesh.new()
	for material: Material in _surfaces:
		_surfaces[material].set_material(material)
		_surfaces[material].commit(mesh)
	_surfaces.clear()
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	_add_generated(instance)


func _add_shape(shape: Shape3D, at: Transform3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = at
	_add_generated(collision)


func _add_solid_box(size: Vector3, at: Transform3D) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_add_shape(shape, at)


func _surface(material: Material) -> SurfaceTool:
	if not _surfaces.has(material):
		_surfaces[material] = SurfaceTool.new()
		_surfaces[material].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _surfaces[material]


static func _between(from: Vector3, to: Vector3) -> Transform3D:
	var up: Vector3 = (to - from).normalized()
	var turn := Basis.IDENTITY
	if up.is_equal_approx(Vector3.DOWN):
		turn = Basis(Vector3.RIGHT, PI)
	elif not up.is_equal_approx(Vector3.UP):
		turn = Basis(Quaternion(Vector3.UP, up))
	return Transform3D(turn, (from + to) * 0.5)
