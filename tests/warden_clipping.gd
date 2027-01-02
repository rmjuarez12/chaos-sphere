extends RefCounted
## Measures how deep the Warden's sword is inside its own armor, or in something else
## made of boxes, balls and cones. Its armor is cut into little cubes for that.

const GRID: float = 0.2
const CUBE: float = 0.1

var _body: WardenBody
## Points all over the sword, and what each of them can't be in.
var _points := PackedVector3Array()
var _arm_points := PackedVector3Array()
var _solids: Array[MeshInstance3D] = []
var _models: Dictionary[Mesh, Model] = {}


## How deep each little cube is below the surface of a mesh; 0 = outside.
class Model:
	var start: Vector3
	var counts: Vector3i
	var depths := PackedByteArray()

	func _init(mesh: Mesh) -> void:
		var box: AABB = mesh.get_aabb().grow(CUBE)
		start = box.position
		counts = Vector3i((box.size / CUBE).ceil())
		depths.resize(counts.x * counts.y * counts.z)
		# Where lines along X go in and out.
		var crossings: Dictionary[int, Array] = {}
		var faces: PackedVector3Array = mesh.get_faces()
		for i: int in range(0, faces.size(), 3):
			var a := Vector2(faces[i].y, faces[i].z)
			var b := Vector2(faces[i + 1].y, faces[i + 1].z)
			var c := Vector2(faces[i + 2].y, faces[i + 2].z)
			var area: float = (b - a).cross(c - a)
			if absf(area) < 1e-9:
				continue
			var least := Vector2i(((a.min(b).min(c) - Vector2(start.y, start.z)) / CUBE - Vector2.ONE * 0.5).ceil())
			var most := Vector2i(((a.max(b).max(c) - Vector2(start.y, start.z)) / CUBE - Vector2.ONE * 0.5).floor())
			for y: int in range(least.x, most.x + 1):
				for z: int in range(least.y, most.y + 1):
					# A little bit off, so that it never hits an edge.
					var p := Vector2(start.y + (y + 0.5003) * CUBE, start.z + (z + 0.5007) * CUBE)
					var v: float = (p - a).cross(c - a) / area
					var w: float = (b - a).cross(p - a) / area
					if v < 0.0 or w < 0.0 or v + w > 1.0:
						continue
					var x: float = faces[i].x + (faces[i + 1].x - faces[i].x) * v + (faces[i + 2].x - faces[i].x) * w
					(crossings.get_or_add(y * counts.z + z, []) as Array).append(Vector2(x, signf(area)))
		for line: int in crossings:
			var found: Array = crossings[line]
			found.sort_custom(func(one: Vector2, other: Vector2) -> bool: return one.x < other.x)
			var around: float = 0.0
			var next: int = 0
			for x: int in counts.x:
				while next < found.size() and found[next].x < start.x + (x + 0.5) * CUBE:
					around += found[next].y
					next += 1
				if absf(around) > 0.5:
					depths[x * counts.y * counts.z + line] = 1
		var steps: PackedInt32Array = [1, -1, counts.z, -counts.z, counts.y * counts.z, -counts.y * counts.z]
		var inside: PackedInt32Array = []
		for i: int in depths.size():
			if depths[i] > 0:
				inside.append(i)
		for level: int in range(1, 20):
			var deeper := PackedInt32Array()
			for i: int in inside:
				var is_deeper: bool = true
				for step: int in steps:
					if depths[i + step] < level:
						is_deeper = false
						break
				if is_deeper:
					deeper.append(i)
			for i: int in deeper:
				depths[i] = level + 1
			inside = deeper
			if inside.is_empty():
				break

	func get_depth(at: Vector3) -> float:
		var cube := Vector3i(((at - start) / CUBE).floor())
		if cube.x < 0 or cube.y < 0 or cube.z < 0 or cube.x >= counts.x or cube.y >= counts.y or cube.z >= counts.z:
			return -CUBE
		return (depths[(cube.x * counts.y + cube.y) * counts.z + cube.z] - 0.5) * CUBE


## `others`: parents of more meshes, e.g. its throne.
func _init(body: WardenBody, others: Array[Node] = []) -> void:
	_body = body
	for part: StringName in [&"Blade", &"Grip"] as Array[StringName]:
		var mesh: Mesh = WardenBody._get_model(part)
		var size: Vector3 = mesh.get_aabb().size
		var counts: Vector3i = Vector3i((size / GRID).ceil())
		for x: int in counts.x + 1:
			for y: int in counts.y + 1:
				for z: int in counts.z + 1:
					var at: Vector3 = mesh.get_aabb().position + Vector3(x, y, z) / Vector3(counts) * size
					# Its hands are where they belong, around its grip.
					if at.z > 0.5 and _get_depth(mesh, at * 0.98) > 0.0:
						_points.append(at)
	for parent: Node in ([body] as Array[Node]) + others:
		for mesh: MeshInstance3D in parent.find_children("*", "MeshInstance3D", true, false):
			# Only light.
			if mesh is BladeAura:
				continue
			if body.sword.is_ancestor_of(mesh) or mesh == body.trail or mesh is WardenCape or mesh.mesh == WardenBody._get_model(&"Fist"):
				continue
			_solids.append(mesh)


## Deepest point: how deep, and in what.
func measure() -> Dictionary:
	var worst: Dictionary = {"depth": -INF, "in": ""}
	var to_world: Transform3D = _body.sword.global_transform
	for solid: MeshInstance3D in _solids:
		if not solid.is_visible_in_tree():
			continue
		var into: Transform3D = solid.global_transform.affine_inverse() * to_world
		if not solid.mesh.get_aabb().intersects(into * AABB(Vector3(-0.3, -1.9, 0.5), Vector3(0.6, 3.8, WardenBody.BLADE_LENGTH))):
			continue
		for point: Vector3 in _points:
			var depth: float = _get_depth(solid.mesh, into * point)
			if depth > worst["depth"]:
				worst = {"depth": depth, "in": "%s %s" % [_name_of(solid), solid.position.snappedf(0.01)], "solid": solid}
	return worst


## The same for its arms in its head, if it has horns with them.
func measure_arms() -> Dictionary:
	var worst: Dictionary = {"depth": -INF, "in": ""}
	for side: int in 2:
		for solid: MeshInstance3D in _solids:
			if solid.get_parent() != _body.head or not solid.is_visible_in_tree():
				continue
			var into: Transform3D = solid.global_transform.affine_inverse() * _body._forearms[side].global_transform
			for point: Vector3 in _get_arm_points():
				var depth: float = _get_depth(solid.mesh, into * point)
				if depth > worst["depth"]:
					worst = {"depth": depth, "in": "%s, %s arm" % [_name_of(solid), "left" if side == 0 else "right"]}
	return worst


## The same for its cape in its legs, its back and its hips.
func measure_cape() -> Dictionary:
	var worst: Dictionary = {"depth": -INF, "in": ""}
	for solid: MeshInstance3D in _solids:
		if not (solid.mesh is ArrayMesh) or solid.get_parent() == _body.head or not solid.is_visible_in_tree():
			continue
		var into: Transform3D = solid.global_transform.affine_inverse() * _body.global_transform
		for i: int in range(WardenCape.COLUMNS * 2, int(WardenCape.COLUMNS * (WardenCape.ROWS - 1) * _body._cape.rest)):
			var depth: float = _get_depth(solid.mesh, into * _body._cape._points[i])
			if depth > worst["depth"]:
				worst = {"depth": depth, "in": _name_of(solid)}
	return worst


func _get_arm_points() -> PackedVector3Array:
	if _arm_points.is_empty():
		for part: StringName in [&"Forearm", &"Fist"] as Array[StringName]:
			for face: Vector3 in WardenBody._get_model(part).get_faces():
				var at: Vector3 = face.snappedf(GRID)
				if not _arm_points.has(at):
					_arm_points.append(at)
	return _arm_points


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
				var to_mesh: Transform3D = mesh.transform.affine_inverse() * into
				for x: float in [-0.45, -0.2, 0.0, 0.2, 0.45]:
					for y: float in [0.15, 0.4, 0.6, 0.8, 1.0]:
						var depth: float = _get_depth(mesh.mesh, to_mesh * Vector3(x * WardenBody.PLATE_WIDTHS[i % 4], -y * length, 0.0))
						if depth > worst["depth"]:
							worst = {"depth": depth, "in": "plate %d in limb %d" % [i, limbs.find(limb)]}
	return worst


func _name_of(solid: MeshInstance3D) -> String:
	for part: StringName in WardenBody._models:
		if WardenBody._models[part] == solid.mesh:
			return part
	return str(solid.get_parent().name)


## Less than 0 = that far outside, about.
func _get_depth(mesh: Mesh, at: Vector3) -> float:
	if mesh is SphereMesh:
		return (mesh as SphereMesh).radius - at.length()
	if mesh is CylinderMesh:
		var cone := mesh as CylinderMesh
		var share: float = clampf(at.y / cone.height + 0.5, 0.0, 1.0)
		return minf(cone.height * 0.5 - absf(at.y), lerpf(cone.bottom_radius, cone.top_radius, share) - Vector2(at.x, at.z).length())
	if mesh is ArrayMesh:
		if not _models.has(mesh):
			_models[mesh] = Model.new(mesh)
		return _models[mesh].get_depth(at)
	var half: Vector3 = mesh.get_aabb().size * 0.5
	return minf(minf(half.x - absf(at.x), half.y - absf(at.y)), half.z - absf(at.z))
