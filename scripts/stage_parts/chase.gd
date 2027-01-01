@abstract class_name Chase
extends FallZone
## Something that chases the ball down a part of the stage, e.g. an avalanche.
## Being caught counts as a fall. It sets off as soon as the player is in control
## (or once the ball gets to `set_off_at`, or earlier, in an opening scene), never
## lets the ball get too far ahead, and drops into an abyss at the end of its way,
## which the ball has to jump. A respawn on its way sends it back to its start;
## one past the end leaves it be.
##
## The camera looks ahead, so it shows how close it is at the edges of the screen
## and with its rumble. What it looks like is up to the subclasses.
## Its way is in the stage's coordinates: leave the node at the origin.

signal has_set_off
## The ball is back somewhere before `set_off_at`, so there's no chase for now.
signal called_off
## The ball is on the ground past the end of the way, also after a respawn there.
signal escaped

## Metres between the points at which the ball's place on the way is looked up.
const SEARCH_STEP: float = 0.5

@export var ball: Ball
## Along the middle of the floor, from above the start to the bottom of the abyss
## at the end.
@export var way: Curve3D

@export_group("Chase")
## How far along the way its front is when it sets off.
@export_range(0.0, 200.0, 0.5, "suffix:m") var start_front: float = 12.0
## It waits until the ball has come this far along the way. 0 = it doesn't wait.
@export_range(0.0, 200.0, 0.5, "suffix:m") var set_off_at: float = 0.0
## The last part of the way that only it takes, not the ball: down into the abyss.
@export_range(0.0, 200.0, 0.5, "suffix:m") var plunge: float = 30.0
@export_range(1.0, 40.0, 0.1, "suffix:m/s") var speed: float = 8.5
## When the ball is further ahead than this, it speeds up...
@export_range(1.0, 100.0, 0.5, "suffix:m") var longest_lead: float = 24.0
## ...by this much for every metre.
@export_range(0.0, 5.0, 0.05, "suffix:m/s per m") var catch_up: float = 0.6
## Closer to the ball than this it slows down, so that it stays at its heels for a while
## instead of catching it after the first mistake. 0 = it doesn't.
@export_range(0.0, 30.0, 0.5, "suffix:m") var close_lead: float = 0.0
## Its share of `speed` right behind the ball.
@export_range(0.1, 1.0, 0.01) var close_pace: float = 0.75
## A ball further from the way than this isn't on it.
@export_range(1.0, 50.0, 0.5, "suffix:m") var reach: float = 14.0

@export_group("Look")
## From its front to its end.
@export_range(1.0, 60.0, 0.5, "suffix:m") var length: float = 22.0
## The warning at the edges of the screen starts at this distance.
@export_range(1.0, 60.0, 0.5, "suffix:m") var warning_distance: float = 18.0

@export_group("Sound")
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var far_volume_db: float = -34.0
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var near_volume_db: float = -12.0

var is_moving: bool = false
var has_caught: bool = false
## How far along the way its front is.
var front: float = 0.0

var _way_length: float = 0.0
## How far along the way the ball is safe.
var _safe_at: float = 0.0
var _level: Level
var _ball_at: float = 0.0
var _is_ball_on_way: bool = false
var _is_escape_told: bool = false
var _is_shown: bool = false

@onready var _edges: ColorRect = $Warning/Edges
@onready var _rumble: AudioStreamPlayer = $Rumble


func _ready() -> void:
	super()
	assert(ball != null and way != null, "Chase: 'ball' or 'way' is not assigned.")
	_way_length = way.get_baked_length()
	_safe_at = _way_length - plunge
	_level = Level.find_around(self)
	_create_look()
	ball.teleported.connect(reset)
	reset()


## Back to the start of its way, waiting for the ball.
func reset() -> void:
	var was_moving: bool = is_moving
	is_moving = false
	has_caught = false
	_is_escape_told = false
	front = start_front
	_ball_at = minf(way.get_closest_offset(ball.global_position), _safe_at)
	_show(false)
	_rumble.stop()
	_show_warning(0.0)
	if was_moving and _ball_at < set_off_at:
		called_off.emit()


## Metres between its front and the ball; INF while the ball isn't on its way.
func get_lead() -> float:
	return _ball_at - front if _is_ball_on_way and not has_escaped() else INF


## How far along the way it has been: all of it once the ball is past the end, also after a
## respawn there. For what it leaves behind.
func get_passed() -> float:
	return front if is_moving or not has_escaped() else _way_length + length


## The ball has left the way at its far end.
func has_escaped() -> bool:
	return _ball_at >= _safe_at - 0.05


func _physics_process(delta: float) -> void:
	_follow_ball()
	if not _is_escape_told and _has_landed_beyond():
		_is_escape_told = true
		escaped.emit()
	if not is_moving:
		if front <= start_front and _ball_at >= set_off_at and _is_ball_on_way and not has_escaped() and _is_player_in_control():
			set_off()
		return
	var lead: float = get_lead()
	var extra: float = 0.0 if is_inf(lead) or not _is_player_in_control() else maxf(lead - longest_lead, 0.0) * catch_up
	front += (speed * _get_pace(lead) + extra) * delta
	if front >= _way_length + length:
		_finish()
	if get_lead() <= 0.0 and not has_caught:
		has_caught = true
		_catch()
		ball_fell.emit(ball)


func _get_pace(lead: float) -> float:
	return lerpf(close_pace, 1.0, clampf(lead / close_lead, 0.0, 1.0)) if close_lead > 0.0 else 1.0


## Looks near its last place only: another part of the way may pass close by.
func _follow_ball() -> void:
	var at: Vector3 = ball.global_position
	var from: float = maxf(_ball_at - 6.0, 0.0)
	var to: float = minf(_ball_at + 10.0, _safe_at)
	var nearest: float = INF
	var offset: float = from
	while offset <= to + SEARCH_STEP:
		var place: float = minf(offset, _safe_at)
		var distance: float = way.sample_baked(place).distance_squared_to(at)
		if distance < nearest:
			nearest = distance
			_ball_at = place
		offset += SEARCH_STEP
	_is_ball_on_way = nearest < reach * reach
	if not _is_ball_on_way:
		_ball_at = minf(way.get_closest_offset(at), _safe_at)


## An opening scene can call this before the player is in control.
func set_off() -> void:
	if is_moving:
		return
	_start_moving()
	has_set_off.emit()


## Shows it with its front there, e.g. in a scene while the game is paused.
func show_at(new_front: float) -> void:
	front = new_front
	_show(true)
	_place_look()


## The end of the way, where it drops into the abyss.
func get_edge() -> Vector3:
	return way.sample_baked(_safe_at)


## Shows the end of the chase: it comes on from this far before the edge
## and pours into the abyss. Only once the ball is safe.
func pour_from(distance: float) -> void:
	front = _safe_at - distance
	_start_moving()


func _start_moving() -> void:
	is_moving = true
	_show(true)
	_rumble.volume_db = far_volume_db
	_rumble.play()


## Safe on the far side, not just in the air over the abyss.
func _has_landed_beyond() -> bool:
	return has_escaped() and ball.is_on_ground() and way.sample_baked(_safe_at).distance_to(ball.global_position) > 4.0


func _is_player_in_control() -> bool:
	return _level == null or _level.state == Level.State.PLAYING


func _process(delta: float) -> void:
	# Also once it's out of sight.
	if not is_moving and _rumble.playing:
		_rumble.volume_db = move_toward(_rumble.volume_db, -60.0, 30.0 * delta)
		if _rumble.volume_db <= -59.0:
			_rumble.stop()
	if not _is_shown:
		return
	_place_look()
	var lead: float = get_lead()
	var closeness: float = 0.0 if is_inf(lead) else clampf(1.0 - lead / warning_distance, 0.0, 1.0)
	_show_warning(1.6 if has_caught else closeness)
	if is_moving:
		_rumble.volume_db = move_toward(_rumble.volume_db, lerpf(far_volume_db, near_volume_db, closeness), 30.0 * delta)


func _show_warning(amount: float) -> void:
	_edges.visible = amount > 0.0
	(_edges.material as ShaderMaterial).set_shader_parameter(&"amount", amount)


func _show(is_shown: bool) -> void:
	_is_shown = is_shown
	_show_look(is_shown)


## All of it is past the end of the way.
func _finish() -> void:
	is_moving = false
	_show(false)


## Override: what happens to the ball as it's caught, other than falling.
func _catch() -> void:
	pass


## Override: build what it looks like. Called once.
@abstract func _create_look() -> void


@abstract func _show_look(is_shown: bool) -> void


## Override: put it where `front` is now. Called every frame while it's shown.
@abstract func _place_look() -> void
