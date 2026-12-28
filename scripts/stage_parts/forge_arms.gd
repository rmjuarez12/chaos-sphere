@tool
class_name ForgeArms
extends ForgePiece
## The smiths' work on a wall: a shield with two swords crossed behind it.
## Faces +Z. Origin: middle of the shield, on the wall.

## Of the swords, from tip to tip.
@export_range(0.5, 40.0, 0.1, "suffix:m") var height: float = 3.0:
	set(value):
		height = value
		queue_rebuild()


func _build() -> void:
	var s: float = height
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.BACK, side * 0.6)
		var out: float = 0.03 + 0.02 * (side + 1.0)
		_box(Vector3(0.12, 0.8, 0.03) * s, (turn * Vector3(0.0, 0.2, 0.0) + Vector3.BACK * out) * s, IRON, turn)
		_box(Vector3(0.085, 0.085, 0.028) * s, (turn * Vector3(0.0, 0.6, 0.0) + Vector3.BACK * out) * s, IRON, turn * Basis(Vector3.BACK, PI * 0.25))
		_box(Vector3(0.28, 0.06, 0.05) * s, (turn * Vector3(0.0, -0.36, 0.0) + Vector3.BACK * out) * s, BRONZE, turn)
		_box(Vector3(0.05, 0.17, 0.04) * s, (turn * Vector3(0.0, -0.46, 0.0) + Vector3.BACK * out) * s, DARK_WOOD, turn)
		_box(Vector3(0.08, 0.06, 0.055) * s, (turn * Vector3(0.0, -0.56, 0.0) + Vector3.BACK * out) * s, BRONZE, turn)
	# A shield with a flat top and a point at the bottom, and a hammer on it.
	_shield(0.29 * s, 0.0, 0.11 * s, BRONZE)
	_shield(0.245 * s, 0.0, 0.13 * s, RED)
	_box(Vector3(0.05, 0.27, 0.03) * s, Vector3(0.0, -0.01, 0.135) * s, BRONZE)
	_box(Vector3(0.24, 0.11, 0.036) * s, Vector3(0.0, 0.12, 0.137) * s, BRONZE)


## A slab in the shape of a shield, from one distance to the wall to another.
func _shield(half: float, from: float, to: float, material: Material) -> void:
	var outline: PackedVector2Array = [Vector2(-1.0, 0.95), Vector2(1.0, 0.95), Vector2(1.0, 0.05), Vector2(0.72, -0.6), Vector2(0.0, -1.25), Vector2(-0.72, -0.6), Vector2(-1.0, 0.05)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: PackedVector3Array = []
	for i: int in outline.size():
		var a: Vector2 = outline[i] * half
		var b: Vector2 = outline[(i + 1) % outline.size()] * half
		corners.append(Vector3(a.x, a.y, from))
		corners.append(Vector3(a.x, a.y, to))
		surface.set_normal(Vector3.BACK)
		for point: Vector2 in [Vector2.ZERO, a, b] as Array[Vector2]:
			surface.add_vertex(Vector3(point.x, point.y, to))
		surface.set_normal(Vector3((b - a).orthogonal().x, (b - a).orthogonal().y, 0.0).normalized() * -1.0)
		var side: PackedVector3Array = [Vector3(a.x, a.y, to), Vector3(a.x, a.y, from), Vector3(b.x, b.y, from),
			Vector3(a.x, a.y, to), Vector3(b.x, b.y, from), Vector3(b.x, b.y, to)]
		for point: Vector3 in side:
			surface.add_vertex(point)
	var shape := ConvexPolygonShape3D.new()
	shape.points = corners
	surface.set_material(material)
	_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)
