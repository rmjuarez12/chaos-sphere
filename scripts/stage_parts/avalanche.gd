class_name Avalanche
extends FallZone
## Avalanche that chases the ball down a part of the stage. Being caught counts
## as a fall. It sets off as soon as the player is in control (or earlier, in an
## opening scene), never lets the ball get too far ahead, and drops into an abyss
## at the end of its way, which the ball has to jump. A respawn at the top sends
## it back up; one past the end leaves it be.
##
## The camera looks ahead, so the avalanche shows how close it is with snow that
## closes in from the edges of the screen and with its rumble.
## Its way is in the stage's coordinates: leave the node at the origin.

signal has_set_off
## The ball is on the ground past the end of the way, also after a respawn there.
signal escaped

const PUFF_COUNT: int = 120
## Metres between the points at which the ball's place on the way is looked up.
const SEARCH_STEP: float = 0.5
## For puffs that are still above the way or already past its end.
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

@export var ball: Ball
## Along the middle of the floor, from the snow above the start to the bottom of
## the abyss at the end.
@export var way: Curve3D

@export_group("Chase")
## How far along the way its front is when it sets off.
@export_range(0.0, 200.0, 0.5, "suffix:m") var start_front: float = 12.0
## The last part of the way that only the snow takes: down into the abyss.
@export_range(0.0, 200.0, 0.5, "suffix:m") var plunge: float = 30.0
@export_range(1.0, 40.0, 0.1, "suffix:m/s") var speed: float = 8.5
## When the ball is further ahead than this, it speeds up...
@export_range(1.0, 100.0, 0.5, "suffix:m") var longest_lead: float = 24.0
## ...by this much for every metre.
@export_range(0.0, 5.0, 0.05, "suffix:m/s per m") var catch_up: float = 0.6
## A ball further from the way than this isn't on it.
@export_range(1.0, 50.0, 0.5, "suffix:m") var reach: float = 14.0

@export_group("Look")
@export_range(1.0, 40.0, 0.5, "suffix:m") var width: float = 13.0
@export_range(1.0, 60.0, 0.5, "suffix:m") var length: float = 22.0
@export_range(0.5, 20.0, 0.5, "suffix:m") var height: float = 4.5
## The snow at the edges of the screen starts at this distance.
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
## Of each puff: how far behind the front, how far to the side, how high (all
## 0 to 1, side -1 to 1) and its size.
var _puffs: Array[Vector4] = []

@onready var _snow: MultiMeshInstance3D = $Snow
@onready var _powder: GPUParticles3D = $Powder
@onready var _edges: ColorRect = $Warning/Edges
@onready var _rumble: AudioStreamPlayer = $Rumble


func _ready() -> void:
	super()
	assert(ball != null and way != null, "Avalanche: 'ball' or 'way' is not assigned.")
	_way_length = way.get_baked_length()
	_safe_at = _way_length - plunge
	_level = Level.find_around(self)
	_create_puffs()
	ball.teleported.connect(reset)
	reset()


## Back to the start of its way, waiting for the ball.
func reset() -> void:
	is_moving = false
	has_caught = false
	_is_escape_told = false
	front = start_front
	_ball_at = minf(way.get_closest_offset(ball.global_position), _safe_at)
	_snow.hide()
	_powder.emitting = false
	_rumble.stop()
	_show_warning(0.0)


## Metres between its front and the ball; INF while the ball isn't on its way.
func get_lead() -> float:
	return _ball_at - front if _is_ball_on_way and not has_escaped() else INF


## The ball has left the way at its far end.
func has_escaped() -> bool:
	return _ball_at >= _safe_at - 0.05


func _physics_process(delta: float) -> void:
	_follow_ball()
	if not _is_escape_told and _has_landed_beyond():
		_is_escape_told = true
		escaped.emit()
	if not is_moving:
		if front <= start_front and _is_ball_on_way and not has_escaped() and _is_player_in_control():
			set_off()
		return
	var lead: float = get_lead()
	var extra: float = 0.0 if is_inf(lead) or not _is_player_in_control() else maxf(lead - longest_lead, 0.0) * catch_up
	front += (speed + extra) * delta
	if front >= _way_length + length:
		is_moving = false
		_snow.hide()
	_powder.emitting = front < _way_length
	if get_lead() <= 0.0 and not has_caught:
		has_caught = true
		ball_fell.emit(ball)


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


## The end of the way, where the snow drops into the abyss.
func get_edge() -> Vector3:
	return way.sample_baked(_safe_at)


## Shows the end of the chase: the snow comes on from this far before the edge
## and pours into the abyss. Only once the ball is safe.
func pour_from(distance: float) -> void:
	front = _safe_at - distance
	_start_moving()


func _start_moving() -> void:
	is_moving = true
	_snow.show()
	_powder.emitting = true
	_rumble.volume_db = far_volume_db
	_rumble.play()


## Safe on the far side, not just in the air over the abyss.
func _has_landed_beyond() -> bool:
	return has_escaped() and ball.is_on_ground() and way.sample_baked(_safe_at).distance_to(ball.global_position) > 4.0


func _is_player_in_control() -> bool:
	return _level == null or _level.state == Level.State.PLAYING


func _process(delta: float) -> void:
	if not _snow.visible:
		return
	_place_puffs()
	var lead: float = get_lead()
	var closeness: float = 0.0 if is_inf(lead) else clampf(1.0 - lead / warning_distance, 0.0, 1.0)
	_show_warning(1.6 if has_caught else closeness)
	var loudness: float = closeness if is_moving else 0.0
	_rumble.volume_db = move_toward(_rumble.volume_db, lerpf(far_volume_db, near_volume_db, loudness) if is_moving else -60.0, 30.0 * delta)
	if not is_moving and _rumble.volume_db <= -59.0:
		_rumble.stop()


func _show_warning(amount: float) -> void:
	_edges.visible = amount > 0.0
	(_edges.material as ShaderMaterial).set_shader_parameter(&"amount", amount)


func _create_puffs() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5  # looks the same every time
	for i in PUFF_COUNT:
		# More of them, and larger ones, at the front.
		var behind: float = pow(float(i) / PUFF_COUNT, 1.5)
		_puffs.append(Vector4(behind, random.randf_range(-1.0, 1.0), random.randf(), random.randf_range(0.8, 1.5) * (1.3 - behind * 0.5)))
	_snow.multimesh = _snow.multimesh.duplicate()
	_snow.multimesh.instance_count = PUFF_COUNT


## Tumbles them along the way, over every edge and around every bend.
func _place_puffs() -> void:
	var time: float = Time.get_ticks_msec() * 0.001
	for i in PUFF_COUNT:
		var puff: Vector4 = _puffs[i]
		var tumble: float = time * (3.0 + puff.w) + i * 2.4
		var offset: float = front - puff.x * length + sin(tumble) * 0.8
		if offset <= 0.0 or offset >= _way_length:
			_snow.multimesh.set_instance_transform(i, HIDDEN)
			continue
		var here: Vector3 = way.sample_baked(offset)
		var ahead: Vector3 = way.sample_baked(minf(offset + 0.5, _way_length)) - way.sample_baked(maxf(offset - 0.5, 0.0))
		var side: Vector3 = ahead.cross(Vector3.UP).normalized()
		# Round on top, seen from the front.
		var top: float = height * sqrt(1.0 - puff.y * puff.y * 0.8)
		var place: Vector3 = here + side * puff.y * width * 0.5 + Vector3.UP * (puff.z * top + cos(tumble) * 0.5)
		_snow.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, tumble).scaled(Vector3.ONE * puff.w), place))
	_powder.global_position = way.sample_baked(minf(front, _way_length)) + Vector3.UP * height * 0.4
