class_name RockHull
extends RefCounted
## Builds chunky rocks from a stack of eight-cornered outlines: the mesh and the
## solid shape share their corners, so what you see holds.

const CORNERS: int = 8


## `outlines`: half width, half height, middle (across), and place along the axis,
## for each one. They lie in the XY plane of `axis`, stacked along its Z.
## `roughness` moves the corners around, but never those on the +Y side: that
## stays flat, to roll on.
static func outline_corners(outlines: Array[Vector4], axis: Basis, roughness: float, rock_seed: int) -> Array[PackedVector3Array]:
	var random := RandomNumberGenerator.new()
	random.seed = rock_seed
	var rings: Array[PackedVector3Array] = []
	for outline: Vector4 in outlines:
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(0.72, 1), Vector2(1, 0.6), Vector2(1, -0.6), Vector2(0.72, -1), Vector2(-0.72, -1), Vector2(-1, -0.6), Vector2(-1, 0.6), Vector2(-0.72, 1)] as Array[Vector2]:
			var across: float = corner.x * outline.x * random.randf_range(1.0 - roughness, 1.0)
			var up: float = corner.y * outline.y * (1.0 if corner.y == 1.0 else random.randf_range(1.0 - roughness, 1.0))
			ring.append(axis * Vector3(across, up + outline.z, outline.w))
		rings.append(ring)
	return rings


static func create_shape(rings: Array[PackedVector3Array]) -> ConvexPolygonShape3D:
	var points := PackedVector3Array()
	for ring: PackedVector3Array in rings:
		points.append_array(ring)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape


static func create_mesh(rings: Array[PackedVector3Array], material: Material) -> ArrayMesh:
	var middle := Vector3.ZERO
	for ring: PackedVector3Array in rings:
		middle += _middle_of(ring) / rings.size()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)  # flat faces
	for i in CORNERS:
		var next: int = (i + 1) % CORNERS
		for end: PackedVector3Array in [rings[0], rings[-1]] as Array[PackedVector3Array]:
			_add_face(surface, _middle_of(end), end[i], end[next], middle)
		for r in rings.size() - 1:
			_add_face(surface, rings[r][i], rings[r][next], rings[r + 1][i], middle)
			_add_face(surface, rings[r][next], rings[r + 1][next], rings[r + 1][i], middle)
	surface.generate_normals()
	surface.set_material(material)
	return surface.commit()


## Whichever way around the corners come, the face looks outward.
static func _add_face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3) -> void:
	var faces_out: bool = (c - a).cross(b - a).dot((a + b + c) / 3.0 - inside) >= 0.0
	for corner: Vector3 in [a, b, c] if faces_out else [a, c, b]:
		surface.add_vertex(corner)


static func _middle_of(ring: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for corner: Vector3 in ring:
		sum += corner
	return sum / ring.size()
