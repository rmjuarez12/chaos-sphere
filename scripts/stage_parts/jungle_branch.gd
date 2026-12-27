@tool
class_name JungleBranch
extends StagePiece
## Thick branch, to hold up whatever is on it or hangs from it.
## Origin: middle of where it leaves the trunk. It runs toward -Z and gets thinner.

const CORNERS: int = 14
const RINGS: int = 6

@export_range(0.5, 60.0, 0.1, "suffix:m") var length: float = 10.0:
	set(value):
		length = value
		queue_rebuild()
@export_range(0.05, 5.0, 0.05, "suffix:m") var radius: float = 0.8:
	set(value):
		radius = value
		queue_rebuild()
@export_range(0.05, 5.0, 0.05, "suffix:m") var end_radius: float = 0.45:
	set(value):
		end_radius = value
		queue_rebuild()


func _build() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := PackedVector3Array()
	for ring: int in RINGS:
		for corner: int in CORNERS:
			for at: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				_add_corner(surface, ring + at.x, corner + at.y)
	for corner: int in CORNERS:
		corners.append(_point(0, corner))
		corners.append(_point(RINGS, corner))
		# The end.
		surface.set_normal(Vector3.FORWARD)
		for point: Vector3 in [_point(RINGS, corner), _point(RINGS, corner + 1), Vector3.FORWARD * length]:
			surface.set_uv(Vector2(point.x, point.y))
			surface.add_vertex(point)
	surface.set_material(_material())
	var shape := ConvexPolygonShape3D.new()
	shape.points = corners
	_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)


func _add_corner(surface: SurfaceTool, ring: int, corner: int) -> void:
	var angle: float = TAU * corner / CORNERS
	surface.set_normal(Vector3(cos(angle), sin(angle), 0.0))
	surface.set_uv(Vector2(angle * radius, length * ring / RINGS))
	surface.add_vertex(_point(ring, corner))


func _point(ring: int, corner: int) -> Vector3:
	var along: float = float(ring) / RINGS
	var angle: float = TAU * corner / CORNERS
	return Vector3(cos(angle), sin(angle), 0.0) * lerpf(radius, end_radius, along) + Vector3.FORWARD * length * along


func _default_material() -> Material:
	return preload("res://materials/stages/log_bark.tres")
