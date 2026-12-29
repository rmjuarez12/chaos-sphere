@tool
class_name Canoe
extends TribePiece
## Long canoe with a serpent's head at the bow, which points toward +Z.
## Origin: middle, at the height where the water comes up to.

const SECTIONS: int = 12
const HULL: Material = preload("res://materials/stages/tribe_wood.tres")
const PLANKS: Material = preload("res://materials/stages/tribe_planks.tres")

@export_range(1.0, 30.0, 0.1, "suffix:m") var length: float = 7.0:
	set(value):
		length = value
		queue_rebuild()
@export_range(0.3, 6.0, 0.1, "suffix:m") var width: float = 1.5:
	set(value):
		width = value
		queue_rebuild()
@export_range(0, 2, 1) var paint: int = 0:
	set(value):
		paint = value
		queue_rebuild()


func _build() -> void:
	# Blocks from stern to bow, each as wide as the hull is there.
	for i: int in SECTIONS:
		var from: float = float(i) / SECTIONS
		var to: float = float(i + 1) / SECTIONS
		var points := PackedVector3Array()
		var corners: Array[PackedVector3Array] = []
		for share: float in [from, to]:
			var ring := PackedVector3Array([_rim(share, -1.0), _rim(share, 1.0), _keel(share, 1.0), _keel(share, -1.0)])
			corners.append(ring)
			points.append_array(ring)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_smooth_group(-1)
		for side: int in 4:
			var next: int = (side + 1) % 4
			for point: Vector3 in [corners[0][side], corners[0][next], corners[1][side], corners[1][side], corners[0][next], corners[1][next]]:
				surface.add_vertex(point)
		for point: int in [0, 2, 1, 0, 3, 2]:
			surface.add_vertex(corners[0][point])
		for point: int in [0, 1, 2, 0, 2, 3]:
			surface.add_vertex(corners[1][point])
		surface.generate_normals()
		surface.set_material(HULL)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)
	# What's inside: a dark floor, benches, and a painted edge around it.
	_box(Vector3(width * 0.72, 0.08, length * 0.6), Vector3(0.0, 0.46, 0.0), SHADE)
	for bench: int in 3:
		_box(Vector3(width * 0.86, 0.1, 0.4), Vector3(0.0, 0.5, (bench - 1) * length * 0.2), PLANKS)
	for i: int in SECTIONS:
		for side: float in [-1.0, 1.0]:
			_cone_between(_rim(float(i) / SECTIONS, side), _rim(float(i + 1) / SECTIONS, side), 0.09, 0.09, PAINTS[paint], 6)
	# The serpent at the bow.
	var bow: Vector3 = _rim(1.0, 0.0)
	_cone_between(bow + Vector3(0.0, -0.1, -0.1), bow + Vector3(0.0, 0.9, 0.35), 0.22, 0.17, HULL, 8)
	_box(Vector3(0.42, 0.3, 0.75), bow + Vector3(0.0, 1.0, 0.55), PAINTS[(paint + 1) % 3])
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.08, 0.12, 0.14), bow + Vector3(side * 0.21, 1.07, 0.65), EYE)


func _half(share: float) -> float:
	return width * 0.5 * maxf(0.08, sqrt(maxf(0.0, 1.0 - pow(absf(share * 2.0 - 1.0), 2.4))))


func _rim(share: float, side: float) -> Vector3:
	return Vector3(side * _half(share), 0.45 + 0.55 * pow(absf(share * 2.0 - 1.0), 3.0), (share - 0.5) * length)


func _keel(share: float, side: float) -> Vector3:
	return Vector3(side * _half(share) * 0.45, -0.4 + 0.55 * pow(absf(share * 2.0 - 1.0), 3.0), (share - 0.5) * length * 0.92)
