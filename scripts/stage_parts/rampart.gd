@tool
class_name Rampart
extends FortressPiece
## The wall under a wall-walk: brick, with a ledge of stone and buttresses. The floor
## itself (a NarrowBridge or Slope) lies on top. Origin: middle of the start edge, at the
## height of the floor. It runs toward -Z.

@export_range(0.5, 200.0, 0.1, "suffix:m") var length: float = 20.0:
	set(value):
		length = value
		queue_rebuild()
@export_range(1.0, 60.0, 0.1, "suffix:m") var width: float = 10.0:
	set(value):
		width = value
		queue_rebuild()
@export_range(1.0, 120.0, 0.5, "suffix:m") var depth: float = 30.0:
	set(value):
		depth = value
		queue_rebuild()
## How much higher the far end is, for one under a ramp.
@export_range(-40.0, 40.0, 0.01, "suffix:m") var rise: float = 0.0:
	set(value):
		rise = value
		queue_rebuild()
## Below the floor.
@export_range(0.1, 5.0, 0.05, "suffix:m") var gap: float = 0.8:
	set(value):
		gap = value
		queue_rebuild()


func _build() -> void:
	# Each a little shorter than what is above it: ends in one plane would flicker.
	_slab(width + 0.5, gap, gap + 0.8, 0.07, STONE)
	_slab(width - 0.3, gap + 0.7, depth, 0.14, BRICK)
	var count: int = maxi(1, roundi(length / 11.0))
	for i: int in count:
		var share: float = (i + 0.5) / count
		var top: float = rise * share - gap - 0.4 - absf(rise) * 0.7 / length
		for side: float in [-1.0, 1.0]:
			_box(Vector3(1.0, depth - gap - 0.6, 1.4), Vector3(side * (width * 0.5 + 0.1), top - (depth - gap - 0.6) * 0.5, -length * share), BRICK)


## Between two depths below the floor. Follows it up at the top, level at the bottom.
func _slab(wide: float, from: float, to: float, inset: float, material: Material) -> void:
	var is_body: bool = to == depth
	var x: float = wide * 0.5
	var start: float = rise * inset / length
	var end: float = rise - start
	var low: Vector2 = Vector2(-to, -to) if is_body else Vector2(start - to, end - to)
	var corners: PackedVector3Array = [
		Vector3(-x, low.x, -inset), Vector3(x, low.x, -inset), Vector3(x, start - from, -inset), Vector3(-x, start - from, -inset),
		Vector3(-x, low.y, inset - length), Vector3(x, low.y, inset - length), Vector3(x, end - from, inset - length), Vector3(-x, end - from, inset - length)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Array in [[0, 1, 2, 3], [5, 4, 7, 6], [1, 5, 6, 2], [4, 0, 3, 7], [3, 2, 6, 7], [4, 5, 1, 0]]:
		var normal: Vector3 = (corners[face[1]] - corners[face[0]]).cross(corners[face[2]] - corners[face[0]]).normalized()
		for i: int in [0, 2, 1, 0, 3, 2]:
			surface.set_normal(normal)
			surface.add_vertex(corners[face[i]])
	surface.set_material(material)
	var shape := ConvexPolygonShape3D.new()
	shape.points = corners
	_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)
