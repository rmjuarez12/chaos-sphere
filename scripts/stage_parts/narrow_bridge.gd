@tool
class_name NarrowBridge
extends StagePiece
## Thin walkway with no rails, straight or curved.
## Origin: middle of the start edge of the top surface. The bridge runs toward
## -Z; turn_degrees bends it (positive turns right, negative left) and length is
## measured along its centre line either way.

## Length along the centre line.
@export_range(0.5, 200.0, 0.1, "suffix:m") var length: float = 10.0:
	set(value):
		length = value
		queue_rebuild()
## Walkway width. The ball is 1 m across.
@export_range(0.3, 20.0, 0.05, "suffix:m") var width: float = 1.2:
	set(value):
		width = value
		queue_rebuild()
@export_range(0.1, 5.0, 0.05, "suffix:m") var thickness: float = 0.4:
	set(value):
		thickness = value
		queue_rebuild()
## Total turn over the bridge's length. 0 = straight.
@export_range(-360.0, 360.0, 1.0, "suffix:°") var turn_degrees: float = 0.0:
	set(value):
		turn_degrees = value
		queue_rebuild()
## Box segments per 90° of turn. More = smoother curve, more shapes.
@export_range(2, 32, 1) var segments_per_90_degrees: int = 8:
	set(value):
		segments_per_90_degrees = value
		queue_rebuild()


## Local transform of the far end: the middle of the end edge of the top
## surface, facing the direction the bridge leaves in (-Z of the basis).
func get_end_transform() -> Transform3D:
	return _centre_line_transform(length)


func _build() -> void:
	if is_zero_approx(turn_degrees):
		_add_floor_box(Vector3(width, thickness, length),
			Transform3D(Basis.IDENTITY, Vector3(0.0, -thickness * 0.5, -length * 0.5)))
		return
	var turn: float = absf(deg_to_rad(turn_degrees))
	var radius: float = length / turn
	var segment_count: int = maxi(1, ceili(turn / (PI * 0.5) * segments_per_90_degrees))
	var segment_angle: float = turn / segment_count
	# Each box is a little longer than its slice of the centre line, so the
	# outer corners of neighbouring boxes meet and the walkway has no gaps.
	var segment_length: float = 2.0 * (radius + width * 0.5) * tan(segment_angle * 0.5)
	for i in segment_count:
		var middle: Transform3D = _centre_line_transform((i + 0.5) * segment_angle * radius)
		var box_transform := Transform3D(middle.basis,
			middle.origin + middle.basis.y * (-thickness * 0.5))
		var segment: MeshInstance3D = _add_floor_box(Vector3(width, thickness, segment_length), box_transform)
		# As if endless: no border where one segment goes over into the next.
		segment.set_instance_shader_parameter(&"half_size", Vector3(width, thickness, 1000.0) * 0.5)
		segment.mesh = _create_wedge(segment.mesh as BoxMesh, radius, signf(turn_degrees))


## The boxes overlap on the inside of the bend, where their patterns would flicker.
## What you see is cut to a wedge that ends where the next one starts.
func _create_wedge(box: BoxMesh, radius: float, turn_sign: float) -> ArrayMesh:
	var arrays: Array = MeshBuilder.get_arrays(box)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		# Shorter the closer it is to the middle of the circle.
		vertices[i].z *= maxf(radius - turn_sign * vertices[i].x, 0.0) / (radius + width * 0.5)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var wedge := ArrayMesh.new()
	wedge.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	wedge.surface_set_material(0, box.material)
	return wedge


## Pose on the centre line after travelling `distance` along it.
func _centre_line_transform(distance: float) -> Transform3D:
	if is_zero_approx(turn_degrees):
		return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -distance))
	var turn_sign: float = signf(turn_degrees)
	var radius: float = length / absf(deg_to_rad(turn_degrees))
	var angle: float = distance / radius
	# The circle's centre is to the right (or left) of the start point.
	var centre := Vector3(turn_sign * radius, 0.0, 0.0)
	var point: Vector3 = centre + Vector3(-turn_sign * cos(angle), 0.0, -sin(angle)) * radius
	return Transform3D(Basis(Vector3.UP, -turn_sign * angle), point)


func _default_material() -> Material:
	var look := StageLook.of(self)
	if look != null and look.floor_material != null:
		return look.floor_material
	return preload("res://materials/stages/floor_01.tres")
