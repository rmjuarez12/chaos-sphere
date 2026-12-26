@tool
class_name HollowLog
extends StagePiece
## Giant fallen trunk to roll through, broken open along the top, so that the
## camera can see inside. Its round floor leads the ball back to the middle.
## Origin: middle of the start edge, on its floor. It runs toward -Z.

const STAVES: int = 16

@export_range(1.0, 100.0, 0.1, "suffix:m") var length: float = 20.0:
	set(value):
		length = value
		queue_rebuild()
## Of the hollow inside.
@export_range(1.0, 20.0, 0.1, "suffix:m") var radius: float = 3.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(0.1, 3.0, 0.05, "suffix:m") var thickness: float = 0.45:
	set(value):
		thickness = value
		queue_rebuild()
## How wide it's broken open at the top.
@export_range(0.0, 270.0, 1.0, "suffix:°") var open_degrees: float = 130.0:
	set(value):
		open_degrees = value
		queue_rebuild()
@export var bark_material: Material = preload("res://materials/stages/log_bark.tres"):
	set(value):
		bark_material = value
		queue_rebuild()


func _build() -> void:
	var half: float = PI - deg_to_rad(open_degrees) * 0.5
	var middle := Vector3(0.0, radius, 0.0)
	var outside: float = radius + thickness
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stave: int in STAVES:
		var from: float = lerpf(-half, half, float(stave) / STAVES)
		var to: float = lerpf(-half, half, float(stave + 1) / STAVES)
		var a := Vector3(sin(from), -cos(from), 0.0)
		var b := Vector3(sin(to), -cos(to), 0.0)
		var points := PackedVector3Array()
		for z: float in [0.0, -length]:
			for point: Vector3 in [a * radius, b * radius, a * outside, b * outside]:
				points.append(middle + point + Vector3(0.0, 0.0, z))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var collision := CollisionShape3D.new()
		collision.shape = shape
		_add_generated(collision)
		_add_side(wood, middle, a * radius, b * radius, from * radius, to * radius, -1.0)
		_add_side(bark, middle, a * outside, b * outside, from * outside, to * outside, 1.0)
		# The sawn ends.
		for z: float in [0.0, -length]:
			var way: float = 1.0 if z == 0.0 else -1.0
			_add_quad(wood, [middle + a * radius, middle + b * radius, middle + b * outside, middle + a * outside], z, Vector3.BACK * way)
	# The two edges along the top.
	for side: float in [-1.0, 1.0]:
		var out := Vector3(sin(half) * side, -cos(half), 0.0)
		_add_strip(wood, middle + out * radius, middle + out * outside, Vector3(cos(half) * side, sin(half), 0.0))
	var mesh := ArrayMesh.new()
	wood.set_material(_material())
	wood.commit(mesh)
	bark.set_material(bark_material)
	bark.commit(mesh)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	_add_generated(instance)


func _add_side(surface: SurfaceTool, middle: Vector3, a: Vector3, b: Vector3, u_a: float, u_b: float, out: float) -> void:
	var corners: Array[Vector3] = [a, b, b + Vector3(0.0, 0.0, -length), a, b + Vector3(0.0, 0.0, -length), a + Vector3(0.0, 0.0, -length)]
	var uvs: Array[Vector2] = [Vector2(u_a, 0.0), Vector2(u_b, 0.0), Vector2(u_b, length), Vector2(u_a, 0.0), Vector2(u_b, length), Vector2(u_a, length)]
	var order: Array[int] = _facing(corners[0], corners[1], corners[2], a * out)
	for i: int in order:
		surface.set_normal(Vector3(corners[i].x, corners[i].y, 0.0).normalized() * out)
		surface.set_uv(uvs[i])
		surface.add_vertex(middle + corners[i])


func _add_quad(surface: SurfaceTool, ring: Array[Vector3], z: float, normal: Vector3) -> void:
	var corners: Array[Vector3] = [ring[0], ring[1], ring[2], ring[0], ring[2], ring[3]]
	for i: int in _facing(corners[0], corners[1], corners[2], normal):
		surface.set_normal(normal)
		surface.set_uv(Vector2(corners[i].x, corners[i].y))
		surface.add_vertex(corners[i] + Vector3(0.0, 0.0, z))


func _add_strip(surface: SurfaceTool, a: Vector3, b: Vector3, normal: Vector3) -> void:
	var far := Vector3(0.0, 0.0, -length)
	var corners: Array[Vector3] = [a, b, b + far, a, b + far, a + far]
	for i: int in _facing(corners[0], corners[1], corners[2], normal):
		surface.set_normal(normal)
		surface.set_uv(Vector2(corners[i].x, -corners[i].z))
		surface.add_vertex(corners[i])


## Order of the corners of two triangles that makes them face along `normal`
## (Godot's front faces wind clockwise).
func _facing(a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> Array[int]:
	if (b - a).cross(c - a).dot(normal) > 0.0:
		return [0, 2, 1, 3, 5, 4]
	return [0, 1, 2, 3, 4, 5]


func _default_material() -> Material:
	return preload("res://materials/stages/log_wood.tres")
