@tool
class_name SnappingPlant
extends Area3D
## Carnivorous plant that lies open on the floor, on a fixed rhythm: open, then a
## warning in which its jaws rise and tremble, then it snaps shut. A ball on it
## then is bitten, which costs HP (Level.fire_damage), and pops out upward at an
## angle, along local Z to whichever end is closer. Its jaws are always solid:
## the way across while it's open is along local Z, where they're low.
## Origin: middle, on the floor. The jaws are to the left and right of local Z.

## Emitted every time it bites the ball (hook for damage or effects).
signal bitten(ball: Ball)
## It snaps shut (hook for effects).
signal snapped

enum Phase { OPEN, WARNING, SHUT }

const OPEN_DEGREES: float = 5.0
const WARNING_DEGREES: float = 30.0
const SHUT_DEGREES: float = 79.0
## Degrees per second.
const SNAP_SPEED: float = 900.0
const OPEN_SPEED: float = 130.0
const WARNING_SPEED: float = 70.0
const SEGMENTS: int = 24
const RINGS: int = 8
const TEETH: int = 5
const LEAVES: int = 9
## Shape of the jaws, as shares of the radius.
const BULGE: float = 0.29
const EDGE_HEIGHT: float = 0.2
const LIP: float = 0.065
## The jaws are flatter while open, so that a ball can roll in.
const OPEN_FLATNESS: float = 0.65
## Pieces that a jaw's collision is made of.
const SLICES: int = 10

@export_range(0.5, 10.0, 0.05, "suffix:m") var radius: float = 2.0:
	set(value):
		radius = value
		_queue_rebuild()

@export_group("Rhythm")
@export_range(0.1, 20.0, 0.05, "suffix:s") var open_time: float = 2.0
@export_range(0.0, 5.0, 0.05, "suffix:s") var warning_time: float = 0.8
@export_range(0.1, 20.0, 0.05, "suffix:s") var shut_time: float = 1.2
## How far into the rhythm it starts, so that neighbours can take turns.
@export_range(0.0, 20.0, 0.05, "suffix:s") var start_time: float = 0.0

@export_group("Bite")
## Off = a ball can lie in its open jaws without touching them. Shut, it's always solid.
@export var has_solid_jaws: bool = true
## Speed the ball pops out at: ahead, and upward (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var spit_speed: float = 4.5
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var spit_up_speed: float = 10.0

@export_group("Look")
@export var mouth_material: Material = preload("res://materials/stages/plant_mouth.tres")
@export var skin_material: Material = preload("res://materials/stages/plant_skin.tres")
@export var lip_material: Material = preload("res://materials/stages/plant_lip.tres")
@export var leaf_material: Material = preload("res://materials/stages/plant_leaf.tres")
@export var teeth_material: Material = preload("res://materials/stages/plant_teeth.tres")

@export_group("Sound")
## Swap for any AudioStream, or clear it for none.
@export var snap_sound: AudioStream = preload("res://assets/audio/plant_snap.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var snap_volume_db: float = -9.0

var phase: Phase = Phase.OPEN
## Off = it snaps shut without hurting anybody.
var can_bite: bool = true
## For one that comes and goes: 0 = nothing to be seen yet, then a bud, then its leaves
## spread and it opens; 1 = grown. Only what you see grows; its shut pod is solid once it's
## grown.
var growth: float = 1.0
## Shut, it swells: 1 = the most (share, for whatever it's about to spit).
var swelling: float = 0.0

var _time: float = 0.0
var _jaw_degrees: float = OPEN_DEGREES
var _is_jaw_solid: bool = true
var _rebuild_queued: bool = false

@onready var _mouth: CollisionShape3D = $Mouth
@onready var _shut_shape: CollisionShape3D = $Solid/CollisionShape3D
@onready var _jaws: Array[MeshInstance3D] = [$Right, $Left]
@onready var _jaw_bodies: Array[AnimatableBody3D] = [$RightBody, $LeftBody]
@onready var _leaves: MeshInstance3D = $Leaves
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_is_jaw_solid = has_solid_jaws
	_rebuild()
	_time = start_time
	_shut_shape.disabled = true
	set_physics_process(not Engine.is_editor_hint())


## Wide open, at the beginning of its rhythm.
func start_over() -> void:
	_time = 0.0
	phase = Phase.OPEN
	_jaw_degrees = OPEN_DEGREES
	_shut_shape.set_deferred(&"disabled", true)
	_pose_jaws()


## Time until it snaps shut; 0 while it's shut.
func get_time_to_snap() -> float:
	return 0.0 if phase == Phase.SHUT else open_time + warning_time - _time


func _physics_process(delta: float) -> void:
	_time = fmod(_time + delta, open_time + warning_time + shut_time)
	var now := Phase.OPEN
	if _time >= open_time + warning_time:
		now = Phase.SHUT
	elif _time >= open_time:
		now = Phase.WARNING
	if now != phase:
		phase = now
		if phase == Phase.SHUT:
			_snap()
	_move_jaws(delta)
	# Shut, it's one solid pod, and otherwise its jaws are solid. Each only once
	# the ball is out of the way, so that it's never stuck inside.
	if phase != Phase.SHUT or growth < 0.95:
		_shut_shape.disabled = true
	elif _shut_shape.disabled and not _is_ball_in([_shut_shape]):
		_shut_shape.disabled = false
	if phase == Phase.SHUT:
		_set_jaws_solid(false)
	elif has_solid_jaws and not _is_jaw_solid and _jaw_degrees < WARNING_DEGREES and not _is_ball_in(_get_jaw_shapes()):
		_set_jaws_solid(true)


func _get_jaw_shapes() -> Array[CollisionShape3D]:
	var shapes: Array[CollisionShape3D] = []
	for body: AnimatableBody3D in _jaw_bodies:
		for child: Node in body.get_children():
			if child is CollisionShape3D and not child.is_queued_for_deletion():
				shapes.append(child as CollisionShape3D)
	return shapes


func _set_jaws_solid(is_solid: bool) -> void:
	if _is_jaw_solid == is_solid:
		return
	_is_jaw_solid = is_solid
	for shape: CollisionShape3D in _get_jaw_shapes():
		shape.disabled = not is_solid


func _is_ball_in(shapes: Array[CollisionShape3D]) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = collision_mask
	query.margin = 0.03
	for shape: CollisionShape3D in shapes:
		query.shape = shape.shape
		query.transform = shape.global_transform
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return true
	return false


func _snap() -> void:
	if snap_sound != null:
		_sound_player.stream = snap_sound
		_sound_player.volume_db = snap_volume_db
		_sound_player.play()
	snapped.emit()
	for body: Node3D in get_overlapping_bodies():
		# A held ball (game over, time over) can't be thrown.
		if can_bite and body is Ball and not (body as Ball).freeze:
			_bite(body as Ball)


func _bite(ball: Ball) -> void:
	var out: Vector3 = global_basis.z.normalized()
	if out.dot(ball.global_position - global_position) < 0.0:
		out = -out
	ball.linear_velocity = (out * spit_speed + Vector3.UP * spit_up_speed) * ball.knockback
	ball.take_hit()
	bitten.emit(ball)


func _move_jaws(delta: float) -> void:
	var wanted: float = OPEN_DEGREES
	var turn_speed: float = OPEN_SPEED
	if phase == Phase.WARNING:
		wanted = WARNING_DEGREES
		turn_speed = WARNING_SPEED
	elif phase == Phase.SHUT:
		wanted = SHUT_DEGREES
		turn_speed = SNAP_SPEED
	_jaw_degrees = move_toward(_jaw_degrees, wanted, turn_speed * delta)
	_pose_jaws()


func _pose_jaws() -> void:
	# Only what you see trembles and flashes, or it would shake the ball.
	var is_warning: bool = phase == Phase.WARNING
	var tremble: float = 4.0 * sin(_time * 55.0) if is_warning else 0.0
	var flatness: float = lerpf(OPEN_FLATNESS, 1.0, inverse_lerp(OPEN_DEGREES, SHUT_DEGREES, _jaw_degrees))
	var size: float = maxf(_overshoot(ease(clampf((growth - 0.08) / 0.67, 0.0, 1.0), -1.6)), 0.01)
	var bloom: float = smoothstep(0.45, 1.0, growth)
	var bulge := Vector3(1.0 + 0.16 * swelling, 1.0 - 0.1 * swelling, 1.0 + 0.1 * swelling) * size
	_leaves.scale = Vector3.ONE * maxf(_overshoot(ease(clampf((growth - 0.2) / 0.8, 0.0, 1.0), -1.4)), 0.01)
	for i: int in 2:
		_jaws[i].transform = _get_jaw_pose(i, lerpf(SHUT_DEGREES, _jaw_degrees, bloom) + tremble)
		_jaws[i].scale.y = lerpf(1.0, flatness, bloom)
		_jaws[i].position.y += 0.04  # clear of the leaves
		if bulge != Vector3.ONE:
			_jaws[i].transform = Transform3D(Basis.from_scale(bulge), Vector3.ZERO) * _jaws[i].transform
		_jaws[i].set_instance_shader_parameter(&"alarm", 0.5 + 0.5 * sin(_time * 27.5) if is_warning else 0.0)
		_jaw_bodies[i].transform = _get_jaw_pose(i, _jaw_degrees)


## 0 to 1, a bit too far in between.
func _overshoot(share: float) -> float:
	return 1.0 + 2.4 * pow(share - 1.0, 3.0) + 1.4 * pow(share - 1.0, 2.0)


## The right jaw is 0, the left one 1.
func _get_jaw_pose(jaw: int, degrees: float) -> Transform3D:
	var side := Basis.IDENTITY if jaw == 0 else Basis(Vector3.UP, PI)
	return Transform3D(side * Basis(Vector3.BACK, deg_to_rad(degrees)), side * Vector3(-0.02, 0.055, 0.0) * radius)


func _queue_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	var mouth := CylinderShape3D.new()
	mouth.radius = maxf(radius - 0.45, 0.2)  # the ball has to be well over it
	mouth.height = 0.8
	_mouth.shape = mouth
	_mouth.position.y = 0.5
	# Shut, it's narrow at the top and as long as it is wide.
	var solid := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for i: int in SEGMENTS + 1:
		var angle: float = PI * i / SEGMENTS
		for side: float in [-1.0, 1.0]:
			points.append(Vector3(side * radius * (0.2 + 0.18 * sin(angle)), sin(angle) * radius * 0.5, cos(angle) * radius * 0.92))
		points.append(Vector3(0.0, sin(angle) * radius, cos(angle) * radius))
	solid.points = points
	_shut_shape.shape = solid
	var jaw: ArrayMesh = _create_jaw()
	for instance: MeshInstance3D in _jaws:
		instance.mesh = jaw
	_leaves.mesh = _create_leaves()
	_pose_jaws()
	for i: int in 2:
		for child: Node in _jaw_bodies[i].get_children():
			_jaw_bodies[i].remove_child(child)
			child.queue_free()
		for points_of_piece: PackedVector3Array in _get_jaw_pieces():
			var piece := ConvexPolygonShape3D.new()
			piece.points = points_of_piece
			var collision := CollisionShape3D.new()
			collision.shape = piece
			collision.disabled = not _is_jaw_solid
			_jaw_bodies[i].add_child(collision)


## What an open jaw's collision is made of: its inside and lip, with a slope up to
## it from the leaves outside, and the fangs.
func _get_jaw_pieces() -> Array[PackedVector3Array]:
	var pieces: Array[PackedVector3Array] = []
	var flat := Vector3(1.0, OPEN_FLATNESS, 1.0)
	var to_jaw: Transform3D = _get_jaw_pose(0, OPEN_DEGREES).affine_inverse()
	for slice: int in SLICES:
		var inner := PackedVector3Array()
		var outer := PackedVector3Array()
		var slope := PackedVector3Array()
		for edge: int in 2:
			var angle: float = PI * (slice + edge) / SLICES
			var out := Vector3(sin(angle), 0.0, cos(angle))
			for share: float in [0.1, 0.6]:
				inner.append(_bowl(share, angle) * flat)
				inner.append(_bowl(share, angle) * flat + Vector3.DOWN * radius * 0.06)
			var lip: Vector3 = _bowl(1.0, angle) * flat + Vector3.UP * radius * LIP * (0.25 + 0.5 * sin(angle))
			outer.append(_bowl(0.6, angle) * flat)
			outer.append(_bowl(0.6, angle) * flat + Vector3.DOWN * radius * 0.06)
			for point: Vector3 in [lip - out * radius * 0.04, lip + out * radius * 0.03, _bowl(1.0, angle) * flat + Vector3.DOWN * radius * 0.06]:
				outer.append(point)
			slope.append(lip + out * radius * 0.03)
			slope.append(to_jaw * (out * radius * 1.28))
			slope.append(to_jaw * (out * radius * 0.95))
		pieces.append_array([inner, outer, slope])
	for tooth: int in TEETH:
		var fang := PackedVector3Array()
		for joint: int in [0, 2, 4]:
			for turn: int in 4:
				fang.append(_fang(tooth, joint / 5.0, TAU * turn / 4.0) * flat)
		pieces.append(fang)
	return pieces


## Half a bowl toward +X, with a thick lip and fangs along its edge.
func _create_jaw() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for is_mouth: bool in [true, false]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var bowl := func(ring: int, step: int) -> Vector3:
			return _bowl(float(ring) / RINGS, PI * step / SEGMENTS) + Vector3.UP * (0.0 if is_mouth else -0.05 * radius)
		_add_grid(surface, RINGS, SEGMENTS, bowl, not is_mouth)
		_commit(surface, mesh, mouth_material if is_mouth else skin_material)

	var lip := SurfaceTool.new()
	lip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tube := func(step: int, turn: int) -> Vector3:
		var angle: float = PI * step / SEGMENTS
		var around: float = TAU * turn / 8.0
		# Thinner toward the hinge.
		var thick: float = radius * LIP * (0.45 + 0.55 * sqrt(sin(angle)) if step > 0 and step < SEGMENTS else 0.45)
		return _bowl(1.0, angle) + (Vector3(sin(angle), 0.0, cos(angle)) * cos(around) + Vector3.UP * sin(around)) * thick
	_add_grid(lip, SEGMENTS, 8, tube, false)
	_commit(lip, mesh, lip_material)

	var teeth := SurfaceTool.new()
	teeth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tooth: int in TEETH:
		var fang := func(joint: int, turn: int) -> Vector3:
			return _fang(tooth, joint / 5.0, TAU * turn / 8.0)
		_add_grid(teeth, 5, 8, fang, false)
	_commit(teeth, mesh, teeth_material)
	return mesh


## Broad leaves flat on the floor all around: they show how far it reaches.
func _create_leaves() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf: int in LEAVES:
		var angle: float = TAU * (leaf + 0.5) / LEAVES
		var out := Vector3(sin(angle), 0.0, cos(angle))
		var aside: Vector3 = out.cross(Vector3.UP)
		var blade := func(joint: int, side: int) -> Vector3:
			var along: float = joint / 8.0
			var half: float = radius * 0.27 * sin(PI * pow(along, 1.25))
			var height: float = 0.02 + radius * (0.015 * sin(PI * along) + 0.012 * along * (leaf * 2 % LEAVES) / LEAVES)
			# A groove along the middle.
			return out * radius * 1.12 * along + aside * half * (side - 1.0) + Vector3.UP * (height + (0.0 if side == 1 else radius * 0.025) * along)
		_add_grid(surface, 8, 2, blade, true)
	_commit(surface, mesh, leaf_material)
	return mesh


## Joins a grid of points into a surface. UV: along the rows, and the columns.
func _add_grid(surface: SurfaceTool, rows: int, columns: int, point: Callable, is_flipped: bool) -> void:
	var corners: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	if is_flipped:
		corners.reverse()
	for row: int in rows:
		for column: int in columns:
			for corner: Vector2i in corners:
				surface.set_uv(Vector2(float(row + corner.x) / rows, float(column + corner.y) / columns))
				surface.add_vertex(point.call(row + corner.x, column + corner.y))


func _commit(surface: SurfaceTool, mesh: ArrayMesh, material: Material) -> void:
	surface.index()
	surface.generate_normals()
	surface.set_material(material)
	surface.commit(mesh)


## A place on a fang: along = from its foot to its tip, around in radians.
func _fang(tooth: int, along: float, around: float) -> Vector3:
	# None near the hinge, where the ball rolls in. Off the middle, so that the
	# fangs of both jaws fit between each other.
	var angle: float = lerpf(0.21, 0.79, (tooth + 0.35) / (TEETH - 0.3)) * PI
	var out := Vector3(sin(angle), 0.0, cos(angle))
	var tall: float = radius * (0.2 + 0.14 * sin(angle))
	# Outward first, then bending in over the mouth.
	var spine: Vector3 = _bowl(1.0, angle) + Vector3.UP * tall * along + out * tall * (0.55 * along - 0.75 * along * along)
	var thick: float = radius * 0.062 * sqrt(1.0 - along)
	return spine + (out * cos(around) + out.cross(Vector3.UP) * sin(around)) * thick


## A place inside a jaw that lies flat: share = how far from the hinge's middle.
func _bowl(share: float, angle: float) -> Vector3:
	# Less deep in the very middle, or it would dip into the floor there.
	var outer: float = minf(share / 0.45, 1.0)
	var deep: float = BULGE * (1.0 - share * share) * (0.12 + 0.88 * sin(angle)) * lerpf(0.35, 1.0, outer)
	var high: float = EDGE_HEIGHT * pow(sin(angle), 1.8) * lerpf(0.3, 1.0, outer)
	return Vector3(sin(angle) * share, high - deep, cos(angle) * share) * radius
