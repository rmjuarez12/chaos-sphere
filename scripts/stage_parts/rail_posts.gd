class_name RailPosts
extends RefCounted
## Puts a post wherever two GuardRails meet, in a corner or where a ramp begins, and
## makes the rails end exactly there, whether they were a bit too long or too short.
## Without it their caps stick through each other or leave a step. Only for looks:
## the ball rolls along the rails themselves, so it never bumps into a post.

## Ends this close to each other meet: seen from above, and up or down.
const REACH: float = 0.45
const RISE: float = 0.4
## Ends up to this far apart still belong together: too narrow for the ball anyway.
const WIDEST_GAP: float = 0.95
## A low rail that ends at a wall much higher than itself needs no post.
const MOST_DIFFERENCE: float = 0.6
## Wider than the rail and than its cap, to cover both.
const BODY_OVERHANG: float = 0.08
const CAP_OVERHANG: float = 0.13
const CAP_HEIGHT: float = 0.16
## The cap ends this far above those of the rails.
const CAP_RISE: float = 0.07
## Into the floor.
const SINK: float = 0.06
## Closer to another post than this, one is enough.
const SPACING: float = 0.5
const DONE := &"has_rail_posts"
## What the balustrade's "cap" is for a wall without arches.
const PLAIN: float = 0.25


## For all rails with the same parent, once. `are_loose`: each post belongs to one of its
## rails, and goes wherever that goes, e.g. where the way falls apart.
static func add_to(parent: Node, are_loose: bool = false) -> void:
	if parent == null or parent.has_meta(DONE):
		return
	parent.set_meta(DONE, true)
	var rails: Array[GuardRail] = []
	for child: Node in parent.get_children():
		if child is GuardRail:
			rails.append(child)
	var posts: Array[Dictionary] = []
	for i: int in rails.size():
		for j: int in range(i + 1, rails.size()):
			_join(rails[i], rails[j], posts)
	var bits: Array[Dictionary] = []
	for i: int in rails.size():
		for j: int in range(i + 1, rails.size()):
			_close_gap(rails[i], rails[j], posts, bits)
	_fit(posts)
	if are_loose:
		for post: Dictionary in posts:
			_draw(post["rail"], post["material"], [post], [])
		for bit: Dictionary in bits:
			_draw(bit["rail"], bit["material"], [], [bit])
		return
	var by_material: Dictionary[Material, Array] = {}
	for post: Dictionary in posts:
		by_material.get_or_add(post["material"], []).append(post)
	for material: Material in by_material:
		_draw(parent, material, by_material[material], bits.filter(func(bit: Dictionary) -> bool: return bit["material"] == material))


## Adds a post for every place where these two meet.
static func _join(a: GuardRail, b: GuardRail, posts: Array[Dictionary]) -> void:
	var reach: float = a.length + b.length + 1.0
	if a.position.distance_squared_to(b.position) > reach * reach or absf(a.height - b.height) > MOST_DIFFERENCE:
		return
	for a_end: Vector3 in _get_ends(a):
		for b_end: Vector3 in _get_ends(b):
			if _is_near(a_end, b_end):
				var post: Dictionary = _add_post(a, b, a_end, b_end, posts)
				_tie(a, a_end, post)
				_tie(b, b_end, post)
	# One that ends at the side of the other.
	for pair: Array in [[a, b], [b, a]]:
		for end: Vector3 in _get_ends(pair[0]):
			var other: Array[Vector3] = _get_ends(pair[1])
			var beside: Vector3 = Geometry3D.get_closest_point_to_segment(end, other[0], other[1])
			if _is_near(end, beside):
				_tie(pair[0], end, _add_post(pair[0], pair[1], end, beside, posts))


## For two ends that stop short of the corner, or lie next to each other, unless there
## is a post already.
static func _close_gap(a: GuardRail, b: GuardRail, posts: Array[Dictionary], bits: Array[Dictionary]) -> void:
	var reach: float = a.length + b.length + 1.0
	if a.position.distance_squared_to(b.position) > reach * reach or absf(a.height - b.height) > MOST_DIFFERENCE:
		return
	for a_end: Vector3 in _get_ends(a):
		for b_end: Vector3 in _get_ends(b):
			var apart: float = Vector2(a_end.x - b_end.x, a_end.z - b_end.z).length()
			if apart < REACH or apart > WIDEST_GAP or absf(a_end.y - b_end.y) > RISE or _has_post(a_end, posts) or _has_post(b_end, posts):
				continue
			var way_a := Vector2(a.basis.z.x, a.basis.z.z).normalized()
			var way_b := Vector2(b.basis.z.x, b.basis.z.z).normalized()
			if absf(way_a.dot(way_b)) < 0.94:
				var cross: Variant = Geometry2D.line_intersects_line(Vector2(a_end.x, a_end.z), way_a, Vector2(b_end.x, b_end.z), way_b)
				if cross == null or (cross as Vector2).distance_to(Vector2(a_end.x, a_end.z)) > WIDEST_GAP or (cross as Vector2).distance_to(Vector2(b_end.x, b_end.z)) > WIDEST_GAP:
					continue
				var corner := Vector3((cross as Vector2).x, (a_end.y + b_end.y) * 0.5, (cross as Vector2).y)
				var post: Dictionary = _add_post(a, b, corner, corner, posts)
				_tie(a, a_end, post)
				_tie(b, b_end, post)
			else:
				_add_post(a, b, a_end, a_end, posts)
				_add_post(a, b, b_end, b_end, posts)
				bits.append({"rail": a, "from": a_end, "to": b_end, "height": maxf(a.height, b.height), "thickness": a.thickness, "material": a.get_look()})


## This end of the rail goes into that post, unless it's in another one already.
static func _tie(rail: GuardRail, end: Vector3, post: Dictionary) -> void:
	var ends: Array[Vector3] = _get_ends(rail)
	var number: int = 0 if end.is_equal_approx(ends[0]) else 1
	for tie: Dictionary in post["ties"]:
		if tie["rail"] == rail and tie["end"] == number:
			return
	post["ties"].append({"rail": rail, "end": number})


## Every rail as long as it takes from post to post.
static func _fit(posts: Array[Dictionary]) -> void:
	var cuts: Dictionary[GuardRail, Vector2] = {}
	var is_done: Dictionary[String, bool] = {}
	for post: Dictionary in posts:
		var at: Vector3 = post["at"]
		for tie: Dictionary in post["ties"]:
			var rail: GuardRail = tie["rail"]
			var number: int = tie["end"]
			var key: String = "%d:%d" % [rail.get_instance_id(), number]
			if is_done.has(key):
				continue
			is_done[key] = true
			var way: Vector3 = -rail.basis.z.normalized()
			var flat := Vector3(way.x, 0.0, way.z)
			var further: float = (at - _get_ends(rail)[number]).dot(flat) / flat.length_squared()
			var cut: Vector2 = cuts.get(rail, Vector2.ZERO)
			cut[number] = further
			cuts[rail] = cut
	for rail: GuardRail in cuts:
		rail.fit(cuts[rail].x, cuts[rail].y)


static func _has_post(end: Vector3, posts: Array[Dictionary]) -> bool:
	return posts.any(func(post: Dictionary) -> bool:
		var at: Vector3 = post["at"]
		return Vector2(at.x - end.x, at.z - end.z).length() < REACH and end.y > float(post["bottom"]) - RISE and end.y < post["top"])


static func _add_post(a: GuardRail, b: GuardRail, a_end: Vector3, b_end: Vector3, posts: Array[Dictionary]) -> Dictionary:
	var at: Vector3 = (a_end + b_end) * 0.5
	var a_way := Vector2(a.basis.z.x, a.basis.z.z).normalized()
	var b_way := Vector2(b.basis.z.x, b.basis.z.z).normalized()
	if absf(a_way.dot(b_way)) < 0.94:
		# Where they would cross.
		var cross: Variant = Geometry2D.line_intersects_line(Vector2(a_end.x, a_end.z), a_way, Vector2(b_end.x, b_end.z), b_way)
		if cross != null and (cross as Vector2).distance_to(Vector2(at.x, at.z)) < REACH:
			at = Vector3((cross as Vector2).x, at.y, (cross as Vector2).y)
	# A ramp goes on up or down within the post.
	var steep: float = maxf(_get_steepness(a), _get_steepness(b)) * (maxf(a.thickness, b.thickness) * 0.5 + CAP_OVERHANG)
	var bottom: float = minf(a_end.y, b_end.y) - SINK - steep
	var top: float = maxf(a_end.y + a.height / a.basis.y.y, b_end.y + b.height / b.basis.y.y) + CAP_RISE + steep
	for post: Dictionary in posts:
		var place: Vector3 = post["at"]
		if Vector2(place.x - at.x, place.z - at.z).length() < SPACING and bottom < post["top"] and top > post["bottom"]:
			post["top"] = maxf(post["top"], top)
			post["bottom"] = minf(post["bottom"], bottom)
			return post
	var added: Dictionary = {"rail": a, "ties": [], "at": at, "bottom": bottom, "top": top, "way": a_way, "thickness": maxf(a.thickness, b.thickness), "material": a.get_look()}
	posts.append(added)
	return added


static func _get_steepness(rail: GuardRail) -> float:
	return absf(rail.basis.z.y) / rail.basis.y.y


static func _get_ends(rail: GuardRail) -> Array[Vector3]:
	return [rail.position, rail.transform * Vector3(0.0, 0.0, -rail.length)]


static func _is_near(a: Vector3, b: Vector3) -> bool:
	return absf(a.y - b.y) < RISE and Vector2(a.x - b.x, a.z - b.z).length() < REACH


## All of them in two meshes. `parent` is what holds the rails, or one of them.
static func _draw(parent: Node, material: Material, posts: Array, bits: Array) -> void:
	var bodies := SurfaceTool.new()
	var caps := SurfaceTool.new()
	bodies.begin(Mesh.PRIMITIVE_TRIANGLES)
	caps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	for post: Dictionary in posts:
		var at: Vector3 = post["at"]
		var way: Vector2 = post["way"]
		var turn := Basis(Vector3(way.y, 0.0, -way.x), Vector3.UP, Vector3(way.x, 0.0, way.y))
		var wide: float = post["thickness"]
		var from: float = post["bottom"]
		var to: float = float(post["top"]) - CAP_HEIGHT
		box.size = Vector3(wide + BODY_OVERHANG * 2.0, to - from, wide + BODY_OVERHANG * 2.0)
		MeshBuilder.append(bodies, box, Transform3D(turn, Vector3(at.x, (from + to) * 0.5, at.z)))
		box.size = Vector3(wide + CAP_OVERHANG * 2.0, CAP_HEIGHT, wide + CAP_OVERHANG * 2.0)
		MeshBuilder.append(caps, box, Transform3D(turn, Vector3(at.x, to + CAP_HEIGHT * 0.5, at.z)))
	for bit: Dictionary in bits:
		var from: Vector3 = bit["from"]
		var to: Vector3 = bit["to"]
		var long: float = Vector2(to.x - from.x, to.z - from.z).length()
		if long < 0.02:
			continue
		var tall: float = bit["height"]
		var turn := Basis.looking_at((to - from) * Vector3(1.0, 0.0, 1.0))
		var middle: Vector3 = (from + to) * 0.5
		# A hair thinner and lower than the rails, whose ends they touch.
		box.size = Vector3(float(bit["thickness"]) - 0.01, tall, long)
		MeshBuilder.append(bodies, box, Transform3D(turn, middle + Vector3.UP * tall * 0.5))
		box.size = Vector3(float(bit["thickness"]) + GuardRail.CAP_OVERHANG * 2.0 - 0.01, GuardRail.CAP_HEIGHT, long)
		MeshBuilder.append(caps, box, Transform3D(turn, middle + Vector3.UP * (tall + 0.005 - GuardRail.CAP_HEIGHT * 0.5)))
	for surface: SurfaceTool in [bodies, caps] as Array[SurfaceTool]:
		surface.set_material(material)
		var drawn := MeshInstance3D.new()
		drawn.name = "RailPosts" if surface == bodies else "RailPostCaps"
		drawn.mesh = surface.commit()
		drawn.set_instance_shader_parameter(&"cap", PLAIN if surface == bodies else 1.0)
		parent.add_child(drawn, true)
		if parent is GuardRail:
			drawn.transform = (parent as GuardRail).transform.affine_inverse()
