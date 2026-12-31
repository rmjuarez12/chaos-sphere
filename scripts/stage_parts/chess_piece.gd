@tool
class_name ChessPiece
extends AnimatableBody3D
## Giant chess piece that goes round its own path over a ChessBoard (its parent), one
## move per beat. A mark on the floor shows each move before it happens (see
## chess_mark.gdshader). Knights leap and only hit where they come down; all others
## slide and hit whatever is in their way. A hit costs HP (Level.fire_damage) and throws
## the ball aside. While it rests it's just in the way.
## Its place in the scene doesn't matter: the path does.

signal struck(ball: Ball)

const MARK: Shader = preload("res://materials/chess_mark.gdshader")
## Off the floor, so that it doesn't flicker.
const MARK_LIFT: float = 0.04
## Closer than this to the piece, and the ball is hit.
const REACH: float = 0.1
## A knight hits what is this far below it.
const LEAP_REACH: float = 2.4

@export var kind: ChessShape.Kind = ChessShape.Kind.PAWN:
	set(value):
		kind = value
		if is_inside_tree():
			_rebuild()
## The squares it stands on, one beat each, then again from the first. The same one twice
## in a row: it waits.
@export var path: PackedVector2Array = [Vector2.ZERO]:
	set(value):
		path = value
		_place_at_start()
@export_range(0.0, 20.0, 0.5, "suffix:m") var leap_height: float = 6.0

@export_group("Hit")
## How fast the ball is thrown to the side.
@export_range(0.0, 30.0, 0.5, "suffix:m/s") var push_speed: float = 8.0
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var hop_speed: float = 2.5
@export_range(0.05, 5.0, 0.05, "suffix:s") var cooldown: float = 0.8

@export_group("Sound")
@export var slide_sound: AudioStream = preload("res://assets/audio/chess_slide.wav")
@export var land_sound: AudioStream = preload("res://assets/audio/chess_slam.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = -10.0

var _board: ChessBoard
var _generated_nodes: Array[Node] = []
var _mark: MeshInstance3D
var _mark_beat: int = -1
var _player: AudioStreamPlayer3D
var _prey: Ball
## The ball goes through it from the moment it's hit until it is out of it again, so
## that nobody is crushed.
var _is_passing: bool = false
var _cooldown_left: float = 0.0
var _last_move: float = 0.0


func _ready() -> void:
	sync_to_physics = not Engine.is_editor_hint()
	collision_layer = StagePiece.STAGE_LAYER
	collision_mask = 0
	_board = get_parent() as ChessBoard
	_rebuild()
	_place_at_start()
	set_physics_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	# The view stays where it is when one passes between it and the ball.
	add_to_group(&"camera_ignore")
	_mark = MeshInstance3D.new()
	_mark.name = "Mark"
	_mark.mesh = PlaneMesh.new()
	_mark.top_level = true
	_mark.visible = false
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var look := ShaderMaterial.new()
	look.shader = MARK
	look.render_priority = 1
	_mark.material_override = look
	add_child(_mark)
	_player = AudioStreamPlayer3D.new()
	_player.unit_size = 9.0
	_player.max_distance = 60.0
	_player.bus = &"Sounds"
	add_child(_player)


func is_leaping() -> bool:
	return kind == ChessShape.Kind.KNIGHT


## Where it is at some time of the board's clock, seen from the board.
func get_place(at: float) -> Vector3:
	var now: int = _board.get_beat(at)
	var from: Vector3 = _square(now)
	var to: Vector3 = _square(now + 1)
	var move: float = _board.get_move(at)
	if from == to or move <= 0.0:
		return from
	var place: Vector3 = from.lerp(to, smoothstep(0.0, 1.0, move))
	if is_leaping():
		place.y += 4.0 * leap_height * move * (1.0 - move)
	return place


func _square(number: int) -> Vector3:
	return _board.get_place(path[posmod(number, path.size())])


func _physics_process(delta: float) -> void:
	var before: Vector3 = position
	var place: Vector3 = get_place(_board.time)
	transform = Transform3D(basis, place)
	var move: float = _board.get_move(_board.time)
	var way: Vector3 = _square(_board.get_beat(_board.time) + 1) - _square(_board.get_beat(_board.time))
	var is_moving: bool = move > 0.0 and way != Vector3.ZERO
	_show_mark(move, way)
	if way != Vector3.ZERO and move > 0.0 and _last_move <= 0.0 and not is_leaping():
		_play(slide_sound)
	if move < _last_move and is_leaping():
		_play(land_sound)
	_last_move = move
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _prey == null:
		var level: Level = Level.find_around(self)
		_prey = level.ball if level != null else null
	if _prey == null or _prey.freeze:
		return
	var to_ball: Vector3 = _board.to_local(_prey.global_position) - place
	var apart: float = Vector2(to_ball.x, to_ball.z).length()
	var touching: float = ChessShape.RADIUS + _prey.ball_radius
	if _is_passing:
		_let_through(to_ball, apart, touching)
	elif is_moving and _cooldown_left <= 0.0 and apart < touching + REACH and _hits(to_ball, way, place.y - before.y):
		_strike(to_ball, way, (place - before) / delta)


## Only what is ahead of it, or below it as it comes down.
func _hits(to_ball: Vector3, way: Vector3, climb: float) -> bool:
	if to_ball.y > ChessShape.get_height(kind) + 0.3:
		return false
	if is_leaping():
		return climb < 0.0 and to_ball.y > -LEAP_REACH
	return to_ball.y > -0.5 and to_ball.dot(way.normalized()) > 0.0


func _strike(to_ball: Vector3, way: Vector3, velocity: Vector3) -> void:
	var ahead: Vector3 = way.normalized()
	var out: Vector3 = to_ball * Vector3(1.0, 0.0, 1.0)
	var push: Vector3
	if is_leaping():
		push = (out if out.length() > 0.2 else -ahead).normalized() * push_speed
	else:
		# Off its path, to the side the ball is already on.
		var aside: Vector3 = out - ahead * out.dot(ahead)
		if aside.length() < 0.1:
			var across: Vector3 = ahead.cross(Vector3.UP)
			var to_middle: Vector3 = Vector3(0.0, 0.0, -_board.length * 0.5) - position
			aside = across if across.dot(to_middle) >= 0.0 else -across
		push = aside.normalized() * push_speed + ahead * minf(velocity.length() * 0.5, 5.0)
	_prey.linear_velocity = _board.global_basis * push * _prey.knockback + Vector3.UP * hop_speed
	_prey.take_hit()
	add_collision_exception_with(_prey)
	_is_passing = true
	_cooldown_left = cooldown
	struck.emit(_prey)


func _let_through(to_ball: Vector3, apart: float, touching: float) -> void:
	if apart > touching + 0.05 or absf(to_ball.y) > 8.0:
		_is_passing = false
		remove_collision_exception_with(_prey)
		return
	# Still in it: out, at least at a walk.
	var out: Vector3 = _board.global_basis * _way_out(to_ball)
	var missing: float = 4.0 - _prey.linear_velocity.dot(out)
	if missing > 0.0:
		_prey.linear_velocity += out * missing


## Straight away from the piece, but along the edge of the board where that is in the way.
func _way_out(to_ball: Vector3) -> Vector3:
	var out: Vector3 = (to_ball * Vector3(1.0, 0.0, 1.0)).normalized()
	var place: Vector3 = position + to_ball
	var room: float = _prey.ball_radius + 0.35
	var to_middle := Vector3(-place.x, 0.0, -_board.length * 0.5 - place.z)
	if absf(place.x) > _board.width * 0.5 - room and out.x * place.x > 0.0:
		out.x = 0.0
	if absf(to_middle.z) > _board.length * 0.5 - room and out.z * to_middle.z < 0.0:
		out.z = 0.0
	return out.normalized() if out.length() > 0.3 else to_middle.normalized()


## From where it stands to where it goes; for a leap just the square it lands on.
func _show_mark(move: float, way: Vector3) -> void:
	_mark.visible = way != Vector3.ZERO
	if not _mark.visible:
		return
	_mark.set_instance_shader_parameter(&"share", _board.get_warning(_board.time))
	_mark.set_instance_shader_parameter(&"gone", move)
	var now: int = _board.get_beat(_board.time)
	if now == _mark_beat:
		return
	_mark_beat = now
	var wide: float = (ChessShape.RADIUS + 0.3) * 2.0
	var size := Vector2(wide, wide if is_leaping() else way.length() + wide)
	var middle: Vector3 = _square(now + 1) if is_leaping() else _square(now) + way * 0.5
	var turn := Basis.IDENTITY if is_leaping() else Basis.looking_at(way)
	# Each at a height of its own: those that cross would flicker.
	var place := Transform3D(turn, middle + Vector3.UP * (MARK_LIFT + get_index() * 0.004))
	_mark.global_transform = _board.global_transform * place * Transform3D(Basis.from_scale(Vector3(size.x, 1.0, size.y) * 0.5), Vector3.ZERO)
	_mark.set_instance_shader_parameter(&"size", size)
	_mark.set_instance_shader_parameter(&"is_leap", 1.0 if is_leaping() else 0.0)


func _place_at_start() -> void:
	var board := get_parent() as ChessBoard
	if board != null and not path.is_empty():
		position = board.get_place(path[0])


func _play(sound: AudioStream) -> void:
	if sound == null:
		return
	_player.stream = sound
	_player.volume_db = volume_db
	_player.pitch_scale = randf_range(0.92, 1.08) * (1.15 if kind == ChessShape.Kind.PAWN else 1.0)
	_player.play()


func _rebuild() -> void:
	for node: Node in _generated_nodes:
		remove_child(node)
		node.queue_free()
	_generated_nodes.clear()
	for shape: CollisionShape3D in ChessShape.create_collision(kind):
		add_child(shape)
		_generated_nodes.append(shape)
	var look := MeshInstance3D.new()
	look.mesh = ChessShape.get_mesh(kind, false)
	add_child(look)
	_generated_nodes.append(look)
