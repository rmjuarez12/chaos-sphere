class_name TreeCollapse
extends Chase
## A giant tree that falls apart behind the ball (see Chase): each piece of the way
## breaks off as soon as its front has passed it. Some pieces ahead give way too:
## they shake first, and fall before the ball gets there. FallingTimbers crash down
## and TopplingTrunks fall into place when the ball comes near them.
## In the end the tree itself topples over (see TreeFallFinale), and nothing else is left.

## The ball is safe, and whatever was left of the way is gone.
signal cleared

const FALL_SPEED_UP: float = 15.0
## Deeper than this they're out of sight.
const DEEPEST: float = 70.0

enum PieceState { SOLID, SHAKING, FALLING, GONE }


class Piece:
	var body: CollisionObject3D
	var rest: Transform3D
	## Where it begins and ends along the way.
	var from: float
	var to: float
	## It gives way when the ball is this far before it. 0 = only once the front is there.
	var early: float
	var state: PieceState = PieceState.SOLID
	var time: float = 0.0
	var spin: Vector3


@export_group("References")
## Everything in here falls apart. It should be further up in the scene.
@export var pieces_root: Node3D
## What belongs to the tree itself. The first one is the trunk.
@export var tree_parts: Array[Node3D] = []
## What just disappears once the tree falls over.
@export var gone_with_tree: Array[Node3D] = []
@export var camera_rig: CameraRig

@export_group("Pieces")
## Names of the pieces that give way ahead of the ball, and how far ahead (metres).
@export var early_pieces: Dictionary[StringName, float] = {}
@export_range(0.0, 5.0, 0.05, "suffix:s") var early_shake_time: float = 0.75
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake_distance: float = 0.07
## How far a crash nearby shakes the view.
@export_range(0.0, 1.0, 0.01, "suffix:m") var crash_shake: float = 0.16

@export_group("Tree")
## How far below its origin the trunk breaks, about where the treetops below begin.
@export_range(0.0, 200.0, 0.5, "suffix:m") var break_depth: float = 44.0
## Trees that the falling one takes down with it. They stand between its foot and
## where its crown comes down.
@export var trees_in_the_way: Array[Node3D] = []
## How far above their origin those are hit: less turns them over later.
@export_range(0.0, 100.0, 1.0, "suffix:m") var reach_of_crown: float = 26.0
## How far it shakes to and fro in the opening scene of the chase.
@export_range(0.0, 2.0, 0.01, "suffix:m") var scene_shake: float = 0.16

@export_group("Sound")
@export var crack_sound: AudioStream = preload("res://assets/audio/tile_crumble.wav")
@export var break_sound: AudioStream = preload("res://assets/audio/ice_break.wav")

var _pieces: Array[Piece] = []
var _timbers: Array[FallingTimber] = []
var _trunks: Array[TopplingTrunk] = []
## The floor each of the timbers lands on.
var _floors: Dictionary[FallingTimber, Piece] = {}
## Where the ball meets them, along the way.
var _places: Dictionary[Node3D, float] = {}
var _tree_rest: Array[Transform3D] = []
var _others_rest: Array[Transform3D] = []
var _next_voice: int = 0
var _is_in_scene: bool = false

@onready var _dust: GPUParticles3D = $Dust
@onready var _debris: GPUParticles3D = $Debris
@onready var _voices: Array[AudioStreamPlayer3D] = [$Voice1, $Voice2, $Voice3]


func reset() -> void:
	super()
	# Past its end there's nothing left of it.
	if has_escaped():
		clear_away()
		return
	for piece: Piece in _pieces:
		piece.state = PieceState.SOLID
		piece.body.transform = piece.rest
		piece.body.collision_layer = StagePiece.STAGE_LAYER
		piece.body.show()
		piece.body.reset_physics_interpolation()
	for timber: FallingTimber in _timbers:
		timber.restore()
	for trunk: TopplingTrunk in _trunks:
		trunk.restore()
	shake_tree(0.0)


func _physics_process(delta: float) -> void:
	if _is_in_scene:
		_is_in_scene = false
		_debris.process_mode = Node.PROCESS_MODE_INHERIT
		_dust.process_mode = Node.PROCESS_MODE_INHERIT
		shake_tree(0.0)
	super(delta)
	if is_moving:
		_break_ahead()
		_break_behind()
	_move_pieces(delta)


## Moves all of the tree to and fro, e.g. in a scene while the game is paused.
func shake_tree(distance: float) -> void:
	_show_rest_of_tree(true)
	var offset := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * distance
	for i: int in tree_parts.size():
		tree_parts[i].global_transform = _tree_rest[i].translated(offset)
	for i: int in trees_in_the_way.size():
		trees_in_the_way[i].global_transform = _others_rest[i]


## The tree topples over in this direction, this far: 90 = it lies flat. It turns over
## its edge, so that it ends up on the ground instead of in it.
func topple(degrees: float, direction: Vector3) -> void:
	_show_rest_of_tree(false)
	var trunk := tree_parts[0] as HollowTree
	_turn_over(tree_parts, _tree_rest, _tree_rest[0].origin + Vector3.DOWN * break_depth + direction * trunk.radius, direction, degrees)
	# How far its crown reaches by now.
	var tall: float = trunk.height + break_depth
	for i: int in trees_in_the_way.size():
		var rest: Transform3D = _others_rest[i]
		var away: float = (rest.origin - _tree_rest[0].origin).dot(direction)
		var hit_at: float = rad_to_deg(asin(clampf((away - reach_of_crown) / tall, 0.0, 1.0)))
		var pushed: float = clampf(inverse_lerp(hit_at, 84.0, degrees), 0.0, 1.0)
		var aside: Vector3 = (rest.origin - _tree_rest[0].origin - direction * away) * Vector3(1.0, 0.0, 1.0)
		# The further from its middle, the more they go to the side.
		_turn_over([trees_in_the_way[i]], [rest], rest.origin + Vector3.DOWN * (break_depth - 8.0), (direction + aside * 0.05).normalized(), 88.0 * pow(pushed, 0.8))


## That's the end of it. Only once the ball is safe.
func end() -> void:
	_finish()


## Nothing of the way is left, neither falling nor floating. Only once the ball is safe.
func clear_away() -> void:
	for piece: Piece in _pieces:
		piece.state = PieceState.GONE
		piece.body.collision_layer = 0
		piece.body.hide()
	for timber: FallingTimber in _timbers:
		timber.restore()
	cleared.emit()


func _finish() -> void:
	super()
	if has_escaped():
		clear_away()


func _turn_over(parts: Array[Node3D], rests: Array[Transform3D], foot: Vector3, direction: Vector3, degrees: float) -> void:
	var turn := Basis(Vector3.UP.cross(direction).normalized(), deg_to_rad(degrees))
	for i: int in parts.size():
		parts[i].global_transform = Transform3D(turn * rests[i].basis, foot + turn * (rests[i].origin - foot))


func _show_rest_of_tree(is_shown: bool) -> void:
	for part: Variant in gone_with_tree:
		if is_instance_valid(part):  # Time Attack has no checkpoints
			(part as Node3D).visible = is_shown


## The middle of the trunk above ground, wherever it is now.
func get_tree_middle() -> Vector3:
	return tree_parts[0].global_transform * Vector3(0.0, 16.0, 0.0)


func show_at(new_front: float) -> void:
	super(new_front)
	# Such a scene pauses the game, but not this.
	_debris.process_mode = Node.PROCESS_MODE_ALWAYS
	_dust.process_mode = Node.PROCESS_MODE_ALWAYS
	_is_in_scene = true
	shake_tree(scene_shake)


## The floor is gone, so the ball simply falls.
func _catch() -> void:
	for piece: Piece in _pieces:
		if piece.from < front + 4.0:
			_let_go(piece)


func _break_ahead() -> void:
	if not _is_ball_on_way:
		return
	for piece: Piece in _pieces:
		if piece.early > 0.0 and piece.state == PieceState.SOLID and piece.from - _ball_at < piece.early:
			piece.state = PieceState.SHAKING
			piece.time = 0.0
			_say(crack_sound, piece.body.global_position)
	for timber: FallingTimber in _timbers:
		if _places[timber] - _ball_at < timber.trigger_distance:
			timber.drop()
	for trunk: TopplingTrunk in _trunks:
		if _places[trunk] - _ball_at < trunk.trigger_distance:
			trunk.drop()


func _break_behind() -> void:
	for piece: Piece in _pieces:
		if piece.to < front and piece.state in [PieceState.SOLID, PieceState.SHAKING]:
			_let_go(piece)
			if front - piece.to < 1.0 and piece.body is NarrowBridge:
				_say(break_sound, piece.body.global_position)
	for timber: FallingTimber in _floors:
		if _floors[timber].state >= PieceState.FALLING:
			timber.fall_away()


func _let_go(piece: Piece) -> void:
	if piece.state in [PieceState.FALLING, PieceState.GONE]:
		return
	piece.state = PieceState.FALLING
	piece.time = 0.0
	piece.body.transform = piece.rest
	piece.body.collision_layer = 0


func _move_pieces(delta: float) -> void:
	for piece: Piece in _pieces:
		match piece.state:
			PieceState.SHAKING:
				piece.time += delta
				piece.body.position = piece.rest.origin + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * shake_distance
				if piece.time >= early_shake_time:
					_let_go(piece)
			PieceState.FALLING:
				piece.time += delta
				var depth: float = FALL_SPEED_UP * 0.5 * piece.time * piece.time
				piece.body.transform = Transform3D(Basis.from_euler(piece.spin * piece.time) * piece.rest.basis, piece.rest.origin + Vector3.DOWN * depth)
				if depth > DEEPEST:
					piece.state = PieceState.GONE
					piece.body.hide()


func _say(sound: AudioStream, at: Vector3) -> void:
	if sound == null:
		return
	var voice: AudioStreamPlayer3D = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.global_position = at
	voice.stream = sound
	voice.pitch_scale = randf_range(0.7, 0.9)
	voice.play()


func _crash() -> void:
	if camera_rig != null:
		camera_rig.shake(crash_shake, 0.45)


func _create_look() -> void:
	for part: Node3D in tree_parts:
		_tree_rest.append(part.global_transform)
	for tree: Node3D in trees_in_the_way:
		_others_rest.append(tree.global_transform)
	var random := RandomNumberGenerator.new()
	random.seed = 4
	for node: Node in pieces_root.get_children():
		if node is FallingTimber:
			var timber := node as FallingTimber
			_timbers.append(timber)
			_places[timber] = way.get_closest_offset(timber.global_position)
			timber.landed.connect(_crash)
		elif node is TopplingTrunk:
			var trunk := node as TopplingTrunk
			_trunks.append(trunk)
			trunk.pose(0.0)
			_places[trunk] = way.get_closest_offset(trunk.trunk.global_position)
			_add_piece(trunk.trunk, random)
			trunk.landed.connect(_crash)
		if node is CollisionObject3D and node is not FallingTimber:
			_add_piece(node as CollisionObject3D, random)
	for timber: FallingTimber in _timbers:
		for piece: Piece in _pieces:
			var is_below: bool = piece.from - 0.5 < _places[timber] and piece.to + 0.5 > _places[timber]
			if is_below and (piece.body is NarrowBridge or piece.body is Slope or piece.body is HollowLog):
				_floors[timber] = piece
	# Each post of the railings falls with its rail.
	RailPosts.add_to(pieces_root, true)


func _add_piece(body: CollisionObject3D, random: RandomNumberGenerator) -> void:
	var piece := Piece.new()
	piece.body = body
	piece.rest = body.transform
	piece.early = early_pieces.get(StringName(body.name), 0.0)
	piece.from = INF
	piece.spin = Vector3(random.randf_range(-0.5, 0.5), random.randf_range(-0.2, 0.2), random.randf_range(-0.5, 0.5))
	for node: Node in body.get_children():
		if node is not CollisionShape3D:
			continue
		var shape := node as CollisionShape3D
		var box: AABB = shape.shape.get_debug_mesh().get_aabb()
		# Its top only: far below the way, the nearest place on it says little.
		for corner: Vector3 in [Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1)] as Array[Vector3]:
			var at: float = way.get_closest_offset(shape.global_transform * (box.position + box.size * corner))
			piece.from = minf(piece.from, at)
			piece.to = maxf(piece.to, at)
	_pieces.append(piece)


func _show_look(is_shown: bool) -> void:
	_dust.emitting = is_shown
	_debris.emitting = is_shown


func _place_look() -> void:
	_dust.global_position = way.sample_baked(minf(front, _safe_at))
	_dust.emitting = front < _safe_at + 2.0
	# Bits of bark and leaves come down all around the ball, and a bit ahead of it.
	_debris.global_position = way.sample_baked(minf(_ball_at + 9.0, _safe_at)) + Vector3.UP * 12.0
