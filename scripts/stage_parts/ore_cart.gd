@tool
class_name OreCart
extends ForgePiece
## Cart full of glowing ore on its rails, which run along Z.
## Origin: middle, on the ground.

@export_range(2.0, 40.0, 0.1, "suffix:m") var track_length: float = 6.0:
	set(value):
		track_length = value
		queue_rebuild()


func _build() -> void:
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.14, 0.16, track_length), Vector3(side * 0.55, 0.2, 0.0), IRON)
		for along: float in [-0.55, 0.55]:
			_cone_between(Vector3(side * 0.42, 0.55, along), Vector3(side * 0.66, 0.55, along), 0.3, 0.3, DARK, 14)
	var sleepers: int = maxi(roundi(track_length / 1.1), 2)
	for i: int in sleepers:
		_box(Vector3(1.6, 0.14, 0.34), Vector3(0.0, 0.07, ((i + 0.5) / sleepers - 0.5) * track_length), DARK_WOOD)
	# The tub, wider at the top.
	var tub := PackedVector3Array()
	for corner: Vector3 in [Vector3(0.5, 0.62, 0.8), Vector3(0.78, 1.55, 1.15)]:
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				tub.append(Vector3(corner.x * x, corner.y, corner.z * z))
	_hull(tub, BRONZE)
	_box(Vector3(1.7, 0.14, 2.44), Vector3(0.0, 1.55, 0.0), IRON)
	for i: int in 5:
		_ball(0.36 + 0.06 * (i % 3), Vector3([-0.35, 0.3, 0.0, -0.28, 0.35][i], 1.62 + 0.1 * (i % 2), [-0.65, -0.4, 0.05, 0.5, 0.65][i]), GLOW if i % 2 == 0 else STONE)


## Block with eight corners: the lower four first, x before z.
func _hull(corners: PackedVector3Array, material: Material) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = corners
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for face: Array in [[0, 1, 5, 4], [3, 2, 6, 7], [2, 0, 4, 6], [1, 3, 7, 5], [4, 5, 7, 6], [2, 3, 1, 0]]:
		for index: int in [0, 2, 1, 0, 3, 2]:  # clockwise from outside, or it is see-through
			surface.add_vertex(corners[face[index]])
	surface.generate_normals()
	surface.set_material(material)
	_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)
