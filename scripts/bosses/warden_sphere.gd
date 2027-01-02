class_name WardenSphere
extends Node3D
## The Chaos Sphere the Warden is locked up in for its third phase. Each round it first
## throws many small things around (see WardenStorm). Then it takes aim, spins on the spot,
## charges, and can't stop in time: it's as heavy as it looks. After the last charge of
## a round it wobbles at the edge of the hall: ram it then, and it goes over.
## What comes in a round, and in which order, is never the same twice in a row (ROUNDS):
##   Round 1: a charge or two.
##   Round 2: after a charge it may rush: straight back from the edge, with hardly a pause.
##     From now on its charges throw embers out to both sides.
##   Round 3: leaps on top of the ball too (its shadow follows it), up to two in a row.
## In front of the gates it bounces off, and charges again.
## The Warden itself is drawn by its owner, who also runs this with advance().
## All places are seen from its parent. Origin: the middle of the hall, on its floor.

## It hits the ball, which should go `away`.
signal hit(away: Vector3)
## The ball has rammed it off the edge, moving `toward` it.
signal tipped(toward: Vector3)
signal tickled
## Something heavy: on the floor, or against a gate.
signal thudded(place: Vector3, strength: float)
signal made_sound(sound: AudioStream, pitch: float)
## It's far below the hall.
signal fell(place: Vector3)

enum Move { RESTING, PROWLING, STORMING, AIMING, CHARGING, WOBBLING, BOUNCING, LEAPING, DROPPING, TIPPING, GONE, RETURNING }
enum Attack { STORM, CHARGE, SLAM, RUSH }

const RADIUS: float = 2.1
## It hits the ball from this close.
const MARGIN: float = 0.12
## Its middle gets this far out.
const EDGE: float = 14.7
## The gates stop it: this far to each side of them, and this far from the middle of the hall.
const ENTRANCE_ANGLE: float = 24.0
const THRONE_ANGLE: float = 31.0
const ENTRANCE_REACH: float = 12.75
const THRONE_REACH: float = 13.2
const ROAM: float = 8.0
const LEAP_HEIGHT: float = 15.0
const GRAVITY: float = 24.0
const DEPTH: float = -13.0
## The last time it bursts right there.
const LAST_DEPTH: float = -5.0
const TINT := Color(0.42, 0.08, 0.6)
## For as long as it charges, and for as long as it wobbles (one swing long, and looped).
const ROLL_SOUND: AudioStream = preload("res://assets/audio/boulder_roll.wav")
const TEETER_SOUND: AudioStream = preload("res://assets/audio/sphere_teeter.wav")
const SHELL_SHADER: Shader = preload("res://materials/ball_shell.gdshader")
const SHADOW: Material = preload("res://materials/stages/world_shadow.tres")

## What each round can be like. The last attack is repeated until it's rammed at the edge.
const ROUNDS: Array[Array] = [
	[
		[Attack.STORM, Attack.CHARGE],
		[Attack.CHARGE, Attack.STORM, Attack.CHARGE],
	],
	[
		[Attack.STORM, Attack.CHARGE, Attack.RUSH],
		[Attack.CHARGE, Attack.RUSH, Attack.STORM, Attack.CHARGE],
		[Attack.CHARGE, Attack.STORM, Attack.CHARGE, Attack.RUSH],
	],
	[
		[Attack.STORM, Attack.CHARGE, Attack.SLAM, Attack.CHARGE, Attack.RUSH],
		[Attack.SLAM, Attack.SLAM, Attack.STORM, Attack.CHARGE, Attack.RUSH],
		[Attack.CHARGE, Attack.RUSH, Attack.STORM, Attack.SLAM, Attack.CHARGE],
	],
]
## A ball closer than this gets the whole run-up instead of a rush.
const RUSH_DISTANCE: float = 7.0

@export var charge_speeds: Array[float] = [10.5, 11.5, 12.4]
## It still turns with the ball.
@export_range(0.1, 5.0, 0.05, "suffix:s") var aim_time: float = 0.35
## The rest: the time to get out of its way.
@export var commit_times: Array[float] = [0.9, 0.85, 0.8]
## The same when it rushes, and how long it takes to catch itself before.
@export_range(0.1, 5.0, 0.05, "suffix:s") var rush_commit_time: float = 0.75
@export_range(0.05, 2.0, 0.05, "suffix:s") var rush_pause: float = 0.35
## From one ember to the next that a charge throws out, to one side and the other in turn,
## in each round. 0 = none.
@export var ember_spacings: Array[float] = [0.0, 3.4, 2.9]
@export var prowl_times: Array[float] = [1.0, 0.8, 0.6]
## How long it wobbles at the edge.
@export var wobble_times: Array[float] = [6.0, 5.5, 5.0]
@export_range(0.1, 5.0, 0.05, "suffix:s") var leap_time: float = 0.5
## In the air above the ball, before it's committed.
@export_range(0.1, 5.0, 0.05, "suffix:s") var hover_time: float = 0.8
@export_range(0.1, 20.0, 0.1, "suffix:m/s") var shadow_speed: float = 6.5
@export_range(0.1, 5.0, 0.05, "suffix:s") var drop_time: float = 0.75
## The ball has to be at least this fast.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var ram_speed: float = 4.0

## How far from the middle it rolls around during its storm, in each round.
@export var storm_radii: Array[float] = [0.0, 4.5, 0.0]

var storm := WardenStorm.new()
var move: Move = Move.RESTING
## Of its middle.
var place := Vector3(0.0, RADIUS, 0.0)
var velocity := Vector3.ZERO
## Which way the Warden in it looks.
var yaw: float = 0.0
var round_index: int = 0
## How fast its shell turns, in m/s along the floor.
var spin: float = 0.0

## What comes in this round. There's none before the first one.
var _plan: Array = []
var _attack_index: int = 0
## Since the last ember, and how many there have been.
var _ember_way: float = 0.0
var _embers: int = 0
var _time: float = 0.0
var _way := Vector3.BACK
var _end := Vector3.ZERO
var _is_end_blocked: bool = false
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _is_last: bool = false
var _is_rushing: bool = false
var _is_committed: bool = false
var _is_tickled: bool = false
var _ball_velocity := Vector3.ZERO
var _solid := AnimatableBody3D.new()
var _shape := CollisionShape3D.new()
var _shell := Node3D.new()
var _bands: Array[MeshInstance3D] = []
var _glass := ShaderMaterial.new()
var _shadow: MeshInstance3D
var _sound := AudioStreamPlayer3D.new()


func _ready() -> void:
	_build()
	add_child(storm)
	_sound.unit_size = 20.0
	_sound.max_distance = 120.0
	_sound.bus = &"Sounds"
	add_child(_sound)
	hit.connect(func(_away: Vector3) -> void: storm.spare())
	put_away()


func get_attack() -> Attack:
	return _plan[_attack_index] as Attack


func is_wobbling() -> bool:
	return move == Move.WOBBLING


## It can't change where it goes anymore.
func is_committed() -> bool:
	return _is_committed


## Where a leap will come down.
func get_shadow_place() -> Vector3:
	return _shadow.position * Vector3(1.0, 0.0, 1.0)


func get_time_left() -> float:
	return maxf(_get_duration() - _time, 0.0)


## Less than 0 = the ball would be hit there.
func get_distance_to_strike(at: Vector3, ball_radius: float) -> float:
	var flat: Vector3 = at * Vector3(1.0, 0.0, 1.0)
	var here: Vector3 = _flat(place)
	var reach: float = _get_reach(ball_radius)
	if move in [Move.LEAPING, Move.DROPPING, Move.RETURNING]:
		return flat.distance_to(get_shadow_place()) - reach
	if move in [Move.AIMING, Move.CHARGING]:
		return Geometry3D.get_closest_point_to_segment(flat, here, _flat(_end)).distance_to(flat) - reach
	return flat.distance_to(here) - reach


# ---- What its owner tells it

func put_away() -> void:
	hide()
	storm.stop()
	_shape.disabled = true
	_shadow.hide()
	move = Move.RESTING
	_sound.stop()
	velocity = Vector3.ZERO
	spin = 0.0
	_is_committed = false


## It's there, and waits.
func put(at: Vector3, for_round: int) -> void:
	put_away()
	show()
	place = _flat(at) + Vector3.UP * RADIUS
	start_round(for_round)
	_shape.disabled = false
	_place_all(0.0)
	_solid.reset_physics_interpolation()


## Only a picture, for a scene. `size`: 1 = as big as it is.
func pose(at: Vector3, size: float) -> void:
	show()
	place = at
	_shell.scale = Vector3.ONE * maxf(size, 0.01)
	_place_all(0.0)


## Rolls on from wherever a scene has left it.
func set_spin(speed: float) -> void:
	spin = speed


func start_round(which: int) -> void:
	round_index = clampi(which, 0, ROUNDS.size() - 1)
	_plan = ROUNDS[round_index].filter(func(plan: Array) -> bool: return plan != _plan).pick_random()
	_attack_index = 0


## `is_ready`: the ball is in the hall, and its player in control.
func advance(delta: float, ball: Ball, is_ready: bool) -> void:
	if not visible:
		return
	_time += delta
	var ball_at: Vector3 = get_parent_node_3d().to_local(ball.global_position)
	var can_touch: bool = not ball.freeze and is_ready
	match move:
		Move.RESTING:
			velocity = velocity.move_toward(Vector3.ZERO, 12.0 * delta)
			_roll(delta)
			if is_ready:
				_enter(Move.PROWLING)
		Move.PROWLING:
			_prowl(delta, ball_at, is_ready)
		Move.STORMING:
			_whirl(delta, ball_at)
		Move.AIMING:
			_aim(delta, ball_at)
		Move.CHARGING:
			_charge(delta)
			if can_touch and _touches(ball_at, ball.ball_radius, MARGIN):
				_ram(ball_at)
		Move.WOBBLING:
			_wobble()
			if can_touch:
				_check_ram(ball, ball_at)
			if move == Move.WOBBLING and _time >= _get_duration():
				_bounce(-_flat(place).normalized() * 5.0)
		Move.BOUNCING:
			velocity = velocity.move_toward(Vector3.ZERO, 6.0 * delta)
			_roll(delta)
			if _time >= _get_duration():
				if is_ready and get_attack() == Attack.RUSH and _flat(ball_at - place).length() > RUSH_DISTANCE:
					_take_aim(_flat(ball_at))
				else:
					_enter(Move.PROWLING)
		Move.LEAPING:
			_leap(delta, ball_at)
		Move.DROPPING:
			_drop(ball_at, ball.ball_radius, can_touch)
		Move.TIPPING:
			_tip(delta)
		Move.GONE:
			if _time >= _get_duration() and not _is_last:
				_come_back(ball_at)
		Move.RETURNING:
			_return(ball_at, ball.ball_radius, can_touch)
	# What it has thrown is gone once it goes over.
	if move == Move.TIPPING:
		storm.stop()
	storm.advance(delta, ball, ball_at, _flat(place), can_touch)
	_ball_velocity = ball.linear_velocity
	_make_solid(ball_at.distance_to(place) > RADIUS + ball.ball_radius + 0.05)
	_place_all(delta)


## Not in the air, and not before the ball is out from under it: that would be shot away.
func _make_solid(is_clear: bool) -> void:
	if move in [Move.LEAPING, Move.DROPPING, Move.TIPPING, Move.GONE, Move.RETURNING]:
		_shape.disabled = true
	elif is_clear:
		_shape.disabled = false


# ---- Its moves

func _get_duration() -> float:
	match move:
		Move.PROWLING:
			return prowl_times[round_index]
		Move.AIMING:
			return aim_time + (rush_commit_time if _is_rushing else commit_times[round_index])
		Move.WOBBLING:
			return wobble_times[round_index]
		Move.BOUNCING:
			return rush_pause if get_attack() == Attack.RUSH else 0.7
		Move.LEAPING:
			return leap_time + hover_time
		Move.DROPPING:
			return drop_time
		Move.GONE:
			return 0.35
		Move.RETURNING:
			return 1.25
	return INF


func _enter(to: Move) -> void:
	move = to
	_time = 0.0
	_is_committed = false
	_shadow.visible = to in [Move.LEAPING, Move.DROPPING, Move.RETURNING]
	_sound.stop()
	if to in [Move.CHARGING, Move.WOBBLING]:
		_sound.stream = ROLL_SOUND if to == Move.CHARGING else TEETER_SOUND
		_sound.pitch_scale = 1.3 if to == Move.CHARGING else 1.0
		_sound.play()


## To the other side of the hall, for a run-up.
func _prowl(delta: float, ball_at: Vector3, is_ready: bool) -> void:
	var here: Vector3 = _flat(place)
	var flat: Vector3 = _flat(ball_at)
	var away: Vector3 = here - flat
	var is_storm: bool = get_attack() == Attack.STORM
	var wanted: Vector3 = (here.normalized() * storm_radii[round_index]) if is_storm else _find_run_up(here, flat)
	velocity = velocity.move_toward(((wanted - here) * 2.0).limit_length(5.5), 14.0 * delta)
	_turn_to(flat - here, 6.0 * delta)
	_roll(delta)
	if not is_ready:
		_enter(Move.RESTING)
	elif is_storm:
		if _time >= _get_duration() * 0.5 and (wanted.distance_to(here) < 0.6 or _time > 2.2):
			_enter(Move.STORMING)
			storm.start(round_index, flat - here)
			made_sound.emit(preload("res://assets/audio/wind_gust.wav"), 0.8)
	elif _time >= _get_duration() and (here.length() < ROAM + 1.0 and away.length() > 8.0 or _time > 2.2):
		if get_attack() != Attack.SLAM:
			_take_aim(flat)
			_is_rushing = false
		else:
			_enter(Move.LEAPING)
			_from = place
			_shadow.position = here
			made_sound.emit(preload("res://assets/audio/scythe_cut.wav"), 0.6)


func _take_aim(at: Vector3) -> void:
	_enter(Move.AIMING)
	_is_rushing = get_attack() == Attack.RUSH
	_from = _flat(place)
	_way = (at - _from).normalized() if at.distance_to(_from) > 0.1 else Vector3.BACK
	_ember_way = 0.0
	_embers = 0
	made_sound.emit(preload("res://assets/audio/power_charge.wav"), 1.5 if _is_rushing else 1.2)


## It spins, and lets go of everything it has.
func _whirl(delta: float, ball_at: Vector3) -> void:
	var here: Vector3 = _flat(place)
	var radius: float = storm_radii[round_index]
	var wanted := Vector3.ZERO
	if radius > 0.0 and here.length() > 0.1:
		var out: Vector3 = here.normalized()
		wanted = out.cross(Vector3.UP) * 3.0 + out * (radius - here.length()) * 2.0
	velocity = velocity.move_toward(wanted if radius > 0.0 else -here * 2.0, 8.0 * delta)
	_roll(delta)
	spin = lerpf(4.0, 20.0, minf(_time / 0.6, 1.0))
	_way = _way.rotated(Vector3.UP, 2.5 * delta)
	_turn_to(_flat(ball_at) - here, 6.0 * delta)
	if not storm.is_running:
		_attack_index += 1
		_enter(Move.PROWLING)


## Far from the ball, and where its charge won't end at a gate, as near as possible.
func _find_run_up(here: Vector3, ball_at: Vector3) -> Vector3:
	var away: Vector3 = here - ball_at
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	var best: Vector3 = here
	var least: float = INF
	for i: int in 16:
		var from: Vector3 = (ball_at + away.rotated(Vector3.UP, TAU * i / 16.0) * 11.0).limit_length(ROAM)
		var way: Vector3 = (ball_at - from).normalized()
		var cost: float = from.distance_to(here) + maxf(9.0 - from.distance_to(ball_at), 0.0) * 2.0 + (12.0 if _is_at_gate(_get_exit(from, way)) else 0.0)
		if cost < least:
			least = cost
			best = from
	return best


## Where it would get to the edge.
func _get_exit(from: Vector3, way: Vector3) -> Vector3:
	var along: float = from.dot(way)
	return from + way * (-along + sqrt(maxf(along * along - from.length_squared() + EDGE * EDGE, 0.0)))


func _is_at_gate(at: Vector3) -> bool:
	var angle: float = rad_to_deg(absf(atan2(at.x, at.z)))
	return angle < ENTRANCE_ANGLE or angle > 180.0 - THRONE_ANGLE


## It spins on the spot, faster and faster, and leans back a bit.
func _aim(delta: float, ball_at: Vector3) -> void:
	var here: Vector3 = _flat(place)
	if not _is_committed:
		var to_ball: Vector3 = _flat(ball_at) - here
		if to_ball.length() > 0.5:
			var turn: float = _way.signed_angle_to(to_ball.normalized(), Vector3.UP)
			var most: float = deg_to_rad(220.0) * (1.0 - 0.7 * _time / aim_time) * delta
			_way = _way.rotated(Vector3.UP, clampf(turn, -most, most))
		_find_end()
		if _time >= aim_time:
			_is_committed = true
			made_sound.emit(preload("res://assets/audio/impact_clank.wav"), 1.5)
	var share: float = _time / _get_duration()
	velocity = velocity.move_toward(Vector3.ZERO, 14.0 * delta)
	place += velocity * delta
	place = place.lerp(_from - _way * 0.5 + Vector3.UP * RADIUS, 1.0 - exp(-6.0 * delta))
	yaw = lerp_angle(yaw, atan2(_way.x, _way.z), 1.0 - exp(-14.0 * delta))
	spin = lerpf(2.0, 22.0, share)
	if share >= 1.0:
		_enter(Move.CHARGING)
		_is_committed = true
		_find_end()


## Where the charge ends: at the edge, or in front of a gate.
func _find_end() -> void:
	var here: Vector3 = _flat(place)
	_end = _get_exit(here, _way)
	_is_end_blocked = _is_at_gate(_end)
	if _is_end_blocked:
		var line: float = ENTRANCE_REACH if _end.z > 0.0 else -THRONE_REACH
		_end = here + _way * minf((line - here.z) / _way.z, here.distance_to(_end))


func _charge(delta: float) -> void:
	var left: float = (_end - _flat(place)).dot(_way)
	var speed: float = move_toward(velocity.dot(_way), charge_speeds[round_index], 60.0 * delta)
	if not _is_end_blocked:
		# It brakes, much too late.
		speed = minf(speed, sqrt(maxf(left, 0.0) * 70.0) + 0.8)
	velocity = _way * speed
	if left > speed * delta:
		_roll(delta)
		_throw_embers(speed * delta)
		return
	place = _end + Vector3.UP * RADIUS
	if _is_end_blocked:
		thudded.emit(_end + _way * RADIUS, 0.35)
		_bounce(-_way * 5.0)
	elif _attack_index == _plan.size() - 1:
		velocity = Vector3.ZERO
		_enter(Move.WOBBLING)
	else:
		# It catches itself this time.
		_bounce(-_way * 6.0)
		_attack_index += 1


## Out to both sides of its track, and there's room between them.
func _throw_embers(rolled: float) -> void:
	var spacing: float = ember_spacings[round_index]
	_ember_way += rolled
	if spacing <= 0.0 or _ember_way < spacing:
		return
	_ember_way -= spacing
	_embers += 1
	storm.shed(_flat(place), _way.cross(Vector3.UP) * (1.0 if _embers % 2 == 0 else -1.0))


## Into the ball.
func _ram(ball_at: Vector3) -> void:
	var across: Vector3 = _way.cross(Vector3.UP)
	var flat: Vector3 = _flat(ball_at)
	var side: float = (flat - _flat(place)).dot(across)
	if absf(side) < 0.5:
		side = -flat.dot(across)
	hit.emit(_keep_inside(flat, (_way * 0.4 + across * (1.0 if side >= 0.0 else -1.0)).normalized()))
	thudded.emit(flat, 0.3)
	_bounce(-_way * 5.0)
	_attack_index = mini(_attack_index + 1, _plan.size() - 1)


## It never throws the ball off the edge.
func _keep_inside(at: Vector3, away: Vector3) -> Vector3:
	var out: float = (at + away * 5.5).length()
	return (away - at.normalized() * 1.6 * smoothstep(8.5, 12.0, out)).normalized()


func _bounce(speed: Vector3) -> void:
	velocity = speed
	_enter(Move.BOUNCING)


func _wobble() -> void:
	var out: Vector3 = _flat(_end).normalized()
	var swing: float = sin(_time * 5.0) * 0.32 + sin(_time * 11.0) * 0.05
	var before: Vector3 = place
	place = _flat(_end) + out * swing + Vector3.UP * (RADIUS - 0.12 * maxf(swing, 0.0))
	spin = (place - before).dot(out) * 60.0
	_way = out
	yaw = atan2(out.x, out.z)


func _check_ram(ball: Ball, ball_at: Vector3) -> void:
	var toward: Vector3 = place - ball_at
	var gap: float = toward.length() - RADIUS - ball.ball_radius
	if gap > 0.3:
		_is_tickled = _is_tickled and gap < 1.0
		return
	var way: Vector3 = _flat(toward).normalized()
	var speed: float = 0.0
	# It may just have bounced off.
	for its_velocity: Vector3 in [ball.linear_velocity, _ball_velocity] as Array[Vector3]:
		var seen: Vector3 = get_parent_node_3d().global_basis.inverse() * its_velocity
		if seen.dot(way) > seen.length() * 0.25:
			speed = maxf(speed, seen.length())
	if speed >= ram_speed and way.dot(_flat(place).normalized()) > 0.0:
		_is_last = round_index == ROUNDS.size() - 1
		_enter(Move.TIPPING)
		velocity = (_flat(place).normalized() * 0.8 + way * 0.2).normalized() * 5.0 + Vector3.UP * 1.5
		tipped.emit(way)
	elif speed > 1.0 and not _is_tickled:
		_is_tickled = true
		tickled.emit()


func _tip(delta: float) -> void:
	velocity.y -= GRAVITY * delta
	place += velocity * delta
	# Not through the floor, as long as it's above it.
	if _flat(place).length() < 15.2:
		place.y = maxf(place.y, RADIUS)
	spin = 12.0
	if place.y < (DEPTH if not _is_last else LAST_DEPTH):
		_enter(Move.GONE)
		fell.emit(place)


## Back up in a wide arc, to where the ball isn't.
func _come_back(ball_at: Vector3) -> void:
	_from = place
	_to = get_far_place(_flat(ball_at)) + Vector3.UP * RADIUS
	_enter(Move.RETURNING)
	_shadow.position = _flat(_to)
	_attack_index = 0
	made_sound.emit(preload("res://assets/audio/cannon_fire.wav"), 0.7)


func _return(ball_at: Vector3, ball_radius: float, can_touch: bool) -> void:
	var share: float = minf(_time / _get_duration(), 1.0)
	place = _from.lerp(_to, share)
	place.y = lerpf(_from.y, _to.y, share) + 4.0 * 16.0 * share * (1.0 - share)
	spin = 10.0
	_shadow.scale = Vector3.ONE * lerpf(0.3, 1.0, share)
	_is_committed = true
	if share >= 1.0:
		_land(ball_at, ball_radius, can_touch)


## Up, and its shadow goes after the ball.
func _leap(delta: float, ball_at: Vector3) -> void:
	var up: float = minf(_time / leap_time, 1.0)
	var target: Vector3 = _flat(ball_at).limit_length(EDGE - RADIUS)
	_shadow.position = _shadow.position.move_toward(target, shadow_speed * (1.0 + 1.5 * (1.0 - up)) * delta)
	place = _flat(place).lerp(get_shadow_place(), up) + Vector3.UP * (RADIUS + LEAP_HEIGHT * (1.0 - pow(1.0 - up, 2.0)))
	_shadow.scale = Vector3.ONE * lerpf(0.4, 0.8, clampf(_time / _get_duration(), 0.0, 1.0))
	spin = 14.0
	if _time >= _get_duration():
		_enter(Move.DROPPING)
		_is_committed = true
		_from = place
		made_sound.emit(preload("res://assets/audio/impact_clank.wav"), 1.2)


## Its shadow has stopped: it hangs there for a moment, then comes down.
func _drop(ball_at: Vector3, ball_radius: float, can_touch: bool) -> void:
	var share: float = minf(_time / _get_duration(), 1.0)
	place = get_shadow_place() + Vector3.UP * lerpf(_from.y, RADIUS, pow(share, 3.0))
	_shadow.scale = Vector3.ONE * lerpf(0.8, 1.0, share)
	if share >= 1.0:
		_attack_index += 1
		storm.splash(_flat(place))
		_land(ball_at, ball_radius, can_touch)


func _land(ball_at: Vector3, ball_radius: float, can_touch: bool) -> void:
	place.y = RADIUS
	velocity = Vector3.ZERO
	spin = 0.0
	thudded.emit(_flat(place), 0.5)
	if can_touch and ball_at.y < 3.0 and _flat(ball_at - place).length() < _get_reach(ball_radius):
		var out: Vector3 = _flat(ball_at - place)
		hit.emit(_keep_inside(_flat(ball_at), out.normalized() if out.length() > 0.2 else -_flat(place).normalized()))
	_enter(Move.BOUNCING)


## Across the hall from the ball.
func get_far_place(ball_at: Vector3) -> Vector3:
	return -ball_at.normalized() * 5.0 if ball_at.length() > 1.0 else Vector3.FORWARD * 6.0


# ---- Rolling

func _roll(delta: float) -> void:
	place += velocity * delta
	place.y = RADIUS
	spin = velocity.length()


func _turn_to(way: Vector3, share: float) -> void:
	if way.length() > 0.1:
		yaw = lerp_angle(yaw, atan2(way.x, way.z), minf(share, 1.0))


func _touches(ball_at: Vector3, ball_radius: float, margin: float) -> bool:
	return ball_at.distance_to(place) < RADIUS + ball_radius + margin


## How close to the ball it can pass along the floor, both being round.
func _get_reach(ball_radius: float) -> float:
	return sqrt(pow(RADIUS + ball_radius + MARGIN, 2.0) - pow(RADIUS - ball_radius, 2.0))


func _flat(at: Vector3) -> Vector3:
	return at * Vector3(1.0, 0.0, 1.0)


func _place_all(delta: float) -> void:
	_solid.position = place
	_sound.position = place
	# Which way it rolls: where it moves, or where it's about to.
	var way: Vector3 = _flat(velocity)
	if move in [Move.STORMING, Move.AIMING, Move.WOBBLING] or way.length() < 0.2:
		way = _way
	way = way.normalized()
	var size: Vector3 = _shell.scale
	_shell.basis = (Basis(Vector3.UP.cross(way).normalized(), spin * delta / RADIUS) * _shell.basis.orthonormalized()).scaled(size)
	# All of it tells: red = it charges, yellow = now.
	var color: Material = WardenBody.BRASS
	var tint := TINT
	if move == Move.WOBBLING:
		color = WardenBody.WEAK
		tint = Color(1.0, 0.8, 0.2)
	elif _is_committed and move != Move.RETURNING:
		color = WardenBody.DANGER
		tint = Color(1.0, 0.12, 0.2)
	_glass.set_shader_parameter(&"tint", tint)
	_glass.set_shader_parameter(&"second_color", tint.darkened(0.55))
	var beat: float = 1.0 + 0.04 * sin(_time * 11.0) if move == Move.WOBBLING else 1.0
	for band: MeshInstance3D in _bands:
		band.material_override = color
		band.scale = Vector3.ONE * beat


# ---- Building

func _build() -> void:
	_solid.collision_layer = StagePiece.STAGE_LAYER
	_solid.collision_mask = 0
	_solid.sync_to_physics = false
	_solid.add_to_group(&"camera_ignore")
	_solid.add_to_group(&"crash_ignore")
	add_child(_solid)
	var round_shape := SphereShape3D.new()
	round_shape.radius = RADIUS
	_shape.shape = round_shape
	_solid.add_child(_shape)
	_solid.add_child(_shell)
	_glass.shader = SHELL_SHADER
	_glass.set_shader_parameter(&"center_alpha", 0.14)
	_glass.set_shader_parameter(&"edge_alpha", 0.85)
	_glass.set_shader_parameter(&"shade_color", Color(0.1, 0.02, 0.2))
	var ball := SphereMesh.new()
	ball.radius = RADIUS
	ball.height = RADIUS * 2.0
	ball.radial_segments = 48
	ball.rings = 24
	ball.material = _glass
	var drawn: MeshInstance3D = _add(ball, _shell, null)
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# What was its halo: the cogwheel around the middle, and a hoop across it.
	var wheel: MeshInstance3D = _add(GearMesh.create(RADIUS + 0.1, 0.42, 22, 0, WardenBody.BRASS, RADIUS - 0.08), _shell, WardenBody.BRASS)
	var hoop: MeshInstance3D = _add(GearMesh.create(RADIUS + 0.04, 0.22, 48, 0, WardenBody.BRASS, RADIUS - 0.06), _shell, WardenBody.BRASS)
	hoop.rotation.y = PI * 0.5
	_bands = [wheel, hoop]
	for side: float in [-1.0, 1.0]:
		var stud := SphereMesh.new()
		stud.radius = 0.4
		stud.height = 0.8
		_add(stud, _shell, WardenBody.ICE if side > 0.0 else WardenBody.EMBER).position = Vector3.RIGHT * side * (RADIUS - 0.22)
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS
	disc.bottom_radius = RADIUS
	disc.height = 0.02
	disc.radial_segments = 40
	_shadow = _add(disc, self, SHADOW)
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.position.y = 0.05


func _add(mesh: Mesh, parent: Node, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance
