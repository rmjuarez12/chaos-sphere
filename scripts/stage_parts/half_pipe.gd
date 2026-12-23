@tool
class_name HalfPipe
extends StagePiece
## Bobsled-style track: flat in the middle, curving up into a wall on each side,
## so the ball can ride up the outside of a fast bend. Straight or curved, and it
## can descend along the way (a full turn or more makes a spiral).
## Origin: middle of the start edge of the track's floor. It runs toward -Z;
## turn_degrees bends it (positive turns right) and length is measured along the
## centre line, seen from above.

## Strips the cross-section is made of. More = rounder walls.
const PROFILE_STRIPS: int = 20
## Length after which the track's pattern repeats: two bands of bobsled_track.
const PATTERN_LENGTH: float = 5.0

@export_range(1.0, 300.0, 0.1, "suffix:m") var length: float = 20.0:
	set(value):
		length = value
		queue_rebuild()
@export_range(2.0, 30.0, 0.1, "suffix:m") var width: float = 9.0:
	set(value):
		width = value
		queue_rebuild()
## Total turn over the length. 0 = straight.
@export_range(-1080.0, 1080.0, 1.0, "suffix:°") var turn_degrees: float = 0.0:
	set(value):
		turn_degrees = value
		queue_rebuild()
## How far the end lies below the start (negative = climbs).
@export_range(-50.0, 100.0, 0.05, "suffix:m") var drop: float = 0.0:
	set(value):
		drop = value
		queue_rebuild()
## Height of the wall on the left edge. A low wall inside a bend keeps the view clear.
@export_range(0.0, 10.0, 0.1, "suffix:m") var left_wall_height: float = 3.0:
	set(value):
		left_wall_height = value
		queue_rebuild()
## Height of the wall on the right edge.
@export_range(0.0, 10.0, 0.1, "suffix:m") var right_wall_height: float = 3.0:
	set(value):
		right_wall_height = value
		queue_rebuild()
@export_range(0.1, 5.0, 0.05, "suffix:m") var thickness: float = 0.4:
	set(value):
		thickness = value
		queue_rebuild()


## Local transform of the far end of the floor's centre line, level and facing
## the way the track leaves in (-Z of the basis).
func get_end_transform() -> Transform3D:
	return centre_line_transform(length)


## Level pose on the centre line after travelling `distance` along it.
func centre_line_transform(distance: float) -> Transform3D:
	var height: float = -drop * distance / length
	if is_zero_approx(turn_degrees):
		return Transform3D(Basis.IDENTITY, Vector3(0.0, height, -distance))
	var turn_sign: float = signf(turn_degrees)
	var radius: float = length / absf(deg_to_rad(turn_degrees))
	var angle: float = distance / radius
	var point := Vector3(turn_sign * radius * (1.0 - cos(angle)), height, -radius * sin(angle))
	return Transform3D(Basis(Vector3.UP, -turn_sign * angle), point)


func _build() -> void:
	# One continuous surface instead of boxes: no seams for a fast ball to trip on.
	var slices: int = maxi(1, maxi(ceili(length / 4.0), ceili(absf(turn_degrees) / 3.0)))
	var across: PackedFloat32Array = _distances_across()
	# Stretched a little to a whole number of repeats, so it lines up with the next track.
	var stretch: float = maxf(roundf(length / PATTERN_LENGTH), 1.0) * PATTERN_LENGTH / length
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for slice in slices:
		var near_distance: float = length * slice / slices
		var far_distance: float = length * (slice + 1) / slices
		var near: Transform3D = centre_line_transform(near_distance)
		var far: Transform3D = centre_line_transform(far_distance)
		for strip in PROFILE_STRIPS:
			var left: Vector3 = _profile_point(strip)
			var right: Vector3 = _profile_point(strip + 1)
			surface.set_smooth_group(0)
			_add_track_quad(surface, [near * left, far * left, far * right, near * right],
				Rect2(across[strip], near_distance * stretch, across[strip + 1] - across[strip], (far_distance - near_distance) * stretch), strip)
			surface.set_smooth_group(1)
			_add_quad(surface, near * _below(right), far * _below(right), far * _below(left), near * _below(left))
		var left_edge: Vector3 = _profile_point(0)
		var right_edge: Vector3 = _profile_point(PROFILE_STRIPS)
		surface.set_smooth_group(-1)
		_add_quad(surface, near * _below(left_edge), far * _below(left_edge), far * left_edge, near * left_edge)
		_add_quad(surface, near * right_edge, far * right_edge, far * _below(right_edge), near * _below(right_edge))
	var start: Transform3D = centre_line_transform(0.0)
	var end: Transform3D = centre_line_transform(length)
	for strip in PROFILE_STRIPS:
		var left: Vector3 = _profile_point(strip)
		var right: Vector3 = _profile_point(strip + 1)
		_add_quad(surface, start * _below(left), start * left, start * right, start * _below(right))
		_add_quad(surface, end * _below(right), end * right, end * left, end * _below(left))
	surface.generate_normals()
	surface.set_material(_material())
	var mesh: ArrayMesh = surface.commit()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(mesh.get_faces())
	shape.backface_collision = true
	_add_shape_and_mesh(shape, mesh, Transform3D.IDENTITY)


## Point of the cross-section, from the left edge (0) to the right (PROFILE_STRIPS).
func _profile_point(index: int) -> Vector3:
	var side: float = 2.0 * index / PROFILE_STRIPS - 1.0  # -1 left edge .. 1 right edge
	var wall_height: float = left_wall_height if side < 0.0 else right_wall_height
	return Vector3(side * width * 0.5, wall_height * absf(side) ** 3.0, 0.0)


func _below(point: Vector3) -> Vector3:
	return point + Vector3.DOWN * thickness


## How far each profile point is from the middle, along the curved surface.
func _distances_across() -> PackedFloat32Array:
	var middle: int = PROFILE_STRIPS / 2
	var distances := PackedFloat32Array()
	distances.resize(PROFILE_STRIPS + 1)
	for i in range(middle + 1, PROFILE_STRIPS + 1):
		distances[i] = distances[i - 1] + _profile_point(i).distance_to(_profile_point(i - 1))
	for i in range(middle - 1, -1, -1):
		distances[i] = distances[i + 1] - _profile_point(i).distance_to(_profile_point(i + 1))
	return distances


## Piece of the side the ball rolls on. Corners: near left, far left, far right,
## near right. area: metres across (x) and along the track (y), for the UV.
func _add_track_quad(surface: SurfaceTool, corners: Array[Vector3], area: Rect2, strip: int) -> void:
	for corner: int in [0, 1, 2, 0, 2, 3]:
		var is_far: bool = corner == 1 or corner == 2
		var is_right: bool = corner >= 2
		surface.set_uv(Vector2(area.end.x if is_right else area.position.x, area.end.y if is_far else area.position.y))
		surface.set_uv2(Vector2(2.0 * (strip + int(is_right)) / PROFILE_STRIPS - 1.0, 1.0))
		surface.add_vertex(corners[corner])


## Corners in clockwise order seen from outside (Godot's front face).
func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	surface.set_uv2(Vector2.ZERO)  # not the side the ball rolls on
	for corner: Vector3 in [a, b, c, a, c, d]:
		surface.add_vertex(corner)


func _default_material() -> Material:
	return preload("res://materials/bobsled_track.tres")
