class_name MeshBuilder
extends RefCounted
## Makes meshes and solid shapes out of Godot's basic ones without asking the
## graphics card for them. SurfaceTool.append_from(), Mesh.create_convex_shape(),
## Mesh.get_faces() and PrimitiveMesh.get_mesh_arrays() do: they upload the mesh, then
## wait to read it back. That's about a millisecond each time, which made a stage
## with hundreds of parts take seconds to build. Here each kind of mesh is read
## only once, and resized from then on.

## Corners, normals, UVs and indices of a mesh, by its kind and shape.
static var _templates: Dictionary[String, Array] = {}


## Like PrimitiveMesh.get_mesh_arrays(): corners, normals, UVs and indices at the
## places of Mesh.ArrayType. Don't change them, others use them too.
static func get_arrays(mesh: PrimitiveMesh) -> Array:
	if mesh is BoxMesh:
		var box := mesh as BoxMesh
		if box.subdivide_width + box.subdivide_height + box.subdivide_depth == 0:
			return _resize(_get_template(BoxMesh.new(), "box"), Transform3D(Basis.from_scale(box.size), Vector3.ZERO))
	elif mesh is CylinderMesh:
		return _get_cylinder(mesh as CylinderMesh)
	elif mesh is TorusMesh:
		var torus := mesh as TorusMesh
		return _get_template(torus, "torus %s %s %d %d" % [torus.inner_radius, torus.outer_radius, torus.rings, torus.ring_segments])
	return mesh.get_mesh_arrays()


## Like SurfaceTool.append_from(), with its corners, normals and UVs. Call begin()
## first, and don't mix the two in one surface.
static func append(surface: SurfaceTool, mesh: PrimitiveMesh, at: Transform3D) -> void:
	var arrays: Array = get_arrays(mesh)
	var points: PackedVector3Array = at * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var normals: PackedVector3Array = Transform3D(at.basis.inverse().transposed(), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
		surface.set_normal(normals[index].normalized())
		surface.set_uv(uvs[index])
		surface.add_vertex(points[index])


## Solid shape around a cylinder, cone or wedge.
static func create_convex_shape(mesh: PrimitiveMesh) -> ConvexPolygonShape3D:
	var points := PackedVector3Array()
	if mesh is PrismMesh:
		var prism := mesh as PrismMesh
		var half: Vector3 = prism.size * 0.5
		for z: float in [-half.z, half.z]:
			points.append(Vector3(-half.x, -half.y, z))
			points.append(Vector3(half.x, -half.y, z))
			points.append(Vector3(lerpf(-half.x, half.x, prism.left_to_right), half.y, z))
	else:
		var cylinder := mesh as CylinderMesh
		for end: Vector2 in [Vector2(cylinder.top_radius, 0.5), Vector2(cylinder.bottom_radius, -0.5)] as Array[Vector2]:
			for i: int in cylinder.radial_segments if end.x > 0.0 else 1:
				var turn: float = TAU * i / cylinder.radial_segments
				points.append(Vector3(sin(turn) * end.x, end.y * cylinder.height, cos(turn) * end.x))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape


## Solid shape of exactly these surfaces, from before they're committed. It holds from
## both sides.
static func create_trimesh_shape(surfaces: Array[SurfaceTool]) -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	for surface: SurfaceTool in surfaces:
		var arrays: Array = surface.commit_to_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_INDEX] == null:
			faces.append_array(points)
			continue
		for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			faces.append(points[index])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	return shape


static func _get_template(mesh: PrimitiveMesh, key: String) -> Array:
	if not _templates.has(key):
		_templates[key] = mesh.get_mesh_arrays()
	return _templates[key]


static func _get_cylinder(mesh: CylinderMesh) -> Array:
	# Without a radius at one end there's no lid either.
	var has_top: bool = mesh.top_radius > 0.0
	var has_bottom: bool = mesh.bottom_radius > 0.0
	var key: String = "cylinder %d %d %s %s %s %s" % [mesh.radial_segments, mesh.rings, has_top, has_bottom, mesh.cap_top, mesh.cap_bottom]
	if not _templates.has(key):
		var plain := mesh.duplicate() as CylinderMesh
		plain.material = null
		plain.top_radius = float(has_top)
		plain.bottom_radius = float(has_bottom)
		plain.height = 1.0
		_templates[key] = plain.get_mesh_arrays()
	var arrays: Array = _templates[key].duplicate()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL].duplicate()
	var slope: float = (mesh.bottom_radius - mesh.top_radius) / mesh.height
	for i: int in points.size():
		var share: float = points[i].y + 0.5
		var radius: float = lerpf(mesh.bottom_radius, mesh.top_radius, share)
		# In the template it goes from one radius to the other, each either 0 or 1.
		var out: float = lerpf(float(has_bottom), float(has_top), share)
		var scale: float = radius / out if out > 0.0001 else 0.0
		points[i] = Vector3(points[i].x * scale, points[i].y * mesh.height, points[i].z * scale)
		if absf(normals[i].y) < 0.999:
			var flat := Vector3(normals[i].x, 0.0, normals[i].z).normalized()
			normals[i] = Vector3(flat.x, slope, flat.z).normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	return arrays


static func _resize(template: Array, by: Transform3D) -> Array:
	var arrays: Array = template.duplicate()
	arrays[Mesh.ARRAY_VERTEX] = by * (template[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return arrays
