@tool
class_name Aqueduct
extends ForgePiece
## The smiths' aqueduct, which carried lava to their forges: a channel on arches.
## It can be broken off after half an arch.
## Origin: start of its middle line, at the bottom of the channel. It runs toward -Z.

const LAVA: Material = preload("res://materials/stages/lava.tres")
## Of one arch, from pier to pier.
const STONES: int = 10
## Thickness of the stone above the top of an arch.
const CROWN: float = 0.9

@export_range(1, 40, 1) var arches: int = 3:
	set(value):
		arches = value
		queue_rebuild()
## From the middle of one pier to the next.
@export_range(3.0, 40.0, 0.1, "suffix:m") var span: float = 9.0:
	set(value):
		span = value
		queue_rebuild()
@export_range(1.0, 20.0, 0.1, "suffix:m") var width: float = 3.4:
	set(value):
		width = value
		queue_rebuild()
## How far the piers go down.
@export_range(1.0, 100.0, 0.1, "suffix:m") var depth: float = 18.0:
	set(value):
		depth = value
		queue_rebuild()
## The last arch is broken off in the middle, and its pier is gone.
@export var is_broken: bool = false:
	set(value):
		is_broken = value
		queue_rebuild()


func _build() -> void:
	var pier: float = clampf(span * 0.17, 0.8, 2.2)
	var radius: float = (span - pier) * 0.5
	for i: int in arches + 1:
		if is_broken and i == arches:
			break
		var at: float = -i * span
		_box(Vector3(width + 0.3, depth, pier), Vector3(0.0, -depth * 0.5 - 0.03, at), BRICK)
		_box(Vector3(width + 0.8, 0.5, pier + 0.5), Vector3(0.0, -radius - CROWN, at), DARK)
	for i: int in arches:
		var middle: float = -(i + 0.5) * span
		@warning_ignore("integer_division")
		for stone: int in STONES / 2 if is_broken and i == arches - 1 else STONES:
			var from: float = PI * stone / STONES
			var to: float = PI * (stone + 1) / STONES
			_stone(Vector2(middle + cos(from) * radius, sin(from) * radius - radius - CROWN),
				Vector2(middle + cos(to) * radius, sin(to) * radius - radius - CROWN))
	var start: float = pier * 0.5
	var end: float = -arches * span + (span * 0.5 if is_broken else -pier * 0.5)
	var long: float = start - end
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.5, 1.3, long), Vector3(side * (width * 0.5 - 0.2), 0.6, (start + end) * 0.5), BRICK)
		_box(Vector3(0.74, 0.24, long + 0.1), Vector3(side * (width * 0.5 - 0.2), 1.3, (start + end) * 0.5), DARK)
	_box(Vector3(width - 0.8, 0.75, long - 0.1), Vector3(0.0, 0.35, (start + end) * 0.5), LAVA)
	if is_broken:
		# Stones that still hang on at the broken end.
		for i: int in 5:
			var out: float = 0.5 + 0.7 * absf(sin(i * 2.1 + 0.6))
			_box(Vector3(width * 0.24, 0.7, out + 0.6), Vector3((i - 2) * width * 0.2, -0.46 + 0.02 * i, end - out * 0.5 + 0.3), BRICK)


## A stone of an arch, up to the channel. The corners are along Z, and up.
func _stone(a: Vector2, b: Vector2) -> void:
	var outline: Array[Vector2] = [a, b, Vector2(b.x, 0.0), Vector2(a.x, 0.0)]
	var points := PackedVector3Array()
	for side: float in [-0.5, 0.5]:
		for corner: Vector2 in outline:
			points.append(Vector3(side * width, corner.y, corner.x))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	# a is nearer than b, so these go clockwise as seen from outside.
	for face: Array in [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [3, 2, 6, 7]]:
		for index: int in [0, 1, 2, 0, 2, 3]:
			surface.add_vertex(points[face[index]])
	surface.generate_normals()
	surface.set_material(BRICK)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)
