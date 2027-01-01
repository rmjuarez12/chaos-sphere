class_name Wreckage
extends Node3D
## What an Avalanche leaves of a stage: as it comes past, rails are smashed to pieces, loose
## things are gone, trees and cabins on the islands nearby topple and sink into the snow,
## and floors in the group "collapses" break off and hang down. Blocks, planks, trees and
## bits of rail stick out of the snow on its way. It stays like that once the ball has
## escaped; if it was caught, all of it stands there again.
## Everything depends only on how far the avalanche has been (see Chase.get_passed()).
## Leave the node at the origin.

## How far it goes on past something until that has come to rest.
const FALL_WAY: float = 9.0
const PIECE_LENGTH: float = 2.6

@export var chase: Chase
## Their children are what can be wrecked.
@export var watched: Array[Node3D] = []
## Measured from the middle of the way.
@export_range(1.0, 100.0, 0.5, "suffix:m") var reach: float = 27.0
@export var wreck_seed: int = 3

@export_group("Debris")
## From one thing that sticks out of the snow on the way to the next.
@export_range(0.5, 20.0, 0.1, "suffix:m") var debris_spacing: float = 2.6
@export var tree_scene: PackedScene
@export var ice_material: Material
@export var wood_material: Material
@export var snow_material: Material

## One thing and what becomes of it.
class Wreck:
	var thing: Node3D
	var place: float  # along the way
	var home: Transform3D
	var ruin: Transform3D
	var layer: int = 0
	## It is only there before, or only after.
	var is_gone: bool = false
	var is_debris: bool = false

var _wrecks: Array[Wreck] = []
var _random := RandomNumberGenerator.new()
var _passed: float = -1.0
var _safe_at: float = 0.0


func _ready() -> void:
	assert(chase != null, "Wreckage: 'chase' is not assigned.")
	# Also in a ChaseFinale, which pauses the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_random.seed = wreck_seed
	_safe_at = chase.way.get_baked_length() - chase.plunge
	# The posts between the rails come a moment later (see RailPosts).
	await get_tree().process_frame
	for parent: Node3D in watched:
		for child: Node in parent.get_children():
			if child is Node3D:
				_look_at_thing(child as Node3D)
	_scatter_debris()
	_passed = -1.0


func _process(_delta: float) -> void:
	if not is_instance_valid(chase):
		return
	var passed: float = chase.get_passed()
	if is_equal_approx(passed, _passed):
		return
	_passed = passed
	for wreck: Wreck in _wrecks:
		_show_wreck(wreck, clampf((passed - wreck.place) / FALL_WAY, 0.0, 1.0))


func _show_wreck(wreck: Wreck, share: float) -> void:
	var thing: Node3D = wreck.thing
	if wreck.is_debris:
		thing.visible = share > 0.3
	elif wreck.is_gone:
		thing.visible = share < 0.3
	else:
		# It takes a moment to give way, then falls faster and faster.
		thing.transform = wreck.home if share <= 0.0 else wreck.home.interpolate_with(wreck.ruin, share * share)
	if thing is CollisionObject3D:
		# Solid again once it has come to rest: with Pip one can fly back to it.
		var is_there: bool = share >= 1.0 if wreck.is_debris else (share <= 0.0 or (share >= 1.0 and not wreck.is_gone))
		(thing as CollisionObject3D).collision_layer = wreck.layer if is_there else 0


func _look_at_thing(thing: Node3D) -> void:
	var offset: float = _get_end(thing)
	var beside: Vector3 = (thing.global_position - chase.way.sample_baked(chase.way.get_closest_offset(thing.global_position))) * Vector3(1.0, 0.0, 1.0)
	if offset >= _safe_at - 0.1 and not thing.is_in_group(SnowWake.COLLAPSING_GROUP) and not thing is GuardRail or beside.length() > reach:
		return
	if thing.is_in_group(SnowWake.COLLAPSING_GROUP):
		_add(thing, offset).ruin = _get_collapsed(thing)
	elif thing is GuardRail:
		if thing.global_position.distance_to(chase.way.sample_baked(offset)) < 30.0 and chase.way.get_closest_offset(thing.global_position) < _safe_at - 0.1:
			_add(thing, offset).is_gone = true
			if not _is_on_collapsing(thing as GuardRail):
				_smash_rail(thing as GuardRail)
	elif thing is Bumper or thing is ThinIce or thing is Snowman or thing is CampSled or thing is Campfire or thing is CampLantern or thing is MeshInstance3D:
		_add(thing, offset).is_gone = true
	elif thing is SnowPine or thing is CampFlag or thing is IceCrystals:
		# A few are snapped off and carried away.
		if thing is SnowPine and _random.randf() < 0.2:
			_add(thing, offset).is_gone = true
		else:
			_add(thing, offset).ruin = _topple(thing, offset, _random.randf_range(38.0, 84.0), _random.randf_range(0.1, 0.5))
			_heap_snow(thing.global_position, offset, _random.randf_range(0.9, 1.5))
	elif thing is LogCabin or thing is CampTent:
		_add(thing, offset).ruin = _topple(thing, offset, _random.randf_range(14.0, 27.0), _random.randf_range(0.8, 1.2))
		for _i: int in 4:
			_heap_snow(thing.global_position + Vector3(_random.randf_range(-3.0, 3.0), 0.0, _random.randf_range(-3.0, 3.0)), offset, _random.randf_range(1.2, 2.1))


func _add(thing: Node3D, offset: float) -> Wreck:
	var wreck := Wreck.new()
	wreck.thing = thing
	wreck.place = offset
	wreck.home = thing.transform
	wreck.ruin = thing.transform
	if thing is CollisionObject3D:
		wreck.layer = (thing as CollisionObject3D).collision_layer
	_wrecks.append(wreck)
	# It moves with the frames, and a finale may set it back at once.
	thing.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return wreck


## How far along the way the far end of it is: nothing ahead of the front may change.
func _get_end(thing: Node3D) -> float:
	var offset: float = chase.way.get_closest_offset(thing.global_position)
	if &"length" in thing:
		offset = maxf(offset, chase.way.get_closest_offset(thing.to_global(Vector3(0.0, 0.0, -float(thing.get(&"length"))))))
	return offset


## Over, the way the snow went, round its foot, and into the snow.
func _topple(thing: Node3D, offset: float, angle: float, sink: float) -> Transform3D:
	var axis: Vector3 = Vector3.UP.cross(_get_ahead(offset)).normalized().rotated(Vector3.UP, _random.randf_range(-0.7, 0.7))
	return Transform3D(Basis(axis, deg_to_rad(angle)) * thing.transform.basis, thing.transform.origin + Vector3.DOWN * sink)


## It hangs down from where it began, a little askew.
func _get_collapsed(thing: Node3D) -> Transform3D:
	return thing.transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-_random.randf_range(32.0, 44.0))) * Basis(Vector3.BACK, deg_to_rad(_random.randf_range(6.0, 14.0))), Vector3.DOWN * 0.6)


## Along a floor that breaks away: the rail goes down with it.
func _is_on_collapsing(rail: GuardRail) -> bool:
	var middle: Vector3 = rail.to_global(Vector3(0.0, 0.0, -rail.length * 0.5))
	for node: Node in get_tree().get_nodes_in_group(SnowWake.COLLAPSING_GROUP):
		var floor_piece := node as Node3D
		var length: float = floor_piece.get(&"length")
		if middle.distance_to(floor_piece.to_global(Vector3(0.0, 0.0, -length * 0.5))) < float(floor_piece.get(&"width")) * 0.5 + 2.0:
			return true
	return false


## Pieces of it lean outwards where it stood, with gaps in between.
func _smash_rail(rail: GuardRail) -> void:
	var count: int = maxi(roundi(rail.length / PIECE_LENGTH), 1)
	for i: int in count:
		if _random.randf() < 0.45:
			continue
		var length: float = rail.length / count * _random.randf_range(0.6, 0.95)
		var size := Vector3(rail.thickness, rail.height * _random.randf_range(0.75, 1.0), length)
		var middle: Vector3 = rail.to_global(Vector3(0.0, rail.height * 0.4, -(i + 0.5) * rail.length / count))
		var turn := Basis.from_euler(Vector3(_random.randf_range(-0.25, 0.25), _random.randf_range(-0.35, 0.35), _random.randf_range(-0.9, 0.9)))
		_add_box(size, Transform3D(rail.global_basis.orthonormalized() * turn, middle), rail.get_look(), _get_end(rail))


func _scatter_debris() -> void:
	var offset: float = 8.0
	while offset < _safe_at - 3.0:
		offset += debris_spacing * _random.randf_range(0.5, 1.5)
		var ahead: Vector3 = _get_ahead(offset)
		var across: float = _random.randf_range(-4.2, 4.2)
		var place: Vector3 = chase.way.sample_baked(offset) + ahead.cross(Vector3.UP).normalized() * across + Vector3.UP * _random.randf_range(0.7, 1.3)
		if not _has_floor(offset):
			continue
		var turn := Basis.from_euler(Vector3(_random.randf_range(-0.9, 0.9), _random.randf_range(0.0, TAU), _random.randf_range(-0.9, 0.9)))
		var kind: float = _random.randf()
		if kind < 0.4:
			var size: float = _random.randf_range(0.7, 1.7)
			_add_box(Vector3(size * 1.3, size * 0.8, size), Transform3D(turn, place), ice_material, offset)
		elif kind < 0.72:
			_add_box(Vector3(_random.randf_range(0.25, 0.45), 0.14, _random.randf_range(2.0, 3.6)), Transform3D(turn, place + Vector3.UP * 0.5), wood_material, offset)
		elif tree_scene != null:
			var tree: Node3D = tree_scene.instantiate()
			tree.transform = Transform3D(Basis(Vector3.UP.cross(ahead).normalized().rotated(Vector3.UP, _random.randf_range(-1.0, 1.0)), _random.randf_range(0.6, 1.35)), place + Vector3.DOWN * 0.9)
			add_child(tree)
			_hide_until(tree, offset)


func _heap_snow(middle: Vector3, offset: float, size: float) -> void:
	var heap := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 1.1
	mesh.radial_segments = 16
	mesh.rings = 8
	mesh.material = snow_material
	heap.mesh = mesh
	var place := Transform3D(Basis(Vector3.UP, _random.randf() * TAU), middle)
	_hide_until(_make_solid(heap, place), offset)


func _add_box(size: Vector3, place: Transform3D, material: Material, offset: float) -> void:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	box.mesh = mesh
	box.set_instance_shader_parameter(&"half_size", size * 0.5)
	_hide_until(_make_solid(box, place), offset)


func _make_solid(drawn: MeshInstance3D, place: Transform3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = StagePiece.STAGE_LAYER
	body.collision_mask = 0
	body.transform = place
	var shape := CollisionShape3D.new()
	shape.shape = drawn.mesh.create_convex_shape()
	body.add_child(shape)
	body.add_child(drawn)
	add_child(body)
	return body


func _hide_until(thing: Node3D, offset: float) -> void:
	thing.visible = false
	_add(thing, offset).is_debris = true


func _get_ahead(offset: float) -> Vector3:
	var way: Curve3D = chase.way
	return ((way.sample_baked(minf(offset + 1.0, way.get_baked_length())) - way.sample_baked(maxf(offset - 1.0, 0.0))) * Vector3(1.0, 0.0, 1.0)).normalized()


## Not over a gap, or over what breaks away.
func _has_floor(offset: float) -> bool:
	var here: Vector3 = chase.way.sample_baked(offset)
	for parent: Node3D in watched:
		for child: Node in parent.get_children():
			if not &"length" in child or child is GuardRail or child.is_in_group(SnowWake.COLLAPSING_GROUP):
				continue
			if child is HalfPipe and here.distance_to((child as Node3D).global_position) < 32.0:
				return true
			var local: Vector3 = (child as Node3D).to_local(here)
			if absf(local.x) < 3.0 and local.z < 0.5 and local.z > -float(child.get(&"length")) - 0.5 and absf(local.y) < float(child.get(&"length")) * 0.4 + 1.0:
				return true
	return false
