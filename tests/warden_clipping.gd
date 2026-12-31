extends RefCounted
## Measures how deep the Warden's sword is inside its own armor, or in something else
## made of boxes, balls and cones.

const GRID: float = 0.22

var _body: WardenBody
## Points all over the sword, and what each of them can't be in.
var _points := PackedVector3Array()
var _solids: Array[MeshInstance3D] = []


## `others`: parents of more meshes, e.g. its throne.
func _init(body: WardenBody, others: Array[Node] = []) -> void:
	_body = body
	for mesh: MeshInstance3D in body.sword.find_children("*", "MeshInstance3D", true, false):
		if mesh == body._edge or not (mesh.mesh is BoxMesh or mesh.mesh is PrismMesh):
			continue
		var size: Vector3 = mesh.mesh.get_aabb().size
		var counts: Vector3i = Vector3i((size / GRID).ceil())
		for x: int in counts.x + 1:
			for y: int in counts.y + 1:
				for z: int in counts.z + 1:
					var at: Vector3 = (Vector3(x, y, z) / Vector3(counts) - Vector3.ONE * 0.5) * size
					if mesh.mesh is BoxMesh or absf(at.x) < 0.5 * (0.5 - at.y):
						_points.append(mesh.transform * at)
	for parent: Node in ([body] as Array[Node]) + others:
		for mesh: MeshInstance3D in parent.find_children("*", "MeshInstance3D", true, false):
			# Its hands are where they belong.
			if not body.sword.is_ancestor_of(mesh) and not (body._forearms.has(mesh.get_parent()) and mesh.position.y < -1.9):
				_solids.append(mesh)


## Deepest point: how deep, and in what.
func measure() -> Dictionary:
	var worst: Dictionary = {"depth": -INF, "in": ""}
	var to_world: Transform3D = _body.sword.global_transform
	for solid: MeshInstance3D in _solids:
		if not solid.is_visible_in_tree():
			continue
		var into: Transform3D = solid.global_transform.affine_inverse() * to_world
		for point: Vector3 in _points:
			var depth: float = _get_depth(solid.mesh, into * point)
			if depth > worst["depth"]:
				worst = {"depth": depth, "in": "%s %s" % [_name_of(solid), solid.position.snappedf(0.01)], "solid": solid}
	return worst


## The same for the plates around its waist: in its thighs and knees, or in its arms.
func measure_plates(limbs: Array[Node3D]) -> Dictionary:
	var worst: Dictionary = {"depth": -INF, "in": ""}
	for i: int in WardenBody.PLATES:
		var hinge: Transform3D = _body._hinges[i].global_transform
		# It has slid up under the belt.
		if _body._hinges[i].basis.y.length() < 0.35:
			continue
		var length: float = WardenBody.PLATE_LENGTHS[i % 2]
		for limb: Node3D in limbs:
			var into: Transform3D = limb.global_transform.affine_inverse() * hinge
			for mesh: MeshInstance3D in limb.find_children("*", "MeshInstance3D", false, false):
				if not (mesh.mesh is CylinderMesh or mesh.mesh is SphereMesh):
					continue
				var to_mesh: Transform3D = mesh.transform.affine_inverse() * into
				for x: float in [-0.45, -0.2, 0.0, 0.2, 0.45]:
					for y: float in [0.15, 0.4, 0.6, 0.8, 1.0]:
						var depth: float = _get_depth(mesh.mesh, to_mesh * Vector3(x * WardenBody.PLATE_WIDTHS[i % 4], -y * length, 0.0))
						if depth > worst["depth"]:
							worst = {"depth": depth, "in": "plate %d in limb %d" % [i, limbs.find(limb)]}
	return worst


func _name_of(solid: MeshInstance3D) -> String:
	for key: String in ["torso", "head", "_skirt", "_breastplate"]:
		if solid.get_parent() == _body.get(key):
			return key
	for key: String in ["_thighs", "_shins", "_feet", "_upper_arms", "_forearms", "_greaves"]:
		if (_body.get(key) as Array).has(solid.get_parent()):
			return "%s %d" % [key, (_body.get(key) as Array).find(solid.get_parent())]
	return str(solid.get_parent().name)


## Less than 0 = that far outside, about.
func _get_depth(mesh: Mesh, at: Vector3) -> float:
	if mesh is SphereMesh:
		return (mesh as SphereMesh).radius - at.length()
	if mesh is CylinderMesh:
		var cone := mesh as CylinderMesh
		var share: float = clampf(at.y / cone.height + 0.5, 0.0, 1.0)
		return minf(cone.height * 0.5 - absf(at.y), lerpf(cone.bottom_radius, cone.top_radius, share) - Vector2(at.x, at.z).length())
	var half: Vector3 = mesh.get_aabb().size * 0.5
	return minf(minf(half.x - absf(at.x), half.y - absf(at.y)), half.z - absf(at.z))
