class_name LavaGolem
extends Node3D
## Boss: a golem that stands in the lava next to a round arena. It rises once the
## ball gets there. Each round ends with a slam that leaves its fist stuck in the
## floor: the arm is a ramp then, up to the core in its chest. Ram that three
## times and it sinks, until its flat back is a bridge to what it guarded.
##   Round 1: the slam that gets stuck.
##   Round 2: first it plants a fist in the middle and sweeps fire around it.
##     Magma wells up around the fist, so there's no creeping around next to it.
##   Round 3: first two slams, one with each arm, while jets burn on the floor.
## Nothing shows on the floor where it will strike. Its body tells: it turns with the
## ball as it raises its fist, then winds up with a roar, glows and holds still. From
## then on it's committed, and the ball has to get out of the way. After a fall the golem keeps
## its hits and starts its round over. An attack the ball leaves the arena for
## comes again, so it can't be sat out. Its curse disables the character's power
## for as long as the ball is shut in with it, and the camera faces it.
## Origin: its middle, at the height of the arena's floor. It faces local +Z,
## where the arena's middle is `arena_distance` away.

## Its fist or its magma hits the ball (hook for damage). Its flames are FireJets of their own.
signal struck(ball: Ball)
signal woke
## It has risen all the way.
signal has_risen
## The core was rammed; `hits` so far.
signal hurt(hits: int)
## It has collapsed, and its back can be rolled across.
signal defeated
## The stage starts over: it's back under the lava.
signal went_dormant

enum State { DORMANT, RISING, WAITING, AIMING, WARNING, SLAMMING, PLANTED, LIFTING, HURT, COLLAPSING, DEFEATED }
enum Attack { WHEEL, SLAM, STUCK_SLAM }

## How far below the arena its feet start: all of it is under the lava.
const BURIED_DEPTH: float = 21.0
const TORSO_TOP: float = 7.4
const CORE_CENTRE := Vector3(0.0, 4.9, 2.6)
const PLATE_OFFSET: float = 0.86
const PLATE_OPEN_OFFSET: float = 2.7
const SHOULDER := Vector3(4.9, 5.2, 0.0)
const FIST_AT: float = 15.6
## The ball's middle this close to the middle of its arm or its fist is a hit.
const BLOW_HALF_WIDTH: float = 2.2
const BLOW_FIST_RADIUS: float = 3.3
## Of its rise, until it's up; then it roars.
const RISEN_SHARE: float = 0.6
## Of the time it's hurt, until it pulls itself together and roars.
const REEL_SHARE: float = 0.45
## Between two tugs at its stuck fist.
const TUG_TIME: float = 1.5
## The ball has to be this far inside before the way back closes behind it.
const ENTRANCE_DEPTH: float = 1.0
## Still on the arena, right at its edge.
const EDGE_MARGIN: float = 0.6
## Beyond the gate.
const LET_OUT_MARGIN: float = 2.4
const ROCK: Material = preload("res://materials/stages/golem_rock.tres")
const MAGMA: Material = preload("res://materials/stages/lava_column.tres")

@export var ball: Ball
## It stays under the lava until the ball has reached this one. Optional, and not
## there in Time Attack.
@export var checkpoint: Checkpoint

@export_group("Arena")
@export_range(1.0, 50.0, 0.1, "suffix:m") var arena_distance: float = 12.4
@export_range(1.0, 50.0, 0.1, "suffix:m") var arena_radius: float = 9.2
## It turns no further than this, so its fist always lands on the floor.
@export_range(0.0, 90.0, 1.0, "suffix:°") var aim_limit: float = 26.0

@export_group("Rhythm")
@export_range(0.1, 10.0, 0.1, "suffix:s") var rise_time: float = 2.8
@export_range(0.1, 5.0, 0.05, "suffix:s") var aim_time: float = 1.1
## From its roar, when it's committed, to the blow, in each round.
@export var warning_times: Array[float] = [1.9, 1.6, 1.4]
## How long the fist stays stuck, in each round.
@export var stuck_times: Array[float] = [9.0, 8.0, 7.5]
@export_range(0.1, 5.0, 0.05, "suffix:s") var lift_time: float = 0.8
@export_range(0.1, 10.0, 0.1, "suffix:s") var hurt_time: float = 2.0
@export_range(0.1, 10.0, 0.1, "suffix:s") var collapse_time: float = 3.4

@export_group("Fire Wheel")
@export_range(1.0, 180.0, 1.0, "suffix:°/s") var wheel_speed: float = 46.0
## How far the flames travel around.
@export_range(10.0, 1080.0, 5.0, "suffix:°") var wheel_turn: float = 360.0
## How far from the middle the magma around its fist burns.
@export_range(0.0, 20.0, 0.1, "suffix:m") var magma_radius: float = 4.8
## Speed the ball is thrown out of it at (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var magma_push: float = 5.0
## Minimum time between two burns.
@export_range(0.05, 5.0, 0.05, "suffix:s") var magma_cooldown: float = 0.7

@export_group("Kick")
## Sideways, out from under its fist (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 7.5
## Back to the arena after ramming the core: forward and up.
@export var core_kick := Vector2(6.5, 5.5)

@export_group("Sound")
## Swap for any AudioStream, or clear it for none.
@export var roar_sound: AudioStream = preload("res://assets/audio/golem_roar.wav")
@export var slam_sound: AudioStream = preload("res://assets/audio/golem_slam.wav")
@export var hurt_sound: AudioStream = preload("res://assets/audio/golem_hurt.wav")
@export var swing_sound: AudioStream = preload("res://assets/audio/log_swing.wav")
@export var rise_sound: AudioStream = preload("res://assets/audio/rock_sink.wav")

var state: State = State.DORMANT
var hits: int = 0

## Each round's attacks. If the core isn't rammed, they start over.
var _rounds: Array[Array] = [
	[Attack.STUCK_SLAM],
	[Attack.WHEEL, Attack.STUCK_SLAM],
	[Attack.SLAM, Attack.SLAM, Attack.STUCK_SLAM],
]
var _attack_index: int = 0
var _time: float = 0.0
var _yaw: float = 0.0
## Which way the blow goes that it's committed to.
var _strike_yaw: float = 0.0
var _motion := GolemMotion.new()
## Of its waist, below or at the arena's floor.
var _height: float = 0.0
## How far it trembles.
var _tremble: float = 0.0
var _camera_focus: Node3D
## In this state: the second half of it has begun.
var _has_turned: bool = false
## The arm that strikes: 0 = left (local -X), 1 = right.
var _striking: int = 1
var _is_ball_shut_in: bool = false
## During this attack, so it doesn't count.
var _has_ball_left: bool = false
## The arm waits until the ball is out of the way before it gets solid.
var _is_getting_solid: bool = false
var _wheel_direction: float = 1.0
var _openness: float = 0.0
## How far the magma has spread: 0 = none, 1 = up to magma_radius.
var _magma_spread: float = 0.0
var _magma_cooldown_left: float = 0.0
var _level: Level
var _arms: Array[GolemArm] = []
## Between each shoulder and elbow.
var _strand_meshes: Array[MeshInstance3D] = []
var _strand_shapes: Array[CollisionShape3D] = []
var _rock_meshes: Array[MeshInstance3D] = []
var _head_parts: Array[Node3D] = []
var _plates: Array[Node3D] = []
## The solid shapes of the head and the plates, and what each one moves with.
var _held_shapes: Dictionary[CollisionShape3D, Node3D] = {}

@onready var _torso: AnimatableBody3D = $Torso
@onready var _core: MeshInstance3D = $Torso/Core
@onready var _core_trigger: Area3D = $Torso/CoreTrigger
@onready var _head: Node3D = $Torso/Head
@onready var _eyes: Array[Node3D] = [$Torso/Head/EyeLeft, $Torso/Head/EyeRight]
@onready var _jaw: Node3D = $Torso/Head/Jaw
@onready var _wheel: Node3D = $Wheel
@onready var _wheel_flames: Array[FireJet] = [$Wheel/FlameA, $Wheel/FlameB]
@onready var _magma: MeshInstance3D = $Magma
@onready var _floor_jets: Array[Node] = $FloorJets.get_children()
@onready var _dust: GPUParticles3D = $Dust
@onready var _chips: GPUParticles3D = $Chips
@onready var _splash: GPUParticles3D = $Splash
@onready var _voice: AudioStreamPlayer3D = $Torso/Voice
@onready var _impact: AudioStreamPlayer3D = $Dust/Impact
@onready var _bar: CanvasLayer = $BossBar
@onready var _pips: StatPips = $BossBar/Pips


func _ready() -> void:
	assert(ball != null, "LavaGolem: 'ball' is not assigned.")
	_level = Level.find_around(self)
	_build()
	ball.teleported.connect(_on_ball_teleported)
	_go_dormant()


## What it's going to do, or doing, in this part of the round.
func get_attack() -> Attack:
	return _rounds[mini(hits, _rounds.size() - 1)][_attack_index] as Attack


## The way up to the core is there.
func is_core_open() -> bool:
	return state == State.PLANTED and get_attack() == Attack.STUCK_SLAM


## Where the stuck arm starts and where it ends, on its top.
func get_ramp_start() -> Vector3:
	return _arms[_striking].to_global(Vector3(0.0, 0.0, GolemArm.LENGTH))


func get_ramp_end() -> Vector3:
	return _arms[_striking].global_position


## Seconds until the next change, while it warns or is stuck.
func get_time_left() -> float:
	return maxf(_get_duration() - _time, 0.0)


## How far a place on the floor is from where the blow lands; less than 0 = in it.
func get_distance_to_blow(place: Vector3) -> float:
	var at: Vector3 = _seen_from_blow(place)
	if get_attack() == Attack.WHEEL:
		return Vector2(at.x, at.z - arena_distance).length() - BLOW_FIST_RADIUS
	var fist: float = Vector2(at.x, at.z - FIST_AT).length() - BLOW_FIST_RADIUS
	return minf(fist, absf(at.x) - BLOW_HALF_WIDTH) if at.z < FIST_AT else fist


## The ball has been at the checkpoint before the arena, or there is none.
func is_unlocked() -> bool:
	return not is_instance_valid(checkpoint) or checkpoint.is_queued_for_deletion() or checkpoint.is_reached


func is_ball_shut_in() -> bool:
	return _is_ball_shut_in


func is_ball_inside() -> bool:
	return _get_ball_distance() < arena_radius + LET_OUT_MARGIN


## An opening scene can skip the rest of its rise.
func finish_rise() -> void:
	if state == State.RISING:
		_time = _get_duration()
		_advance_state()


func wake() -> void:
	if state != State.DORMANT:
		return
	show()
	_bar.show()
	_enter(State.RISING)
	_play(_impact, rise_sound, 0.7)
	_splash.restart()
	woke.emit()


func _physics_process(delta: float) -> void:
	_time += delta
	_watch_ball()
	_advance_state()
	_focus_camera()
	_turn(delta)
	_take_stance()
	_move_body(delta)
	_place_strands()
	_open_core(delta)
	_spread_magma(delta)
	if _is_getting_solid and not _is_ball_in_arm():
		_is_getting_solid = false
		_arms[_striking].set_solid(true)


func _advance_state() -> void:
	var share: float = clampf(_time / _get_duration(), 0.0, 1.0)
	match state:
		State.DORMANT:
			if _is_ball_ready():
				wake()
		State.RISING:
			_height = -BURIED_DEPTH * (1.0 - ease(minf(share / RISEN_SHARE, 1.0), -1.8))
			if share >= RISEN_SHARE and not _has_turned:
				_has_turned = true
				_roar(0.9)
			if share >= 1.0:
				_enter(State.WAITING)
				has_risen.emit()
		State.WAITING:
			if share >= 1.0 and _is_ball_ready():
				_enter(State.AIMING)
		State.AIMING:
			if share >= 1.0:
				_enter(State.WARNING)
		State.WARNING:
			_arms[_striking].set_heat(minf(share * 2.5, 1.0))
			_arms[_striking].set_tremble(0.12 * share)
			if share >= 1.0:
				_enter(State.SLAMMING)
		State.SLAMMING:
			if share >= 1.0:
				_strike()
				_enter(State.PLANTED)
		State.PLANTED:
			_while_planted(share)
		State.LIFTING:
			if share >= 1.0:
				if not _has_ball_left:
					_attack_index = (_attack_index + 1) % _rounds[mini(hits, _rounds.size() - 1)].size()
				_enter(State.AIMING if _is_ball_ready() else State.WAITING)
		State.HURT:
			_set_heat(1.0 - share)
			if share >= REEL_SHARE and not _has_turned:
				_has_turned = true
				_roar(1.0 + 0.1 * hits)
			if share >= 1.0:
				_enter(State.WAITING)
		State.COLLAPSING:
			_collapse(share)
			if share >= 1.0:
				_enter(State.DEFEATED)
				defeated.emit()


func _get_duration() -> float:
	var round_index: int = mini(hits, _rounds.size() - 1)
	match state:
		State.RISING:
			return rise_time
		State.WAITING:
			return 0.5
		State.AIMING:
			return aim_time
		State.WARNING:
			return warning_times[round_index]
		State.SLAMMING:
			return 0.18
		State.PLANTED:
			match get_attack():
				Attack.WHEEL:
					return _wheel_flames[0].warning_time + wheel_turn / wheel_speed
				Attack.SLAM:
					return 0.5
			return stuck_times[round_index]
		State.LIFTING:
			return lift_time
		State.HURT:
			return hurt_time
		State.COLLAPSING:
			return collapse_time
	return 1.0


func _enter(to: State) -> void:
	state = to
	_time = 0.0
	_has_turned = false
	var arm: GolemArm = _arms[_striking]
	match state:
		State.WAITING:
			for side in 2:
				_arms[side].move_to(_rest_pose(side), 0.8)
		State.AIMING:
			_has_ball_left = false
			_choose_arm()
			_arms[_striking].move_to(_raised_pose(), aim_time * 0.8)
			_arms[1 - _striking].move_to(_guard_pose(1 - _striking), aim_time * 0.8)
			if hits == 2 and _attack_index == 0:
				_run_floor_jets(true)
		State.WARNING:
			_strike_yaw = 0.0 if get_attack() == Attack.WHEEL else _yaw  # from here on it's committed
			arm.move_to(_wound_pose(), 0.35)
			_play(_voice, roar_sound, 1.35)
		State.SLAMMING:
			arm.set_tremble(0.0)
			arm.move_to(_planted_pose(), _get_duration(), true)
			_play(_voice, swing_sound, 0.7)
		State.PLANTED:
			_is_getting_solid = true
			if get_attack() == Attack.WHEEL:
				_start_wheel()
			elif get_attack() == Attack.STUCK_SLAM:
				_run_floor_jets(false)
		State.LIFTING:
			_let_go_of_floor()
			arm.move_to(_rest_pose(_striking), lift_time)
		State.HURT:
			_let_go_of_floor()
			for side in 2:
				_arms[side].move_to(_flung_pose(side), hurt_time * REEL_SHARE * 0.5)
		State.COLLAPSING:
			_let_go_of_floor()
			_play(_voice, roar_sound, 0.75)
			_splash.restart()
			for side in 2:
				_arms[side].move_to(_flung_pose(side), collapse_time * 0.2)


func _while_planted(share: float) -> void:
	match get_attack():
		Attack.WHEEL:
			if _time > _wheel_flames[0].warning_time:
				_wheel.rotation.y += _wheel_direction * deg_to_rad(wheel_speed) * get_physics_process_delta_time()
		Attack.STUCK_SLAM:
			_arms[_striking].set_heat(1.0 - 0.6 * share)
			_arms[_striking].set_tremble(0.06 if get_time_left() < 1.0 else 0.0)
			for body: Node3D in _core_trigger.get_overlapping_bodies():
				if body == ball and not ball.freeze:
					_take_hit()
					return
	if share >= 1.0:
		_enter(State.LIFTING)


# ---- Striking

## The one on the ball's side; in the last round they take turns.
func _choose_arm() -> void:
	if _attack_index > 0 and get_attack() != Attack.WHEEL and hits == 2:
		_striking = 1 - _striking
	else:
		_striking = 1 if to_local(ball.global_position).x >= 0.0 else 0


func _turn(delta: float) -> void:
	if state in [State.WAITING, State.AIMING, State.LIFTING, State.HURT, State.COLLAPSING]:
		var target: float = 0.0
		var is_wheel: bool = state == State.AIMING and get_attack() == Attack.WHEEL
		if not is_wheel and state != State.COLLAPSING:
			var at: Vector3 = to_local(ball.global_position)
			target = clampf(atan2(at.x, maxf(at.z, 0.1)), -deg_to_rad(aim_limit), deg_to_rad(aim_limit))
		_yaw = move_toward(_yaw, target, deg_to_rad(75.0) * delta)
	elif state == State.WARNING and get_attack() == Attack.WHEEL:
		_yaw = move_toward(_yaw, 0.0, deg_to_rad(75.0) * delta)


## It comes down here and now.
func _strike() -> void:
	_play(_impact, slam_sound)
	var at: Vector3 = Vector3(0.0, 0.2, arena_distance if get_attack() == Attack.WHEEL else FIST_AT)
	_dust.position = Basis(Vector3.UP, _strike_yaw) * at
	_dust.restart()
	_chips.position = _dust.position
	_chips.restart()
	_motion.lean.velocity += 130.0
	_motion.lift.velocity -= 6.0
	if _level != null and _level.camera_rig != null:
		_level.camera_rig.shake(0.22, 0.45)
	var height: float = to_local(ball.global_position).y
	if ball.freeze or not _is_player_in_control() or height > 3.0 or get_distance_to_blow(ball.global_position) >= 0.0:
		return
	var away: Vector3 = _get_way_out()
	var missing_speed: float = push_speed * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	ball.take_cut(ball.global_position - away * ball.ball_radius, away, push_speed)
	struck.emit(ball)


## Over the floor while the flames warn; it only burns once they do.
func _spread_magma(delta: float) -> void:
	var is_out: bool = state == State.PLANTED and get_attack() == Attack.WHEEL
	var warning: float = _wheel_flames[0].warning_time
	_magma_spread = move_toward(_magma_spread, 1.0 if is_out else 0.0, delta / (warning if is_out else 0.5))
	_magma.visible = _magma_spread > 0.0
	_magma.scale = Vector3(maxf(_magma_spread, 0.01) * magma_radius, 1.0, maxf(_magma_spread, 0.01) * magma_radius)
	_magma_cooldown_left = maxf(_magma_cooldown_left - delta, 0.0)
	if not is_out or _time < warning or _magma_cooldown_left > 0.0 or ball.freeze:
		return
	var from_fist: Vector3 = to_local(ball.global_position) - _magma.position
	var out := Vector3(from_fist.x, 0.0, from_fist.z)
	if out.length() >= magma_radius or from_fist.y > ball.ball_radius + 0.4 or from_fist.y < 0.0:
		return
	var away: Vector3 = global_basis * (out.normalized() if out.length() > 0.05 else Vector3.BACK)
	var missing_speed: float = magma_push * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	_magma_cooldown_left = magma_cooldown
	ball.take_hit()
	struck.emit(ball)


## Sideways, to the side it's on, or in the middle to where there's more floor.
func _get_way_out() -> Vector3:
	var at: Vector3 = _seen_from_blow(ball.global_position)
	var turned: Basis = global_basis * Basis(Vector3.UP, _strike_yaw)
	if get_attack() == Attack.WHEEL:
		var from_fist := Vector3(at.x, 0.0, at.z - arena_distance)
		return turned * (from_fist.normalized() if from_fist.length() > 0.05 else Vector3.BACK)
	var side: float = signf(at.x) if absf(at.x) > 1.0 else -signf(_strike_yaw)
	return turned * Vector3(side if side != 0.0 else 1.0, 0.0, 0.0)


func _seen_from_blow(place: Vector3) -> Vector3:
	return Basis(Vector3.UP, -_strike_yaw) * to_local(place)


func _is_ball_in_arm() -> bool:
	var at: Vector3 = _arms[_striking].to_local(ball.global_position)
	return at.z > -1.0 and at.z < GolemArm.LENGTH + 0.8 and absf(at.x) < GolemArm.FIST_HALF_WIDTH + ball.ball_radius \
			and at.y < ball.ball_radius - 0.05 and at.y > -3.8


func _let_go_of_floor() -> void:
	var arm: GolemArm = _arms[_striking]
	_is_getting_solid = false
	arm.set_solid(false)
	arm.set_heat(0.0)
	arm.set_tremble(0.0)
	_stop_wheel()


# ---- Fire

## The flames start on both sides of the ball, as far from it as possible.
func _start_wheel() -> void:
	var at: Vector3 = to_local(ball.global_position) - _wheel.position
	_wheel.rotation.y = atan2(at.x, at.z)
	_wheel_direction = -_wheel_direction
	for flame: FireJet in _wheel_flames:
		flame.burn_time = wheel_turn / wheel_speed + 1.0
		flame.set_running(true)
	_wheel.show()


func _stop_wheel() -> void:
	_wheel.hide()
	for flame: FireJet in _wheel_flames:
		flame.set_running(false)


func _run_floor_jets(on: bool) -> void:
	for jet: Node in _floor_jets:
		(jet as FireJet).set_running(on)


# ---- Getting hurt

func _take_hit() -> void:
	hits += 1
	_attack_index = 0
	_pips.value = _rounds.size() - hits
	var out: Vector3 = global_basis * (Basis(Vector3.UP, _yaw) * Vector3.BACK)
	ball.linear_velocity = out * core_kick.x + Vector3.UP * core_kick.y
	ball.impacted.emit(ball.global_position - out * ball.ball_radius, out, 14.0)
	_play(_impact, hurt_sound)
	if _level != null and _level.camera_rig != null:
		_level.camera_rig.shake(0.3, 0.5)
	_motion.lean.velocity -= 220.0
	_motion.nod.velocity -= 300.0
	hurt.emit(hits)
	_enter(State.HURT if hits < _rounds.size() else State.COLLAPSING)


func _open_core(delta: float) -> void:
	_openness = move_toward(_openness, 1.0 if is_core_open() else 0.0, delta / 0.3)
	for side in 2:
		_plates[side].position.x = lerpf(PLATE_OFFSET, PLATE_OPEN_OFFSET, smoothstep(0.0, 1.0, _openness)) * (side * 2 - 1)
	var beat: float = 1.0 + 0.1 * sin(Time.get_ticks_msec() * 0.012) * _openness
	_core.scale = Vector3.ONE * beat * (1.0 + 0.5 * maxf(1.0 - _time / 0.3, 0.0) * float(state == State.HURT))


## It rears up once more, then goes down until its back is level with the arena, with
## the head gone into it.
func _collapse(share: float) -> void:
	_set_heat(1.0 - share)
	_height = -TORSO_TOP * smoothstep(0.3, 1.0, share)
	_tremble = 0.08 * (1.0 - share)
	_head.position.y = lerpf(TORSO_TOP - 0.2, TORSO_TOP - 4.0, smoothstep(0.25, 0.6, share))
	if share >= 0.3 and not _has_turned:
		_has_turned = true
		_splash.restart()
		_play(_impact, rise_sound, 0.6)
		for side in 2:
			_arms[side].move_to(_pose(side, Vector3(5.4, -9.0, 0.5), -88.0, 0.0), collapse_time * 0.5)
	if share >= 1.0:
		for part: Node3D in _arms + _strand_meshes + _head_parts:
			part.visible = false
		for shape: CollisionShape3D in _strand_shapes + _held_shapes.keys():
			shape.disabled = true
		_bar.hide()


# ---- Posture

## Where its body wants to go. The springs do the rest.
func _take_stance() -> void:
	var breath: float = sin(Time.get_ticks_msec() * 0.0021)
	# Its right arm pulls that shoulder back, its left arm the other.
	var side: float = _striking * 2.0 - 1.0
	var share: float = clampf(_time / _get_duration(), 0.0, 1.0)
	_tremble = 0.0
	match state:
		State.RISING:
			if share < RISEN_SHARE:
				_motion.strike_pose(16.0, 0.0, 0.0, 0.6)
			else:
				_take_roar_stance()
		State.WAITING, State.LIFTING:
			_motion.strike_pose(4.0 + breath * 2.0, 0.0, 0.0, 1.0, breath * 0.15)
			_motion.sway.target = sin(Time.get_ticks_msec() * 0.0013) * 2.5
		State.AIMING:
			_motion.strike_pose(-3.0 * share, side * 10.0 * share, 0.1, 0.8)
		State.WARNING:
			# Back, still, and just before the blow a bit further.
			var is_wheel: bool = get_attack() == Attack.WHEEL
			var tense: float = smoothstep(0.75, 1.0, share)
			_motion.strike_pose(-4.0 if is_wheel else -8.0 - 5.0 * tense, 0.0 if is_wheel else side * (16.0 + 5.0 * tense),
				0.9 - 0.6 * smoothstep(0.35, 0.6, share), 1.6, 0.5 if is_wheel else 0.2)
			_tremble = 0.05 * share
		State.SLAMMING:
			_motion.strike_pose(20.0, 0.0, 1.0, 1.3, -0.3)
		State.PLANTED:
			_take_planted_stance()
		State.HURT:
			if share < REEL_SHARE:
				_motion.strike_pose(-20.0, 0.0, 1.0, 0.25, 0.0)
				_motion.sway.target = sin(_time * 16.0) * 9.0
				_tremble = 0.1 * (1.0 - share / REEL_SHARE)
			else:
				_take_roar_stance()
		State.COLLAPSING:
			_motion.strike_pose(-14.0 if share < 0.3 else 10.0, 0.0, 1.0 - share, 0.2)
			_motion.sway.target = sin(_time * 7.0) * 8.0
	_look_at_ball()


func _take_roar_stance() -> void:
	_motion.strike_pose(-6.0, 0.0, 1.0, 1.4, 0.6)
	_motion.sway.target = sin(_time * 22.0) * 2.0
	_tremble = 0.05


## Its fist is in the floor: it leans on it, or tugs at it.
func _take_planted_stance() -> void:
	match get_attack():
		Attack.WHEEL:
			_motion.strike_pose(12.0, 0.0, 0.5, 1.2)
			_motion.sway.target = sin(_time * 3.0) * 5.0
		Attack.SLAM:
			_motion.strike_pose(12.0, 0.0, 0.3, 1.0)
		Attack.STUCK_SLAM:
			var tug: float = fmod(_time, TUG_TIME) / TUG_TIME
			var is_tugging: bool = _time > TUG_TIME * 0.5 and tug > 0.5
			_motion.strike_pose(-6.0 if is_tugging else 5.0, 0.0, 0.8 if is_tugging else 0.1, 0.6 if is_tugging else 1.3)
			_motion.sway.target = (6.0 if fmod(_time, TUG_TIME * 2.0) > TUG_TIME else -6.0) if is_tugging else 0.0


## Unless it has other worries.
func _look_at_ball() -> void:
	var is_roaring: bool = state in [State.RISING, State.HURT, State.COLLAPSING]
	if is_roaring:
		_motion.gaze.target = sin(_time * 9.0) * 12.0
		_motion.nod.target = -14.0 if state != State.COLLAPSING or not _has_turned else 30.0
		if state == State.RISING and not _has_turned:
			_motion.nod.target = 20.0
		return
	if is_core_open() and _motion.jaw.target > 0.5:
		_motion.nod.target = 34.0  # at its fist
		_motion.gaze.target = 0.0
		return
	var at: Vector3 = Basis(Vector3.UP, -_yaw - deg_to_rad(_motion.twist.value)) * to_local(ball.global_position)
	var down: float = rad_to_deg(atan2(TORSO_TOP + 1.0 - at.y, Vector2(at.x, at.z).length()))
	_motion.gaze.target = clampf(rad_to_deg(atan2(at.x, maxf(at.z, 0.1))), -55.0, 55.0)
	_motion.nod.target = clampf(down - _motion.lean.value, 0.0, 38.0) * 0.8
	if state == State.WARNING and _motion.jaw.target > 0.6:
		_motion.nod.target = -4.0  # up, to roar


func _move_body(delta: float) -> void:
	_motion.advance(delta)
	# Straight again by the time its back is a bridge.
	var share: float = 1.0
	if state == State.COLLAPSING:
		share = 1.0 - smoothstep(0.45, 0.85, _time / collapse_time)
	elif state == State.DEFEATED:
		share = 0.0
	var straight := Transform3D(Basis(Vector3.UP, _yaw), Vector3.UP * _height)
	var tremble := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * _tremble
	_torso.transform = Transform3D(straight.basis * _motion.get_body_basis(share), straight.origin + Vector3.UP * _motion.lift.value * share + tremble)
	_head.basis = _motion.get_head_basis()
	var opened: float = clampf(_motion.jaw.value, 0.0, 1.2)
	_jaw.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(20.0) * opened), Vector3(0.0, -0.75 * opened, 0.0))
	for eye: Node3D in _eyes:
		eye.scale = Vector3(1.0, clampf(_motion.eyes.value, 0.1, 2.0), 1.0)
	var straightened: Transform3D = _torso.transform.affine_inverse() * straight
	for side in 2:
		var arm: GolemArm = _arms[side]
		var is_held: bool = side == _striking and state in [State.SLAMMING, State.PLANTED]
		arm.hold = move_toward(arm.hold, 1.0 if is_held else 0.0, delta / (0.15 if is_held else 0.4))
		var wobble := Vector3(0.0, sin(Time.get_ticks_msec() * 0.0021 + side * 1.3), 0.0) * 0.3
		arm.advance(delta, straightened, wobble)


## With its arms wide.
func _roar(pitch: float) -> void:
	_play(_voice, roar_sound, pitch)
	for side in 2:
		_arms[side].move_to(_roar_pose(side), 0.35)
	if _level != null and _level.camera_rig != null and not get_tree().paused:
		_level.camera_rig.shake(0.14, 0.8)


func _set_heat(heat: float) -> void:
	for mesh: MeshInstance3D in _rock_meshes:
		mesh.set_instance_shader_parameter(&"heat", heat)


# ---- Starting over

func _go_dormant() -> void:
	hits = 0
	_calm_down()
	hide()
	_bar.hide()
	_pips.value = _rounds.size()
	_head.position.y = TORSO_TOP - 0.2
	for part: Node3D in _arms + _strand_meshes + _head_parts:
		part.visible = true
	for shape: CollisionShape3D in _strand_shapes + _held_shapes.keys():
		shape.disabled = false
	for side in 2:
		_arms[side].move_to(_folded_pose(side), 0.0)
	_yaw = 0.0
	_height = -BURIED_DEPTH
	_motion.rest()
	_enter(State.DORMANT)
	went_dormant.emit()


func _calm_down() -> void:
	_attack_index = 0
	for arm: GolemArm in _arms:
		arm.set_solid(false)
		arm.set_heat(0.0)
		arm.set_tremble(0.0)
	_is_getting_solid = false
	_magma_spread = 0.0
	_stop_wheel()
	_run_floor_jets(false)
	_set_heat(0.0)


## Back at a checkpoint it waits for the ball; from the stage's start all begins
## anew, except in Time Attack, which has no checkpoints to come back to.
func _on_ball_teleported() -> void:
	_shut_in(false)
	if state == State.DORMANT:
		return
	if _level != null and not _level.is_time_attack() and not _level.has_reached_checkpoint():
		_go_dormant()
	elif state == State.COLLAPSING:
		_time = _get_duration()
	elif state != State.DEFEATED:
		_calm_down()
		_height = 0.0
		_motion.rest()
		_enter(State.WAITING)


func _is_ball_ready() -> bool:
	return _is_player_in_control() and not get_tree().paused and _is_ball_shut_in and _get_ball_distance() < arena_radius + EDGE_MARGIN \
			and _get_ball_height() > 0.0 and _get_ball_height() < 9.0


func _get_ball_distance() -> float:
	var at: Vector3 = to_local(ball.global_position)
	return Vector2(at.x, at.z - arena_distance).length()


func _get_ball_height() -> float:
	return to_local(ball.global_position).y


## The way back closes behind the ball, and opens for one that got out anyway.
func _watch_ball() -> void:
	var distance: float = _get_ball_distance()
	if distance > arena_radius + EDGE_MARGIN:
		_has_ball_left = true
	if state in [State.COLLAPSING, State.DEFEATED]:
		var power: CharacterPower = CharacterHandling.find_power(ball)
		if power != null:
			power.break_curse()
		_shut_in(false)
	elif not _is_ball_shut_in:
		_shut_in(is_unlocked() and _is_player_in_control() and distance < arena_radius - ENTRANCE_DEPTH and _get_ball_height() > 0.0 and _get_ball_height() < 9.0)
	elif distance > arena_radius + LET_OUT_MARGIN and ball.is_on_ground():
		_shut_in(false)


func _shut_in(is_in: bool) -> void:
	if is_in == _is_ball_shut_in:
		return
	_is_ball_shut_in = is_in
	_focus_camera()
	var power: CharacterPower = CharacterHandling.find_power(ball)
	if power != null and is_in:
		power.curse()
	elif power != null:
		power.lift_curse()


## On the golem, also while it falls. During the fire wheel on the fist in the middle:
## that way it never gets between the camera and the ball that goes around it.
func _focus_camera() -> void:
	if _level == null or _level.camera_rig == null:
		return
	var focus: Node3D = null
	if _is_ball_shut_in or state == State.COLLAPSING:
		focus = _magma if get_attack() == Attack.WHEEL and state in [State.WARNING, State.SLAMMING, State.PLANTED] else self as Node3D
	if focus != _camera_focus:
		_camera_focus = focus
		_level.camera_rig.focus_on(focus)


func _is_player_in_control() -> bool:
	return _level == null or _level.state == Level.State.PLAYING


# ---- Poses

func _pose(side: int, elbow: Vector3, degrees_down: float, degrees_out: float) -> Transform3D:
	var side_sign: float = side * 2.0 - 1.0
	return Transform3D(Basis(Vector3.UP, deg_to_rad(degrees_out) * side_sign) * Basis(Vector3.RIGHT, deg_to_rad(degrees_down)),
		Vector3(elbow.x * side_sign, elbow.y, elbow.z))


func _folded_pose(side: int) -> Transform3D:
	return _pose(side, Vector3(5.4, 4.6, 0.5), -88.0, 0.0)


## Its fists up beside its chest, like a boxer.
func _rest_pose(side: int) -> Transform3D:
	return _pose(side, Vector3(6.6, 3.6, -4.0), -28.0, 22.0)


## The arm that doesn't strike makes room.
func _guard_pose(side: int) -> Transform3D:
	return _pose(side, Vector3(7.2, 3.4, -3.0), -24.0, 48.0)


func _roar_pose(side: int) -> Transform3D:
	return _pose(side, Vector3(6.8, 5.0, -1.0), -42.0, 72.0)


func _flung_pose(side: int) -> Transform3D:
	return _pose(side, Vector3(6.4, 6.0, -1.0), -68.0, 55.0)


func _raised_pose() -> Transform3D:
	if get_attack() == Attack.WHEEL:
		return _planted_pose().translated(Vector3.UP * 4.0)
	return _pose(_striking, Vector3(4.9, 3.8, -2.2), -56.0, 0.0)


## As far back as it gets, right before the blow.
func _wound_pose() -> Transform3D:
	if get_attack() == Attack.WHEEL:
		return _planted_pose().translated(Vector3.UP * 6.0)
	return _pose(_striking, Vector3(4.8, 3.8, -1.6), -84.0, 0.0)


## The end of the top is level with the floor, and the fist is in it.
func _planted_pose() -> Transform3D:
	if get_attack() == Attack.WHEEL:
		var down: float = deg_to_rad(50.0)
		var elbow := Vector3(0.0, sin(down), arena_distance / GolemArm.LENGTH - cos(down)) * GolemArm.LENGTH
		return _pose(_striking, elbow, 50.0, 0.0)
	return _pose(_striking, Vector3(0.0, 3.2, 3.6), rad_to_deg(asin(3.2 / GolemArm.LENGTH)), 0.0)


# ---- Body

func _build() -> void:
	var upright := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	_add_rock(_torso, [Vector4(3.0, 2.2, 0.0, -5.0), Vector4(3.4, 2.7, 0.0, 0.0), Vector4(4.3, 3.1, 0.0, 4.2), Vector4(3.9, 3.0, 0.0, TORSO_TOP)], upright, 0.0, 1)
	for side in 2:
		var shoulder: Array[Vector4] = [Vector4(1.1, 1.1, 0.0, -1.9), Vector4(2.0, 1.9, 0.0, -0.6), Vector4(2.0, 1.9, 0.0, 0.7), Vector4(1.1, 1.1, 0.0, 1.8)]
		_add_rock(_torso, shoulder, upright, 0.12, 4 + side, Vector3(SHOULDER.x * (side * 2 - 1), SHOULDER.y, SHOULDER.z))
	for part: Node3D in _add_rock(_torso, [Vector4(1.7, 1.5, 0.0, 0.0), Vector4(2.3, 1.95, 0.0, 1.2), Vector4(1.8, 1.5, 0.0, 3.1)], upright, 0.1, 6, Vector3(0.0, 0.0, 1.1), _head):
		_head_parts.append(part)
	_head_parts.append(_head)
	_add_rock(_torso, [Vector4(1.7, 0.55, 0.0, 0.0), Vector4(1.45, 0.45, 0.0, 1.5)], Basis.IDENTITY, 0.1, 12, Vector3(0.0, 0.4, 2.1), _jaw)
	for side in 2:
		var plate := Node3D.new()
		_torso.add_child(plate)
		plate.position = Vector3(0.0, CORE_CENTRE.y, 4.0)
		_plates.append(plate)
		_add_rock(_torso, [Vector4(0.86, 1.7, 0.0, -0.3), Vector4(0.7, 1.4, 0.0, 0.4)], Basis.IDENTITY, 0.1, 9 + side, Vector3.ZERO, plate)
	for side in 2:
		var arm := GolemArm.new()
		arm.name = ["ArmLeft", "ArmRight"][side]
		_torso.add_child(arm)
		_arms.append(arm)
		_add_strand()


## A solid rock on the torso. With a holder it moves along with that.
func _add_rock(body: AnimatableBody3D, outlines: Array[Vector4], axis: Basis, roughness: float, rock_seed: int, at := Vector3.ZERO, holder: Node3D = null) -> Array[Node3D]:
	var rings: Array[PackedVector3Array] = RockHull.outline_corners(outlines, axis, roughness, rock_seed)
	var added: Array[Node3D] = []
	var shape := CollisionShape3D.new()
	shape.shape = RockHull.create_shape(rings)
	shape.position = at
	body.add_child(shape)
	if holder != null:
		_held_shapes[shape] = holder
		shape.set_meta(&"offset", at)
	var mesh := MeshInstance3D.new()
	mesh.mesh = RockHull.create_mesh(rings, ROCK)
	mesh.position = at
	(holder if holder != null else body as Node3D).add_child(mesh)
	_rock_meshes.append(mesh)
	added.append(mesh)
	return added


func _add_strand() -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.5, 1.0, 1.5)
	box.material = MAGMA
	mesh.mesh = box
	_torso.add_child(mesh)
	_strand_meshes.append(mesh)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = box.size
	_torso.add_child(shape)
	_strand_shapes.append(shape)


## Magma that holds the elbows, however far away they are.
func _place_strands() -> void:
	var into_torso: Transform3D = _torso.global_transform.affine_inverse()
	for shape: CollisionShape3D in _held_shapes:
		shape.transform = into_torso * _held_shapes[shape].global_transform * Transform3D(Basis.IDENTITY, shape.get_meta(&"offset") as Vector3)
	for side in 2:
		var from := Vector3(SHOULDER.x * (side * 2 - 1), SHOULDER.y, SHOULDER.z)
		var to: Vector3 = _arms[side].transform * Vector3(0.0, -0.9, 0.5)
		var along: Vector3 = to - from
		var length: float = maxf(along.length(), 0.1)
		var up: Vector3 = along / length
		var right: Vector3 = up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		var turned := Basis(right, up, right.cross(up))
		_strand_meshes[side].transform = Transform3D(turned.scaled_local(Vector3(1.0, length, 1.0)), (from + to) * 0.5)
		_strand_shapes[side].transform = Transform3D(turned, (from + to) * 0.5)
		(_strand_shapes[side].shape as BoxShape3D).size.y = length


func _play(player: AudioStreamPlayer3D, sound: AudioStream, pitch: float = 1.0) -> void:
	if sound == null:
		return
	player.stream = sound
	player.pitch_scale = pitch
	player.play()
