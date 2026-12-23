class_name BallCharacter
extends Node3D
## The character riding inside the player ball. Purely visual: it reads the
## ball and never affects it.
##
## - Follows the ball's position but not its spin (top_level), stays upright,
##   turns toward the direction of travel and leans with speed.
## - Picks an animation from what the ball is doing (idle, run, air, roll), plus
##   reactions to the level (celebrate on goal, panic on falling out).
## - Characters with CharacterData.floats glide instead of running.
##
## Shows the model of the character chosen in the character select, or its own
## plain capsule if there's none. Animation names are the contract with a model:
## see CharacterData.model.
##
## - At high speed it "loses control": it tumbles head over heels (done here,
##   since the spin follows the ball's speed) while the roll clip plays on Model.
##   A wall crash (Ball.crashed) forces that state until the ball lands again.
##
## Hierarchy:  BallCharacter (position, facing, lean, tumble)  ->  Model (animated)
##                                                     ->  AnimationPlayer

## Emitted when it starts tumbling from speed alone (not from a wall crash).
signal lost_control

const ANIM_IDLE := &"idle"
const ANIM_RUN := &"run"
## Optional, for characters that float; without it they glide in the idle pose.
const ANIM_FLOAT := &"float"
const ANIM_AIR := &"air"
const ANIM_ROLL := &"roll"
const ANIM_CELEBRATE := &"celebrate"
const ANIM_PANIC := &"panic"

enum Reaction { NONE, CELEBRATE, PANIC }

@export_group("References")
## The ball to ride in. Empty = the parent node, if it is a Ball.
@export var ball: Ball

@export_group("Model")
## Overall size of the character. With the default 0.5 m ball radius, 1.25
## makes the capsule about 0.75 m tall. Keep the head inside the shell when
## raising it (the celebrate hop is the highest point), or raise Ball > ball_radius.
@export_range(0.1, 3.0, 0.01) var model_scale: float = 1.25

@export_group("Facing")
## Below this speed the character keeps its current facing.
@export_range(0.0, 10.0, 0.05, "suffix:m/s") var turn_min_speed: float = 0.5
## How quickly the character turns toward the direction of travel.
@export_range(0.1, 40.0, 0.1) var turn_rate: float = 10.0
## Forward lean at lean_full_speed and above.
@export_range(0.0, 45.0, 0.5, "suffix:°") var max_lean_degrees: float = 12.0
@export_range(0.1, 60.0, 0.1, "suffix:m/s") var lean_full_speed: float = 12.0
## How quickly the lean follows speed changes.
@export_range(0.1, 40.0, 0.1) var lean_rate: float = 8.0

@export_group("Animation")
## Above this speed the character runs instead of idling.
@export_range(0.0, 10.0, 0.05, "suffix:m/s") var run_min_speed: float = 0.6
## Speed at which the run clip plays at normal speed. Faster rolls play it faster.
@export_range(0.1, 60.0, 0.1, "suffix:m/s") var run_reference_speed: float = 6.0
## Playback speed limits for the run clip.
@export_range(0.1, 1.0, 0.05) var run_min_playback: float = 0.6
@export_range(1.0, 5.0, 0.05) var run_max_playback: float = 2.5
## Time off the ground before the air clip plays (ignores small bumps).
@export_range(0.0, 1.0, 0.01, "suffix:s") var air_delay: float = 0.15
## Cross-fade between clips.
@export_range(0.0, 1.0, 0.01, "suffix:s") var blend_time: float = 0.15

@export_group("Float")
## For characters that float (CharacterData.floats): while moving they rise this
## high and glide with the float clip instead of running.
@export_range(0.0, 0.5, 0.01, "suffix:m") var float_height: float = 0.07
## How far they bob up and down around that height, and how often.
@export_range(0.0, 0.2, 0.005, "suffix:m") var float_bob: float = 0.025
@export_range(0.1, 5.0, 0.05, "suffix:Hz") var float_bob_rate: float = 0.9
## Extra forward lean at lean_full_speed.
@export_range(0.0, 45.0, 0.5, "suffix:°") var float_lean_degrees: float = 20.0
## How quickly they rise and settle.
@export_range(0.1, 40.0, 0.1) var float_rate: float = 5.0

@export_group("Roll (lost control)")
## Ground speed at which the character loses control and starts tumbling.
@export_range(0.0, 60.0, 0.1, "suffix:m/s") var roll_min_speed: float = 11.0
## Keeps tumbling until the ground speed drops below this (lower than roll_min_speed,
## so it doesn't flicker in and out around one speed).
@export_range(0.0, 60.0, 0.1, "suffix:m/s") var roll_exit_speed: float = 8.5
## Tumble speed as a share of the ball's own spin (1 = turns with the ball).
@export_range(0.0, 2.0, 0.01) var roll_spin_factor: float = 0.5
## How quickly the character rights itself after the roll ends.
@export_range(0.1, 40.0, 0.1) var roll_recover_rate: float = 8.0
## After a wall crash the character stays out of control at least this long,
## and until the ball is back on the ground, however slow the bounce leaves it.
@export_range(0.0, 3.0, 0.05, "suffix:s") var crash_tumble_min_time: float = 0.5
## How long the ball must stay on the ground before a crash tumble ends, so the
## small bounces after landing don't snap the character upright mid-air.
@export_range(0.0, 1.0, 0.01, "suffix:s") var crash_settle_time: float = 0.15

var reaction: Reaction = Reaction.NONE

var _yaw: float = 0.0
var _lean: float = 0.0
var _air_time: float = 0.0
var _is_rolling: bool = false
## Head-over-heels angle in radians (0 = upright), always turned forward.
var _tumble: float = 0.0
## Time left in a crash's forced tumble; then it also waits for a landing.
var _crash_time_left: float = 0.0
var _crash_active: bool = false
var _crash_ground_time: float = 0.0
## Time left in which speed alone doesn't make it tumble (see keep_upright()).
var _upright_time_left: float = 0.0
var _floats: bool = false
## 0 = standing, 1 = fully risen.
var _float_amount: float = 0.0
var _float_time: float = 0.0

@onready var _animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	# Rides with the ball's position only; the ball's spin must not reach the model.
	top_level = true
	# Placed every frame from the ball's interpolated transform.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if ball == null:
		ball = get_parent() as Ball
	assert(ball != null, "BallCharacter: 'ball' is not assigned and the parent is not a Ball.")
	_yaw = ball.global_rotation.y
	_use_selected_model()
	_connect_level(Level.find_around(ball))
	ball.crashed.connect(_on_ball_crashed)
	_play(ANIM_IDLE)
	_follow_ball(0.0)


## Replaces the capsule and its animations.
func _use_selected_model() -> void:
	var character: CharacterData = CharacterCatalog.get_selected(self)
	if character == null or character.model == null:
		return
	for node: Node in [$Model, _animation_player]:
		remove_child(node)
		node.queue_free()
	var model: Node = character.model.instantiate()
	add_child(model)
	_animation_player = CharacterData.find_animation_player(model)
	_floats = character.floats


## Models don't need to have every clip: the last one goes on instead.
func _play(clip: StringName, blend: float = -1.0) -> void:
	if _animation_player != null and _animation_player.has_animation(clip):
		_animation_player.play(clip, blend)


## Plays a reaction until clear_reaction() (or the ball respawns in a level).
func play_reaction(new_reaction: Reaction) -> void:
	reaction = new_reaction


func clear_reaction() -> void:
	reaction = Reaction.NONE
	_air_time = 0.0
	_is_rolling = false
	_tumble = 0.0
	_crash_active = false


## True while the character has lost control and is tumbling.
func is_rolling() -> bool:
	return _is_rolling


## Speed doesn't make the character lose control for this long (a power is in
## use). Wall crashes still do.
func keep_upright(duration: float) -> void:
	_upright_time_left = maxf(_upright_time_left, duration)


## Horizontal direction the character is looking in.
func get_facing() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


## True while a wall crash is holding the character out of control.
func is_crash_tumbling() -> bool:
	return _crash_active


func _on_ball_crashed(_contact_position: Vector3, _normal: Vector3, _strength: float) -> void:
	if reaction != Reaction.NONE:
		return
	_crash_active = true
	_crash_time_left = crash_tumble_min_time
	_crash_ground_time = 0.0
	_is_rolling = true


## Name of the clip the character is playing.
func get_current_animation() -> StringName:
	return _animation_player.current_animation if _animation_player != null else ""


func _process(delta: float) -> void:
	_follow_ball(delta)
	_update_animation(delta)


func _follow_ball(delta: float) -> void:
	global_position = ball.get_global_transform_interpolated().origin
	var flat_velocity := Vector3(ball.linear_velocity.x, 0.0, ball.linear_velocity.z)
	var speed: float = flat_velocity.length()
	var moving: bool = reaction == Reaction.NONE
	_update_rolling(speed, moving, delta)
	_update_float(speed, moving, delta)
	if moving and speed > turn_min_speed:
		var desired_yaw: float = atan2(-flat_velocity.x, -flat_velocity.z)
		_yaw = lerp_angle(_yaw, desired_yaw, _smooth(turn_rate, delta))
	var target_lean: float = 0.0
	if moving and ball.is_on_ground() and not _is_rolling:
		var full_lean: float = max_lean_degrees + (float_lean_degrees if _floats else 0.0)
		target_lean = deg_to_rad(full_lean) * clampf(speed / lean_full_speed, 0.0, 1.0)
	_lean = lerpf(_lean, target_lean, _smooth(lean_rate, delta))
	_update_tumble(speed, delta)
	# Upright in world space; lean and tumble tip the head forward (-Z) around the local X axis.
	global_basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -(_lean + _tumble)) \
		* Basis.from_scale(Vector3.ONE * model_scale)


func _update_rolling(ground_speed: float, moving: bool, delta: float) -> void:
	if _crash_active:
		_crash_time_left -= delta
		_crash_ground_time = _crash_ground_time + delta if ball.is_on_ground() else 0.0
		# Out of control for the whole hop: until the minimum time has passed
		# and the ball has settled back onto something it can roll on.
		_crash_active = moving and (_crash_time_left > 0.0 or _crash_ground_time < crash_settle_time)
		if _crash_active:
			_is_rolling = true
			return
	_upright_time_left = maxf(_upright_time_left - delta, 0.0)
	if not moving or _upright_time_left > 0.0:
		_is_rolling = false
	elif _is_rolling:
		_is_rolling = ground_speed > roll_exit_speed
	elif ground_speed > roll_min_speed and ball.is_on_ground():
		_is_rolling = true
		lost_control.emit()


## Rises while gliding along the ground; anything else settles it again.
func _update_float(ground_speed: float, moving: bool, delta: float) -> void:
	if not _floats:
		return
	var gliding: bool = moving and not _is_rolling and ball.is_on_ground() and ground_speed > run_min_speed
	_float_amount = lerpf(_float_amount, 1.0 if gliding else 0.0, _smooth(float_rate, delta))
	_float_time = fposmod(_float_time + delta * float_bob_rate, 1.0)
	global_position.y += _float_amount * (float_height + float_bob * sin(TAU * _float_time))


func _update_tumble(ground_speed: float, delta: float) -> void:
	if _is_rolling:
		# The ball's own spin keeps the tumble going after a crash, when it is
		# spinning fast but barely moving along the ground.
		var ball_spin_rate: float = maxf(ground_speed / ball.ball_radius, ball.angular_velocity.length())
		_tumble = fposmod(_tumble + ball_spin_rate * roll_spin_factor * delta, TAU)
		return
	if is_zero_approx(_tumble):
		return
	# Finish the current turn forward instead of spinning back, unless it has
	# barely started one (then tip back rather than doing a whole extra flip).
	var upright: float = TAU if _tumble > PI * 0.25 else 0.0
	_tumble = lerpf(_tumble, upright, _smooth(roll_recover_rate, delta))
	if absf(upright - _tumble) < 0.01:
		_tumble = 0.0


func _update_animation(delta: float) -> void:
	if ball.is_on_ground():
		_air_time = 0.0
	else:
		_air_time += delta
	var speed: float = ball.linear_velocity.length()
	var clip: StringName = ANIM_IDLE
	var playback: float = 1.0
	match reaction:
		Reaction.CELEBRATE:
			clip = ANIM_CELEBRATE
		Reaction.PANIC:
			clip = ANIM_PANIC
		_:
			if _is_rolling:
				clip = ANIM_ROLL
			elif _air_time > air_delay:
				clip = ANIM_AIR
			elif speed > run_min_speed and _floats:
				if _animation_player != null and _animation_player.has_animation(ANIM_FLOAT):
					clip = ANIM_FLOAT
			elif speed > run_min_speed:
				clip = ANIM_RUN
				playback = clampf(speed / run_reference_speed, run_min_playback, run_max_playback)
	if _animation_player == null:
		return
	if _animation_player.current_animation != clip:
		_play(clip, blend_time)
	_animation_player.speed_scale = playback


## Optional: without a level the character still runs, idles and jumps.
func _connect_level(level: Level) -> void:
	if level == null:
		return
	level.level_completed.connect(play_reaction.bind(Reaction.CELEBRATE))
	level.ball_fell_out.connect(play_reaction.bind(Reaction.PANIC))
	level.respawn_started.connect(clear_reaction)


## Frame-rate independent smoothing weight.
func _smooth(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)
