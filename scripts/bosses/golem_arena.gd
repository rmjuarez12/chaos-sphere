@tool
class_name GolemArena
extends RoundFloor
## The round floor in front of the LavaGolem. In its rage it smashes the edge off on both
## sides (local +X and -X): those pieces crack, tip over and sink, and the floor is
## narrower there until restore().

## What breaks off covers this much to either side of local +X and -X.
const PIECE_ANGLE: float = deg_to_rad(50.0)
## And breaks apart along these lines (degrees), three pieces on each side.
const SPLITS: Array[float] = [-50.0, -17.0, 20.0, 50.0]
## Teeth along the break, from one end to the other.
const RIM_STEPS: int = 24
## They reach this much further out than `broken_radius`, at most.
const TOOTH_LENGTH: float = 0.6
const SINK_TIME: float = 1.5
const STEPS: int = 10
const HOT := Color(1.0, 0.5, 0.1)
const CRACK_DARK := Color(0.2, 0.08, 0.11)
## How far down the corners of a broken face are, as a share of the thickness, and how far
## back they may be (metres). Never further out than the floor's edge, which is what holds.
const FACE_ROWS: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.08, 0.05), Vector2(0.3, 0.4), Vector2(0.62, 0.3), Vector2(1.0, 0.65)]
const BROKEN_STONE: Shader = preload("res://materials/broken_stone.gdshader")

@export_range(1.0, 50.0, 0.1, "suffix:m") var broken_radius: float = 6.5

var is_broken: bool = false


## One side of the floor, where it comes apart. Places are (x, z).
class Break:
	## Along the floor that stays.
	var rim := PackedVector2Array()
	## Which of those the splits start at.
	var starts: Array[int] = []
	## From there out to the edge. The first and the last one are the ends of the break.
	var splits: Array[PackedVector2Array] = []

	## All along the floor that stays, from edge to edge.
	func get_way() -> PackedVector2Array:
		var into: PackedVector2Array = splits[0].duplicate()
		into.reverse()
		return into + rim.slice(1) + splits[-1].slice(1)


class Piece:
	var body: MeshInstance3D
	## Out from the middle.
	var out: Vector3


var _whole_parts: Array[Node] = []
var _broken_parts: Array[Node] = []
var _pieces: Array[Piece] = []
var _crack_paint: StandardMaterial3D
var _stone: ShaderMaterial
## Of the floor that stays (x, z).
var _outline := PackedVector2Array()
## Since they broke off.
var _time: float = INF


func _ready() -> void:
	super()
	set_physics_process(false)


func _build() -> void:
	super()
	_whole_parts = _generated_nodes.duplicate()
	_broken_parts.clear()
	_pieces.clear()
	_crack_paint = StandardMaterial3D.new()
	_crack_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_crack_paint.albedo_color = HOT
	if Engine.is_editor_hint():
		return
	_stone = ShaderMaterial.new()
	_stone.shader = BROKEN_STONE
	# The tiles stay on a piece as it goes, but start where the floor has them.
	var piece_paint: Material = _material().duplicate()
	if piece_paint is ShaderMaterial:
		(piece_paint as ShaderMaterial).set_shader_parameter(&"world_space", false)
	var trim: Material = (_whole_parts[-1] as MeshInstance3D).mesh.surface_get_material(0)
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var breaks: Array[Break] = []
	for middle: float in [PI * 0.5, PI * 1.5]:
		breaks.append(_create_break(middle, random))
	# What stays is one floor: a break on both sides, and a smooth edge in between, toward
	# the golem and the gate.
	_outline.clear()
	var is_rough: Array[bool] = []
	for index: int in 2:
		var way: PackedVector2Array = breaks[index].get_way()
		for step: int in way.size() - 1:
			_outline.append(way[step])
			is_rough.append(true)
		var from: float = _angle_of(way[-1])
		var to: float = from + fposmod(_angle_of(breaks[1 - index].get_way()[0]) - from, TAU)
		for step: int in STEPS * 2:
			_outline.append(_flat(lerpf(from, to, step / (STEPS * 2.0)), radius))
			is_rough.append(false)
		_add_broken_line(from, to, radius, trim)
		_add_solid_sector(from, to)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = _create_slab(_outline, is_rough, _material())
	_add_generated(floor_mesh)
	_broken_parts.append(floor_mesh)
	var middle_shape := CylinderShape3D.new()
	middle_shape.radius = broken_radius
	middle_shape.height = thickness
	_add_solid(middle_shape, Vector3.DOWN * thickness * 0.5)
	for side: Break in breaks:
		_add_teeth(side)
		_add_floor_cracks(side.rim, random)
		_add_crack(side.rim)
		for split: PackedVector2Array in side.splits:
			_add_crack(split)
		for index: int in SPLITS.size() - 1:
			_add_piece(side, index, piece_paint, trim)
	for node: Node in _broken_parts:
		_switch(node, false)
	set_crack(0.0)


## 0 = whole, 1 = about to break off.
func set_crack(share: float) -> void:
	for node: Node in _generated_nodes:
		if node.has_meta(&"crack"):
			(node as Node3D).visible = share > 0.0 and not is_broken
			(node as Node3D).scale.y = 1.0
	if _crack_paint != null:
		_crack_paint.albedo_color = Color(0.35, 0.05, 0.03).lerp(HOT, share)


func break_off() -> void:
	if is_broken:
		return
	is_broken = true
	set_crack(0.0)
	_crack_paint.albedo_color = HOT
	for node: Node in _whole_parts:
		_switch(node, false)
	for node: Node in _broken_parts:
		_switch(node, true)
	for piece: Piece in _pieces:
		piece.body.transform = Transform3D.IDENTITY
		piece.body.show()
	_time = 0.0
	set_physics_process(true)


func restore() -> void:
	set_physics_process(false)
	if not is_broken:
		set_crack(0.0)
		return
	is_broken = false
	for node: Node in _whole_parts:
		_switch(node, true)
	for node: Node in _broken_parts:
		_switch(node, false)
	for piece: Piece in _pieces:
		piece.body.hide()
	set_crack(0.0)


## How far a place (local) is from the edge; less than 0 = beyond it.
## `as_if_broken`: also where a piece is only about to go.
func get_margin(place: Vector3, as_if_broken: bool = false) -> float:
	var flat := Vector2(place.x, place.z)
	if (is_broken or as_if_broken) and is_on_piece(place, false):
		return broken_radius - flat.length()
	return radius - flat.length()


## Where the edge breaks off, or has. `has_to_be_out`: and not further in.
func is_on_piece(place: Vector3, has_to_be_out: bool = true) -> bool:
	var flat := Vector2(place.x, place.z)
	return absf(flat.y) < absf(flat.x) * tan(PIECE_ANGLE) and (not has_to_be_out or flat.length() > broken_radius)


func _physics_process(delta: float) -> void:
	_time += delta
	var share: float = minf(_time / SINK_TIME, 1.0)
	for index: int in _pieces.size():
		var piece: Piece = _pieces[index]
		# They tip outward around their inner edge, and go under.
		var axis: Vector3 = Vector3.UP.cross(piece.out).normalized()
		var hinge: Vector3 = piece.out * broken_radius
		var turn := Basis(axis, (0.5 + 0.15 * (index % 2)) * share * share)
		piece.body.transform = Transform3D(turn, hinge - turn * hinge + piece.out * 0.8 * share + Vector3.DOWN * 7.0 * share * share)
	if share >= 1.0:
		for piece: Piece in _pieces:
			piece.body.hide()
		set_physics_process(false)


func _around(angle: float) -> Vector3:
	return Vector3(sin(angle), 0.0, cos(angle))


func _switch(node: Node, on: bool) -> void:
	if node is CollisionShape3D:
		(node as CollisionShape3D).set_deferred(&"disabled", not on)
	elif node is Node3D:
		(node as Node3D).visible = on


func _flat(angle: float, out: float) -> Vector2:
	return Vector2(sin(angle), cos(angle)) * out


func _angle_of(place: Vector2) -> float:
	return atan2(place.x, place.y)


func _to_3d(place: Vector2, depth: float = 0.0) -> Vector3:
	return Vector3(place.x, -depth, place.y)


# ---- The break

func _create_break(middle: float, random: RandomNumberGenerator) -> Break:
	var result := Break.new()
	for split: float in SPLITS:
		result.starts.append(roundi((deg_to_rad(split) + PIECE_ANGLE) / (PIECE_ANGLE * 2.0) * RIM_STEPS))
	for step: int in RIM_STEPS + 1:
		var is_end: bool = step == 0 or step == RIM_STEPS
		# Big bites and small ones, and some teeth next to each other.
		var out: float = 0.0 if is_end else random.randf_range(0.0, 0.2) if random.randf() < 0.5 else random.randf_range(0.3, TOOTH_LENGTH)
		var along: float = step if is_end else step + random.randf_range(-0.35, 0.35)
		result.rim.append(_flat(middle - PIECE_ANGLE + along / RIM_STEPS * PIECE_ANGLE * 2.0, broken_radius + out))
	for index: int in SPLITS.size():
		var from: Vector2 = result.rim[result.starts[index]]
		var angle: float = _angle_of(from)
		var line := PackedVector2Array([from])
		for step: int in range(1, 5):
			var out: float = lerpf(from.length(), radius, step / 4.0)
			var aside: float = random.randf_range(-0.3, 0.3)
			# The floor that stays only gets larger.
			if index == 0:
				aside = random.randf_range(0.05, 0.45)
			elif index == SPLITS.size() - 1:
				aside = -random.randf_range(0.05, 0.45)
			line.append(_flat(angle + aside / out, out))
		result.splits.append(line)
	return result


func _add_piece(side: Break, index: int, paint: Material, trim: Material) -> void:
	var inner: PackedVector2Array = side.rim.slice(side.starts[index], side.starts[index + 1] + 1)
	var back: PackedVector2Array = side.splits[index].duplicate()
	back.reverse()
	var way: PackedVector2Array = back + inner.slice(1) + side.splits[index + 1].slice(1)
	var outline := PackedVector2Array()
	var is_rough: Array[bool] = []
	for step: int in way.size() - 1:
		outline.append(way[step])
		is_rough.append(true)
	var from: float = _angle_of(way[0])
	var to: float = from + wrapf(_angle_of(way[-1]) - from, -PI, PI)
	for step: int in STEPS:
		outline.append(_flat(lerpf(to, from, float(step) / STEPS), radius))
		is_rough.append(false)
	var piece := Piece.new()
	piece.out = _around((from + to) * 0.5)
	piece.body = MeshInstance3D.new()
	piece.body.mesh = _create_slab(outline, is_rough, paint)
	# Its tiles are counted from here, so that they start out in line with the others.
	piece.body.set_instance_shader_parameter(&"half_size", Vector3(1000.0 + fposmod(global_position.x, 4.0), 1000.0, 1000.0 + fposmod(global_position.z, 4.0)))
	piece.body.add_child(_create_arc(from, to, radius, trim))
	_add_generated(piece.body)
	piece.body.hide()
	_pieces.append(piece)


## Solid shapes of the floor that stays, beyond its round middle.
func _add_teeth(side: Break) -> void:
	for step: int in side.rim.size() - 1:
		var a: Vector2 = side.rim[step]
		var b: Vector2 = side.rim[step + 1]
		_add_solid_prism([a, b, b.normalized() * (broken_radius - 0.7), a.normalized() * (broken_radius - 0.7)])
	for end: int in [0, -1]:
		var line: PackedVector2Array = side.splits[end]
		var inward: float = -0.08 if end == 0 else 0.08
		for step: int in line.size() - 1:
			_add_solid_prism([line[step], line[step + 1], _flat(_angle_of(line[0]) + inward, line[step + 1].length()), _flat(_angle_of(line[0]) + inward, line[step].length())])


func _add_solid_sector(from: float, to: float) -> void:
	var places: Array[Vector2] = [Vector2.ZERO]
	# The teeth reach beyond the straight line to the middle.
	var end: float = PI * 0.5 - PIECE_ANGLE
	var middle: float = (from + to) * 0.5
	for step: int in STEPS + 1:
		places.append(_flat(middle + lerpf(-end, end, float(step) / STEPS), radius))
	_add_solid_prism(places)


func _add_solid_prism(places: Array[Vector2]) -> void:
	var points := PackedVector3Array()
	for place: Vector2 in places:
		points.append(_to_3d(place))
		points.append(_to_3d(place, thickness))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_solid(shape, Vector3.ZERO)


func _add_solid(shape: Shape3D, at: Vector3) -> void:
	var solid := CollisionShape3D.new()
	solid.shape = shape
	solid.position = at
	_add_generated(solid)
	_broken_parts.append(solid)


## Thin dark cracks that run on into the floor, from the deepest bites.
func _add_floor_cracks(rim: PackedVector2Array, random: RandomNumberGenerator) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step: int in range(1, rim.size() - 1):
		if rim[step].length() > minf(rim[step - 1].length(), rim[step + 1].length()):
			continue
		var at: Vector2 = rim[step]
		var half: float = 0.07
		for part: int in 3:
			var next: Vector2 = at - at.normalized().rotated(random.randf_range(-0.7, 0.7)) * random.randf_range(0.25, 0.55)
			var next_half: float = half - 0.0233
			var across: Vector3 = _to_3d((next - at).normalized().orthogonal())
			_add_quad(surface, _to_3d(at) - across * half, _to_3d(at) + across * half, _to_3d(next) + across * next_half, _to_3d(next) - across * next_half, Vector3.UP)
			at = next
			half = next_half
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = CRACK_DARK
	surface.set_material(paint)
	var cracks := MeshInstance3D.new()
	cracks.mesh = surface.commit()
	cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cracks.position.y = 0.02
	_add_generated(cracks)
	_broken_parts.append(cracks)


## A thick plate. `is_rough`: for each corner, whether the side from there to the next one
## is broken instead of smooth.
func _create_slab(outline: PackedVector2Array, is_rough: Array[bool], paint: Material) -> ArrayMesh:
	var smooth := SurfaceTool.new()
	smooth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rough := SurfaceTool.new()
	rough.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	for index: int in range(0, corners.size(), 3):
		var a: Vector2 = outline[corners[index]]
		var b: Vector2 = outline[corners[index + 1]]
		var c: Vector2 = outline[corners[index + 2]]
		_add_triangle(smooth, _to_3d(a), _to_3d(b), _to_3d(c), Vector3.UP)
		_add_triangle(smooth, _to_3d(a, thickness), _to_3d(b, thickness), _to_3d(c, thickness), Vector3.DOWN)
	var count: int = outline.size()
	var turn: float = 1.0 if Geometry2D.is_polygon_clockwise(outline) else -1.0
	var outward := PackedVector2Array()
	for index: int in count:
		outward.append((outline[(index + 1) % count] - outline[index]).normalized().orthogonal() * turn)
	if Geometry2D.is_point_in_polygon((outline[0] + outline[1]) * 0.5 + outward[0] * 0.01, outline):
		for index: int in count:
			outward[index] = -outward[index]
	# Each broken corner goes back a bit differently at each depth; where a smooth side
	# begins it can't.
	var random := RandomNumberGenerator.new()
	random.seed = count
	var rows: Array[PackedVector3Array] = []
	for row: Vector2 in FACE_ROWS:
		var line := PackedVector3Array()
		for index: int in count:
			var place: Vector2 = outline[index]
			var back: float = random.randf() * row.y
			if is_rough[index] and is_rough[index - 1]:
				place -= (outward[index] + outward[index - 1]).normalized() * back
			line.append(_to_3d(place, row.x * thickness))
		rows.append(line)
	for index: int in count:
		var next: int = (index + 1) % count
		var out: Vector3 = _to_3d(outward[index])
		if not is_rough[index]:
			_add_quad(smooth, rows[0][index], rows[-1][index], rows[-1][next], rows[0][next], out)
			continue
		for row: int in rows.size() - 1:
			_add_triangle(rough, rows[row][index], rows[row + 1][index], rows[row][next], out, true)
			_add_triangle(rough, rows[row][next], rows[row + 1][index], rows[row + 1][next], out, true)
	smooth.set_material(paint)
	rough.set_material(_stone)
	return rough.commit(smooth.commit())


func _add_broken_line(from: float, to: float, at_radius: float, paint: Material) -> void:
	var line: MeshInstance3D = _create_arc(from, to, at_radius, paint)
	_add_generated(line)
	_broken_parts.append(line)


## Shows where it is about to break.
func _add_crack(way: PackedVector2Array) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step: int in way.size() - 1:
		_add_stroke(surface, _to_3d(way[step]), _to_3d(way[step + 1]), 0.1)
	surface.set_material(_crack_paint)
	var crack := MeshInstance3D.new()
	crack.mesh = surface.commit()
	crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crack.set_meta(&"crack", true)
	_add_generated(crack)
	crack.position.y = 0.025
	crack.hide()


func _add_stroke(surface: SurfaceTool, from: Vector3, to: Vector3, half: float) -> void:
	var across: Vector3 = (to - from).normalized().cross(Vector3.UP) * half
	_add_quad(surface, from - across, from + across, to + across, to - across, Vector3.UP)


## A strip along the edge, a bit above and around it.
func _create_arc(from: float, to: float, at_radius: float, paint: Material) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 24
	for step in steps:
		var a: Vector3 = _around(lerpf(from, to, float(step) / steps))
		var b: Vector3 = _around(lerpf(from, to, float(step + 1) / steps))
		var high: Vector3 = Vector3.UP * 0.02
		var low: Vector3 = Vector3.DOWN * 0.09
		var outer: float = at_radius + 0.03
		_add_quad(surface, a * (at_radius - EDGE_WIDTH) + high, a * outer + high, b * outer + high, b * (at_radius - EDGE_WIDTH) + high, Vector3.UP)
		_add_quad(surface, a * outer + high, a * outer + low, b * outer + low, b * outer + high, a)
	surface.set_material(paint)
	var line := MeshInstance3D.new()
	line.mesh = surface.commit()
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return line


## Whichever way around the corners come, it faces along the normal.
func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	_add_triangle(surface, a, b, c, normal)
	_add_triangle(surface, a, c, d, normal)


## `is_facet`: it's lit the way it really faces, and the normal only tells which side is out.
func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, is_facet: bool = false) -> void:
	var facing: Vector3 = (c - a).cross(b - a)
	var is_right: bool = facing.dot(normal) >= 0.0
	surface.set_normal(facing.normalized() * (1.0 if is_right else -1.0) if is_facet else normal)
	for corner: Vector3 in ([a, b, c] if is_right else [a, c, b]):
		surface.add_vertex(corner)
