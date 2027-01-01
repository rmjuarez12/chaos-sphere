class_name SerpentTube
extends MeshInstance3D
## The giant serpent's body: a round tube through a row of points, which are in this
## node's space. Set the points anew every frame that it moves.

const CORNERS: int = 20

var _mesh := ArrayMesh.new()
var _indices := PackedInt32Array()


func _ready() -> void:
	mesh = _mesh


## From the head to the tail: the middle of each ring, how thick it is there, and how far
## along the body that is (for its pattern). Always give the same number of rings.
func set_rings(middles: PackedVector3Array, thicknesses: PackedFloat32Array, distances: PackedFloat32Array) -> void:
	var last: int = middles.size() - 1
	if _indices.size() != last * CORNERS * 6:
		_connect_rings(last)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for ring: int in last + 1:
		var ahead: Vector3 = (middles[maxi(ring - 1, 0)] - middles[mini(ring + 1, last)]).normalized()
		if ahead.is_zero_approx() or absf(ahead.y) > 0.999:
			ahead = Vector3.FORWARD
		var side: Vector3 = ahead.cross(Vector3.UP).normalized()
		var up: Vector3 = side.cross(ahead)
		for corner: int in CORNERS + 1:
			# From below and around, so that the belly is at both ends of UV.x.
			var turn: float = TAU * corner / CORNERS
			var out: Vector3 = side * sin(turn) - up * cos(turn)
			normals.append(out)
			points.append(middles[ring] + out * thicknesses[ring])
			uvs.append(Vector2(float(corner) / CORNERS, distances[ring]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = _indices
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _connect_rings(count: int) -> void:
	_indices.clear()
	for ring: int in count:
		for corner: int in CORNERS:
			var here: int = ring * (CORNERS + 1) + corner
			var behind: int = here + CORNERS + 1
			_indices.append_array([here, behind, here + 1, here + 1, behind, behind + 1])
