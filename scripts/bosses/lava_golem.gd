class_name LavaGolem
extends Node3D
## Boss: a golem that stands in the lava next to a round arena. It rises once the
## ball gets there. Each round ends with a slam that leaves its fist stuck in the
## floor: the arm is a ramp then, up to the core in its chest. Ram that three
## times and it sinks, until its flat back is a bridge to what it guarded.
##   Round 1: two quick slams, one with each arm. Each sends a shockwave of magma over
##     the floor, with gaps in it. Then the slam that gets stuck.
##   Round 2: first it plants a fist in the middle and sweeps fire around it, which turns
##     back halfway, while rocks come down on marked places. Magma wells up around the
##     fist, so there's no creeping around next to it.
##   Round 3: in a rage it smashes the edge off the arena on both sides, then strikes left,
##     right and with both fists at once, which sends a shockwave again.
## Nothing else shows on the floor where it will strike. Its body tells: it turns with the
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
enum Attack { WHEEL, SLAM, STUCK_SLAM, DOUBLE_SLAM, RAGE }

## How far below the arena its feet start: all of it is under the lava.
const BURIED_DEPTH: float = 21.0
const TORSO_TOP: float = 7.4
## Its head turns around this, when its mouth is closed.
const NECK_HEIGHT: float = 7.2
## Corners of its jaw, seen from there: these stay out of its chest.
const CHIN: Array[Vector3] = [Vector3(0.9, -0.35, 2.9), Vector3(1.5, -0.35, 2.2), Vector3(1.5, -0.35, 0.9), Vector3(1.5, 0.35, 3.6), Vector3(2.45, 0.35, 2.5), Vector3(2.45, 0.35, 0.4)]
## How far its mouth opens: its jaw goes down, and its head goes up by as much.
const JAW_ANGLE: float = 17.0
const JAW_DROP: float = 0.6
## To make room for its chin its head goes up this far. Then it stops looking down.
const MOST_STRETCH: float = 1.3
const CORE_CENTRE := Vector3(0.0, 4.9, 2.6)
const PLATE_OFFSET: float = 0.86
const PLATE_OPEN_OFFSET: float = 2.7
const SHOULDER := Vector3(4.9, 5.2, 0.0)
const FIST_AT: float = 15.6
## Its quick slams reach for the ball: this much less far, up to this much further.
const REACH_LESS: float = 1.0
const REACH_MORE: float = 2.6
## Of both fists side by side, from the middle.
const DOUBLE_OFFSET: float = 2.25
## Where its fists come down to break the edge off: this far to each side.
const RAGE_OFFSET: float = 8.0
const RAGE_FIST_RADIUS: float = 2.6
## Of the fire wheel, until it goes the other way around.
const TURNING_TIME: float = 0.8
## Nothing of it gets closer to the wall behind it than this: an elbow, and a fist.
const ELBOW_LEAST_Z: float = -1.9
const FIST_LEAST_Z: float = -0.9
## Nor a fist to the columns beside it.
const FIST_MOST_X: float = 12.0
## How steeply its arm goes down into the middle for the fire wheel. The ball has to fit under it.
const WHEEL_ARM_ANGLE: float = 45.0
## The same for the arm in the middle of the fire wheel. This far along it, and this deep
## below its top, is the middle of its wrist, and its elbow is this far to the side.
const HUB_ARM_ANGLE: float = 52.0
const HUB_WRIST_AT: float = 10.3
const HUB_WRIST_DEPTH: float = 1.3
const HUB_ELBOW_X: float = 3.6
## The ball's middle this close to the middle of its arm or its fist is a hit.
const BLOW_HALF_WIDTH: float = 2.2
const BLOW_FIST_RADIUS: float = 3.3
## Of its rise, until it's up; then it roars.
const RISEN_SHARE: float = 0.6
## Of the time it's hurt, until it pulls itself together and roars.
const REEL_SHARE: float = 0.45
## Of the throw after a hit, until its body can touch the ball again.
const PASSING_TIME: float = 0.5
## Between two tugs at its stuck fist.
const TUG_TIME: float = 1.5
## The ball has to be this far inside before the way back closes behind it.
const ENTRANCE_DEPTH: float = 1.0
## Still on the arena, right at its edge.
const EDGE_MARGIN: float = 0.6
## Beyond the gate.
const LET_OUT_MARGIN: float = 2.4
## What it looks like; the solid shapes are built in _build(). See source_art/bosses/build_golem.py.
const BODY: PackedScene = preload("res://assets/bosses/golem_body.glb")

@export var ball: Ball
## It stays under the lava until the ball has reached this one. Optional, and not
## there in Time Attack.
@export var checkpoint: Checkpoint

@export_group("Arena")
## Its edge breaks off in the last round. Without one, that part is left out.
@export var arena: GolemArena
@export_range(1.0, 50.0, 0.1, "suffix:m") var arena_distance: float = 12.4
@export_range(1.0, 50.0, 0.1, "suffix:m") var arena_radius: float = 9.2
## It turns no further than this, so its fist always lands on the floor.
@export_range(0.0, 90.0, 1.0, "suffix:°") var aim_limit: float = 26.0

@export_group("Rhythm")
@export_range(0.1, 10.0, 0.1, "suffix:s") var rise_time: float = 2.8
@export_range(0.1, 5.0, 0.05, "suffix:s") var aim_time: float = 1.1
## From its roar, when it's committed, to the blow, in each round.
@export var warning_times: Array[float] = [1.6, 1.6, 1.4]
## How long the fist stays stuck, in each round.
@export var stuck_times: Array[float] = [7.0, 7.0, 7.0]
## The same for its quick slams, and until it has pulled its fist out again.
@export var quick_aim_times: Array[float] = [0.7, 0.7, 0.4]
@export var quick_warning_times: Array[float] = [1.35, 1.3, 1.15]
@export var quick_lift_times: Array[float] = [0.6, 0.6, 0.4]
@export_range(0.1, 5.0, 0.05, "suffix:s") var double_warning_time: float = 1.55
@export_range(0.1, 5.0, 0.05, "suffix:s") var rage_warning_time: float = 1.9
@export_range(0.1, 5.0, 0.05, "suffix:s") var lift_time: float = 0.8
@export_range(0.1, 10.0, 0.1, "suffix:s") var hurt_time: float = 2.0
@export_range(0.1, 10.0, 0.1, "suffix:s") var collapse_time: float = 3.4

@export_group("Fire Wheel")
@export_range(1.0, 180.0, 1.0, "suffix:°/s") var wheel_speed: float = 46.0
## How far the flames travel around.
@export_range(10.0, 1080.0, 5.0, "suffix:°") var wheel_turn: float = 360.0
## Between two rocks that come down meanwhile.
@export_range(0.3, 10.0, 0.1, "suffix:s") var rock_interval: float = 1.7
## How far from the middle the magma around its fist burns.
@export_range(0.0, 20.0, 0.1, "suffix:m") var magma_radius: float = 4.8
## Speed the ball is thrown out of it at (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var magma_push: float = 5.0
## Minimum time between two burns.
@export_range(0.05, 5.0, 0.05, "suffix:s") var magma_cooldown: float = 0.7

@export_group("Kick")
## Sideways, out from under its fist (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 7.5
## Away from a rock that hits it, and up from a shockwave (the first times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var rock_push: float = 4.5
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var wave_hop: float = 4.5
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
	[Attack.SLAM, Attack.SLAM, Attack.STUCK_SLAM],
	[Attack.WHEEL, Attack.STUCK_SLAM],
	[Attack.RAGE, Attack.SLAM, Attack.SLAM, Attack.DOUBLE_SLAM, Attack.STUCK_SLAM],
]
var _attack_index: int = 0
var _time: float = 0.0
var _yaw: float = 0.0
## Which way the blow goes that it's committed to.
var _strike_yaw: float = 0.0
## And how far out its fist lands.
var _strike_reach: float = FIST_AT
var _motion := GolemMotion.new()
## Of its waist, below or at the arena's floor.
var _height: float = 0.0
## How far it trembles.
var _tremble: float = 0.0
var _camera_focus: Node3D
var _is_camera_high: bool = false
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
## The flames have announced that they turn back.
var _has_warned_of_turn: bool = false
var _rock_time: float = 0.0
var _waves: Array[GolemWave] = []
var _rocks := GolemRocks.new()
var _openness: float = 0.0
## How far the magma has spread: 0 = none, 1 = up to magma_radius.
var _magma_spread: float = 0.0
var _magma_cooldown_left: float = 0.0
var _level: Level
var _arms: Array[GolemArm] = []
## Between each shoulder and elbow.
var _upper_arms: Array[GolemUpperArm] = []
var _rock_meshes: Array[MeshInstance3D] = []
var _jaw: Node3D
var _neck: Node3D
## It was just thrown clear.
var _is_ball_passing: bool = false
## Of its head, when it doesn't make room for its chin.
var _head_height: float = NECK_HEIGHT
## Its eyes are painted on it, see golem_face.gdshader.
var _skull: MeshInstance3D
## Left and right, and how they lie when it's calm.
var _brows: Array[Node3D] = []
var _brow_homes: Array[Transform3D] = []
## How far its brows and lids come down toward its nose; less than 0 = worried.
var _anger: float = 0.6
var _plates: Array[Node3D] = []
## The solid shapes of the head and the plates, and what each one moves with.
var _held_shapes: Dictionary[CollisionShape3D, Node3D] = {}

@onready var _torso: AnimatableBody3D = $Torso
@onready var _core: MeshInstance3D = $Torso/Core
@onready var _core_trigger: Area3D = $Torso/CoreTrigger
@onready var _head: Node3D = $Torso/Head
@onready var _wheel: Node3D = $Wheel
@onready var _wheel_flames: Array[FireJet] = [$Wheel/FlameA, $Wheel/FlameB]
@onready var _magma: MeshInstance3D = $Magma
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
	for _i in 2:
		var wave := GolemWave.new()
		add_child(wave)
		_waves.append(wave)
	add_child(_rocks)
	_rocks.crashed.connect(_on_rock_crashed)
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
	match get_attack():
		Attack.WHEEL:
			return Vector2(at.x, at.z - arena_distance).length() - BLOW_FIST_RADIUS
		Attack.RAGE:
			var fists: float = Vector2(absf(at.x) - RAGE_OFFSET, at.z - arena_distance).length() - RAGE_FIST_RADIUS
			var spot: Vector3 = arena.to_local(place)
			return minf(fists, arena.get_margin(spot, true)) if arena.is_on_piece(spot, false) else fists
		Attack.DOUBLE_SLAM:
			at.x = maxf(absf(at.x) - DOUBLE_OFFSET, 0.0)
	var fist: float = Vector2(at.x, at.z - _strike_reach).length() - BLOW_FIST_RADIUS
	return minf(fist, absf(at.x) - BLOW_HALF_WIDTH) if at.z < _strike_reach else fist


## The shockwaves that are still on their way.
func get_waves() -> Array[GolemWave]:
	return _waves.filter(func(wave: GolemWave) -> bool: return not wave.is_over)


## How far a place is from the closest spot where a rock is about to come down; less than 0 = in it.
func get_distance_to_rock(place: Vector3) -> float:
	return _rocks.get_distance(_rocks.to_local(place))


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
	_place_joints()
	_open_core(delta)
	_spread_magma(delta)
	_run_waves(delta)
	_rocks.advance(delta)
	if _is_ball_passing and (_time > PASSING_TIME or not state in [State.HURT, State.COLLAPSING]):
		_let_ball_pass(false)
	if _is_getting_solid and not _is_ball_in_arm():
		_is_getting_solid = false
		for side: int in _get_striking():
			_arms[side].set_solid(true)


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
			for side: int in _get_striking():
				_arms[side].set_heat(maxf(minf(share * 2.5, 1.0), _get_calm_heat()))
				_arms[side].set_tremble(0.12 * share)
			if get_attack() == Attack.RAGE:
				arena.set_crack(share)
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
					_go_on_to(_attack_index + 1)
				_enter(State.AIMING if _is_ball_ready() else State.WAITING)
		State.HURT:
			_set_heat(lerpf(1.0, _get_calm_heat(), share))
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
			return quick_aim_times[round_index] if get_attack() == Attack.SLAM else aim_time
		State.WARNING:
			match get_attack():
				Attack.SLAM:
					return quick_warning_times[round_index]
				Attack.DOUBLE_SLAM:
					return double_warning_time
				Attack.RAGE:
					return rage_warning_time
			return warning_times[round_index]
		State.SLAMMING:
			return 0.18
		State.PLANTED:
			match get_attack():
				Attack.WHEEL:
					return _wheel_flames[0].warning_time + wheel_turn / wheel_speed + TURNING_TIME * 0.5
				Attack.SLAM:
					return 0.5 if hits < 2 else 0.35
				Attack.DOUBLE_SLAM, Attack.RAGE:
					return 0.7
			return stuck_times[round_index]
		State.LIFTING:
			return quick_lift_times[round_index] if get_attack() == Attack.SLAM else lift_time
		State.HURT:
			return hurt_time
		State.COLLAPSING:
			return collapse_time
	return 1.0


func _enter(to: State) -> void:
	state = to
	_time = 0.0
	_has_turned = false
	match state:
		State.WAITING:
			for side in 2:
				_arms[side].move_to(_rest_pose(side), 0.8)
		State.AIMING:
			_has_ball_left = false
			_choose_arm()
			for side in 2:
				_arms[side].move_to(_raised_pose(side) if side in _get_striking() else _guard_pose(side), _get_duration() * 0.8)
		State.WARNING:
			_strike_yaw = 0.0 if _strikes_ahead() else _yaw  # from here on it's committed
			_strike_reach = FIST_AT
			if get_attack() in [Attack.SLAM, Attack.DOUBLE_SLAM]:
				_strike_reach = clampf(_seen_from_blow(ball.global_position).z, FIST_AT - REACH_LESS, FIST_AT + REACH_MORE)
			for side: int in _get_striking():
				_arms[side].move_to(_wound_pose(side), 0.35)
			_play(_voice, roar_sound, 0.95 if get_attack() == Attack.RAGE else 1.35)
		State.SLAMMING:
			for side: int in _get_striking():
				_arms[side].set_tremble(0.0)
				_arms[side].move_to(_planted_pose(side), _get_duration(), true, _get_swing_detour(side))
			_play(_voice, swing_sound, 0.7)
		State.PLANTED:
			_is_getting_solid = true
			if get_attack() == Attack.WHEEL:
				_start_wheel()
		State.LIFTING:
			_let_go_of_floor()
			for side: int in _get_striking():
				_arms[side].move_to(_rest_pose(side), _get_duration(), false, _get_swing_detour(side))
		State.HURT:
			_let_go_of_floor()
			_clear_floor()
			for side in 2:
				_arms[side].move_to(_flung_pose(side), hurt_time * REEL_SHARE * 0.5)
		State.COLLAPSING:
			_let_go_of_floor()
			_clear_floor()
			_play(_voice, roar_sound, 0.75)
			_splash.restart()
			for side in 2:
				_arms[side].move_to(_flung_pose(side), collapse_time * 0.2)


func _while_planted(share: float) -> void:
	match get_attack():
		Attack.WHEEL:
			_run_wheel()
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

## The one on the ball's side; quick slams take turns.
func _choose_arm() -> void:
	if _attack_index > 0 and get_attack() == Attack.SLAM and _rounds[mini(hits, 2)][_attack_index - 1] == Attack.SLAM:
		_striking = 1 - _striking
	else:
		_striking = 1 if to_local(ball.global_position).x >= 0.0 else 0


## The arms of this attack: 0 = left, 1 = right.
func _get_striking() -> Array[int]:
	return [0, 1] if get_attack() in [Attack.DOUBLE_SLAM, Attack.RAGE] else [_striking]


## Straight into the arena, wherever the ball is.
func _strikes_ahead() -> bool:
	return get_attack() in [Attack.WHEEL, Attack.RAGE]


## The edge can only be smashed off once.
func _go_on_to(index: int) -> void:
	_attack_index = index % _rounds[mini(hits, _rounds.size() - 1)].size()
	if get_attack() == Attack.RAGE and (arena == null or arena.is_broken):
		_attack_index += 1


## In its rage the cracks in it never cool down.
func _get_calm_heat() -> float:
	return 0.45 if hits == 2 and state != State.COLLAPSING else 0.0


func _turn(delta: float) -> void:
	if state in [State.WAITING, State.AIMING, State.LIFTING, State.HURT, State.COLLAPSING]:
		var target: float = 0.0
		var is_ahead: bool = state == State.AIMING and _strikes_ahead()
		if not is_ahead and state != State.COLLAPSING:
			var at: Vector3 = to_local(ball.global_position)
			target = clampf(atan2(at.x, maxf(at.z, 0.1)), -deg_to_rad(aim_limit), deg_to_rad(aim_limit))
		_yaw = move_toward(_yaw, target, deg_to_rad(75.0) * delta)
	elif state == State.WARNING and _strikes_ahead():
		_yaw = move_toward(_yaw, 0.0, deg_to_rad(75.0) * delta)


## It comes down here and now.
func _strike() -> void:
	_play(_impact, slam_sound, 0.8 if _get_striking().size() == 2 else 1.0)
	var at: Vector3 = Vector3(0.0, 0.2, arena_distance if _strikes_ahead() else _strike_reach)
	_dust.position = Basis(Vector3.UP, _strike_yaw) * at
	_dust.restart()
	_chips.position = _dust.position
	_chips.restart()
	_motion.lean.velocity += 130.0
	_motion.lift.velocity -= 6.0
	if _level != null and _level.camera_rig != null:
		_level.camera_rig.shake(0.22 if _get_striking().size() == 1 else 0.4, 0.45)
	if get_attack() == Attack.DOUBLE_SLAM or (get_attack() == Attack.SLAM and hits == 0):
		_send_wave(Vector3(_dust.position.x, 0.0, _dust.position.z))
	elif get_attack() == Attack.RAGE:
		arena.break_off()
		_play(_voice, rise_sound, 0.7)
	var height: float = to_local(ball.global_position).y
	if ball.freeze or not _is_player_in_control() or height > 3.0 or get_distance_to_blow(ball.global_position) >= 0.0:
		return
	var away: Vector3 = _get_way_out()
	var missing_speed: float = push_speed * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	ball.take_cut(ball.global_position - away * ball.ball_radius, away, push_speed)
	struck.emit(ball)


# ---- Shockwaves and rocks

## Its nearest gap is on the side of the ball where there is more room.
func _send_wave(from: Vector3) -> void:
	var wave: GolemWave = _waves[0] if _waves[0].is_over else _waves[1]
	wave.position = from
	# Between both arms and the broken edge there's little room, so the gap is closer and wider.
	var is_double: bool = get_attack() == Attack.DOUBLE_SLAM
	wave.gap_width = 4.6 if is_double else 3.6
	wave.demanded_speed = 0.8 if is_double else 2.6
	var target: Vector3 = wave.to_local(ball.global_position) * Vector3(1.0, 0.0, 1.0)
	var middle := Vector3(0.0, 0.0, arena_distance)
	var best_room: float = -INF
	var best_side: float = 1.0
	for side: float in [-1.0, 1.0]:
		var place: Vector3 = from + Basis(Vector3.UP, wave.get_gap(target, side)) * Vector3.BACK * target.length()
		var margin: float = arena.get_margin(place - middle) if arena != null else arena_radius - (place - middle).length()
		var room: float = minf(margin - 1.0, 1.5) + minf(get_distance_to_blow(to_global(place)), 1.5)
		if room > best_room:
			best_room = room
			best_side = side
	wave.start(target, best_side, middle - from, arena_radius, arena.broken_radius if arena != null and arena.is_broken else arena_radius)


## They hit a ball on the floor, each one once.
func _run_waves(delta: float) -> void:
	for wave: GolemWave in _waves:
		wave.advance(delta)
		var at: Vector3 = wave.to_local(ball.global_position)
		if wave.has_hit or ball.freeze or not _is_player_in_control() or at.y > ball.ball_radius + 0.7 or at.y < 0.0 \
				or not wave.is_over_place(at, ball.ball_radius * 0.5):
			continue
		wave.has_hit = true
		ball.apply_central_impulse(Vector3.UP * maxf(wave_hop - ball.linear_velocity.y, 0.0) * ball.mass)
		ball.take_hit()
		struck.emit(ball)


## Where the ball will be if it goes around with the flames as it does now.
func _drop_rock() -> void:
	var at: Vector3 = to_local(ball.global_position) - _wheel.position
	var ahead: float = _get_wheel_turn(_rocks.warning_time)
	var out: float = clampf(Vector2(at.x, at.z).length(), magma_radius + 1.0, arena_radius - 1.2)
	_rocks.drop(Vector3(0.0, 0.0, arena_distance) + Basis(Vector3.UP, atan2(at.x, at.z) + ahead) * Vector3.BACK * out)


## Along the edge, never over it.
func _on_rock_crashed(place: Vector3) -> void:
	if ball.freeze or not _is_player_in_control():
		return
	var at: Vector3 = _rocks.to_local(ball.global_position)
	var from_rock := Vector3(at.x - place.x, 0.0, at.z - place.z)
	if at.y > 2.5 or at.y < 0.0 or from_rock.length() > _rocks.radius + ball.ball_radius * 0.4:
		return
	var around: Vector3 = Vector3.UP.cross(Vector3(place.x, 0.0, place.z - arena_distance)).normalized()
	var away: Vector3 = global_basis * (around if from_rock.dot(around) >= 0.0 else -around)
	var missing_speed: float = rock_push * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	ball.take_cut(ball.global_position - away * ball.ball_radius, away, rock_push)
	struck.emit(ball)


func _clear_floor() -> void:
	for wave: GolemWave in _waves:
		wave.stop()
	_rocks.clear()


# ---- Magma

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
	if get_attack() == Attack.RAGE:
		return turned * Vector3(-at.x, 0.0, arena_distance - at.z).normalized()
	var side: float = signf(at.x) if absf(at.x) > 1.0 else -signf(_strike_yaw)
	return turned * Vector3(side if side != 0.0 else 1.0, 0.0, 0.0)


func _seen_from_blow(place: Vector3) -> Vector3:
	return Basis(Vector3.UP, -_strike_yaw) * to_local(place)


func _is_ball_in_arm() -> bool:
	for side: int in _get_striking():
		if _upper_arms[side].is_touching(ball.global_position, ball.ball_radius):
			return true
		var at: Vector3 = _arms[side].to_local(ball.global_position)
		if at.z > -1.0 and at.z < GolemArm.LENGTH + 0.8 and absf(at.x) < GolemArm.FIST_HALF_WIDTH + ball.ball_radius \
				and at.y < ball.ball_radius - 0.05 and at.y > -3.8:
			return true
	return false


func _let_go_of_floor() -> void:
	_is_getting_solid = false
	for arm: GolemArm in _arms:
		arm.set_solid(false)
		arm.set_heat(_get_calm_heat())
		arm.set_tremble(0.0)
	_stop_wheel()


# ---- Fire

## The flames start on both sides of the ball, as far from it as possible.
func _start_wheel() -> void:
	var at: Vector3 = to_local(ball.global_position) - _wheel.position
	_wheel.rotation.y = atan2(at.x, at.z)
	_wheel_direction = -_wheel_direction
	_has_warned_of_turn = false
	_rock_time = 0.0
	for flame: FireJet in _wheel_flames:
		flame.burn_time = wheel_turn / wheel_speed + TURNING_TIME + 1.0
		flame.set_running(true)
	_wheel.show()


func _stop_wheel() -> void:
	_wheel.hide()
	for flame: FireJet in _wheel_flames:
		flame.set_running(false)


## Around and, halfway, back again. Its fist flares up before that.
func _run_wheel() -> void:
	var burning: float = _time - _wheel_flames[0].warning_time
	if burning < 0.0:
		return
	var delta: float = get_physics_process_delta_time()
	_wheel.rotation.y += _get_wheel_speed(burning) * delta
	var to_turn: float = _get_wheel_half() - burning
	if to_turn < TURNING_TIME and not _has_warned_of_turn:
		_has_warned_of_turn = true
		_play(_voice, roar_sound, 1.6)
	var is_flaring: bool = absf(to_turn) < TURNING_TIME
	_arms[_striking].set_heat((0.65 + 0.35 * sin(_time * 26.0)) if is_flaring else 0.4)
	_arms[_striking].set_tremble(0.1 if is_flaring else 0.0)
	_rock_time += delta
	# None is on its way while the flames turn back: that is enough to watch.
	var is_turning_then: bool = to_turn > -TURNING_TIME and to_turn < _rocks.warning_time + TURNING_TIME
	if _rock_time >= rock_interval and get_time_left() > _rocks.warning_time and not is_turning_then:
		_rock_time = 0.0
		_drop_rock()


## Seconds from the first flames until they turn back.
func _get_wheel_half() -> float:
	return (wheel_turn / wheel_speed + TURNING_TIME * 0.5) * 0.5


## Radians per second, this long after the first flames. It slows down, then speeds up again.
func _get_wheel_speed(burning: float) -> float:
	var way: float = lerpf(1.0, -1.0, clampf((burning - _get_wheel_half()) / TURNING_TIME + 0.5, 0.0, 1.0))
	return _wheel_direction * deg_to_rad(wheel_speed) * way


## How far the flames will have gone this much later (radians).
func _get_wheel_turn(seconds: float) -> float:
	var turn: float = 0.0
	for step in 20:
		turn += _get_wheel_speed(_time - _wheel_flames[0].warning_time + seconds * (step + 0.5) / 20.0) * seconds / 20.0
	return turn


# ---- Getting hurt

func _take_hit() -> void:
	hits += 1
	_go_on_to(0)
	_pips.value = _rounds.size() - hits
	var out: Vector3 = global_basis * (Basis(Vector3.UP, _yaw) * Vector3.BACK)
	ball.linear_velocity = out * core_kick.x + Vector3.UP * core_kick.y
	# Or its chest and its doors, as it reels, could knock the ball off the arena.
	_let_ball_pass(true)
	ball.impacted.emit(ball.global_position - out * ball.ball_radius, out, 14.0)
	_play(_impact, hurt_sound)
	if _level != null and _level.camera_rig != null:
		_level.camera_rig.shake(0.3, 0.5)
	_motion.lean.velocity -= 220.0
	_motion.nod.velocity -= 300.0
	hurt.emit(hits)
	_enter(State.HURT if hits < _rounds.size() else State.COLLAPSING)


## Whether the ball goes past its body without touching it.
func _let_ball_pass(on: bool) -> void:
	_is_ball_passing = on
	if on:
		ball.add_collision_exception_with(_torso)
	else:
		ball.remove_collision_exception_with(_torso)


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
	_head_height = lerpf(NECK_HEIGHT, TORSO_TOP - 5.5, smoothstep(0.25, 0.7, share))
	if share >= 0.3 and not _has_turned:
		_has_turned = true
		_splash.restart()
		_play(_impact, rise_sound, 0.6)
		for side in 2:
			_arms[side].move_to(_pose(side, Vector3(5.4, -9.0, 0.5), -88.0, 0.0), collapse_time * 0.5)
	if share >= 1.0:
		for part: Node3D in _arms + _upper_arms + [_head, _neck]:
			part.visible = false
		for shape: CollisionShape3D in _held_shapes:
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
			_motion.strike_pose(-3.0 * share, side * 10.0 * share if _get_striking().size() == 1 else 0.0, 0.1, 0.8)
		State.WARNING:
			# Back, still, and just before the blow a bit further.
			var is_wheel: bool = get_attack() == Attack.WHEEL
			var is_both: bool = _get_striking().size() == 2
			var tense: float = smoothstep(0.75, 1.0, share)
			_motion.strike_pose(-4.0 if is_wheel else -8.0 - 5.0 * tense, 0.0 if is_wheel or is_both else side * (16.0 + 5.0 * tense),
				0.9 - 0.6 * smoothstep(0.35, 0.6, share), 1.6, 0.5 if is_wheel else (0.9 if is_both else 0.2))
			_tremble = 0.05 * share
		State.SLAMMING:
			# Not so far that a door of its furnace gets in the way of the ball.
			var is_core_ahead: bool = get_attack() == Attack.STUCK_SLAM
			_motion.strike_pose(20.0, 0.0 if is_core_ahead or _get_striking().size() == 2 else -side * 14.0, 1.0, 1.3, -0.3)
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
	# The shoulder of that arm goes along with it, unless the way to its core has to be clear.
	var twist: float = -8.0 * (_striking * 2.0 - 1.0)
	match get_attack():
		Attack.WHEEL:
			_motion.strike_pose(15.0, twist, 0.5, 1.2)
			_motion.sway.target = sin(_time * 3.0) * 5.0
			if absf(_get_wheel_half() - _time + _wheel_flames[0].warning_time) < TURNING_TIME:
				_motion.jaw.target = 1.0
		Attack.SLAM:
			_motion.strike_pose(12.0, twist, 0.3, 1.0)
		Attack.DOUBLE_SLAM, Attack.RAGE:
			_motion.strike_pose(14.0, 0.0, 1.0, 1.2)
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
	_motion.turned = rad_to_deg(_yaw)
	# Straight again by the time its back is a bridge.
	var share: float = 1.0
	if state == State.COLLAPSING:
		share = 1.0 - smoothstep(0.45, 0.85, _time / collapse_time)
	elif state == State.DEFEATED:
		share = 0.0
	var straight := Transform3D(Basis(Vector3.UP, _yaw), Vector3.UP * _height)
	var tremble := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * _tremble
	_torso.transform = Transform3D(straight.basis * _motion.get_body_basis(share), straight.origin + Vector3.UP * _motion.lift.value * share + straight.basis * Vector3.BACK * _motion.get_way_forward() * share + tremble)
	# Its head is too big to go into its chest as it is.
	var head_size: float = 1.0
	if state in [State.COLLAPSING, State.DEFEATED]:
		head_size = lerpf(1.0, 0.45, smoothstep(0.3, 0.7, _time / collapse_time)) if state == State.COLLAPSING else 0.45
	_place_head(head_size)
	_make_face(delta)
	var straightened: Transform3D = _torso.transform.affine_inverse() * straight
	for side in 2:
		var arm: GolemArm = _arms[side]
		var is_held: bool = side in _get_striking() and state in [State.SLAMMING, State.PLANTED]
		arm.hold = move_toward(arm.hold, 1.0 if is_held else 0.0, delta / (0.15 if is_held else 0.4))
		var wobble := Vector3(0.0, sin(Time.get_ticks_msec() * 0.0021 + side * 1.3), 0.0) * 0.3
		arm.advance(delta, straightened, wobble)
		if arm.hold < 1.0:
			arm.transform = _torso.transform.affine_inverse() * _keep_off_walls(_torso.transform * arm.transform)


## Its chin needs room above its chest: its head goes up for it, and only then looks
## down less.
func _place_head(size: float) -> void:
	var opened: float = clampf(_motion.jaw.value, 0.0, 1.2)
	_jaw.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(JAW_ANGLE) * opened), Vector3.DOWN * JAW_DROP * opened)
	var nod: float = _motion.nod.value - JAW_ANGLE * opened
	var stretch: float = _get_room_for_chin(nod)
	if stretch > MOST_STRETCH:
		var least: float = nod - 40.0
		for step in 8:
			var middle: float = (least + nod) * 0.5
			if _get_room_for_chin(middle) > MOST_STRETCH:
				nod = middle
			else:
				least = middle
		nod = least
		stretch = MOST_STRETCH
	# As it gives in, its head goes into its body.
	stretch *= 1.0 - smoothstep(0.0, 1.0, (NECK_HEIGHT - _head_height) * 0.5)
	_head.basis = _motion.get_head_basis(nod).scaled(Vector3.ONE * size)
	# Forward too, away from the wall.
	_head.position = Vector3(0.0, _head_height + stretch, stretch * 0.6)
	_neck.position.y = _head_height
	_neck.scale = Vector3.ONE * size


## How far its head has to go up when it looks down this far (degrees).
func _get_room_for_chin(nod: float) -> float:
	var turn: Basis = _motion.get_head_basis(nod)
	var room: float = 0.0
	for corner: Vector3 in CHIN:
		for side: float in [-1.0, 1.0]:
			var at: Vector3 = turn * (_jaw.transform * (corner * Vector3(side, 1.0, 1.0)))
			# The furnace in its chest is a bit lower, and sticks out.
			var chest: float = lerpf(TORSO_TOP, CORE_CENTRE.y + 2.0, smoothstep(3.3, 3.9, at.z))
			room = maxf(room, chest - NECK_HEIGHT - at.y)
	return room


## It has little room: behind it is its throne, and there are columns on both sides.
## Turns and moves an arm (as seen from the golem) just as far as it takes.
func _keep_off_walls(arm: Transform3D) -> Transform3D:
	var tip: Vector3 = arm * (Vector3.BACK * (GolemArm.LENGTH - 1.8))
	var elbow: Vector3 = arm.origin
	elbow.z = maxf(elbow.z, ELBOW_LEAST_Z)
	var kept: Vector3 = tip
	kept.z = maxf(kept.z, FIST_LEAST_Z)
	# Closer still as it goes down, past the fires beside its throne.
	var most_x: float = FIST_MOST_X - (4.2 * smoothstep(0.0, 0.25, _time / collapse_time) if state == State.COLLAPSING else 0.0)
	kept.x = clampf(kept.x, -most_x, most_x)
	if elbow == arm.origin and kept == tip:
		return arm
	var turn := Quaternion(arm.basis.z.normalized(), (kept - elbow).normalized())
	return Transform3D(Basis(turn) * arm.basis, elbow)


## Its eyes and brows.
func _make_face(delta: float) -> void:
	var share: float = clampf(_time / _get_duration(), 0.0, 1.0)
	var shape: int = 0
	var anger: float = 0.55
	var pupil: float = 1.0
	var fire: float = 1.0
	match state:
		State.RISING:
			# They light up as it comes out of the lava.
			fire = smoothstep(0.25, 0.5, share)
			anger = 0.8
		State.AIMING:
			anger = 0.75
		State.WARNING, State.SLAMMING:
			anger = 0.95
			pupil = 0.6
		State.PLANTED:
			if get_attack() == Attack.STUCK_SLAM:
				# It's stuck, and its core is open: now it's worried.
				anger = -0.6
				pupil = 0.65
		State.HURT:
			shape = 1 if share < REEL_SHARE else 0
			anger = 0.9
		State.COLLAPSING, State.DEFEATED:
			shape = 2
			anger = -0.5
			fire = 1.0 - smoothstep(0.35, 0.65, share)
	_anger = move_toward(_anger, anger, delta * 6.0)
	_skull.set_instance_shader_parameter(&"shape", shape)
	_skull.set_instance_shader_parameter(&"openness", clampf(0.35 + 0.5 * _motion.eyes.value, 0.1, 1.2))
	_skull.set_instance_shader_parameter(&"anger", _anger)
	_skull.set_instance_shader_parameter(&"pupil", pupil)
	_skull.set_instance_shader_parameter(&"fire", fire)
	for side in 2:
		var turn: float = (_anger - 0.35) * 0.42 * (side * 2 - 1)
		_brows[side].transform = _brow_homes[side] * Transform3D(Basis(Vector3.BACK, turn), Vector3.DOWN * (0.15 if _anger > 0.0 else 0.6) * _anger)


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
	_head_height = NECK_HEIGHT
	_head.scale = Vector3.ONE
	for part: Node3D in _arms + _upper_arms + [_head, _neck]:
		part.visible = true
	for shape: CollisionShape3D in _held_shapes:
		shape.disabled = false
	for side in 2:
		_arms[side].move_to(_folded_pose(side), 0.0)
	_yaw = 0.0
	_height = -BURIED_DEPTH
	_motion.rest()
	_enter(State.DORMANT)
	went_dormant.emit()


func _calm_down() -> void:
	for arm: GolemArm in _arms:
		arm.set_solid(false)
		arm.set_heat(0.0)
		arm.set_tremble(0.0)
	_is_getting_solid = false
	_magma_spread = 0.0
	_stop_wheel()
	_clear_floor()
	if arena != null:
		arena.restore()
	_go_on_to(0)
	_set_heat(_get_calm_heat())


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


## On the golem, also while it falls. During the fire wheel from high above, as the ball
## goes all the way around its fist then, and there are marks on the floor to see.
func _focus_camera() -> void:
	if _level == null or _level.camera_rig == null:
		return
	var focus: Node3D = self if _is_ball_shut_in or state == State.COLLAPSING else null
	var is_high: bool = focus != null and get_attack() == Attack.WHEEL and state in [State.WARNING, State.SLAMMING, State.PLANTED]
	if focus != _camera_focus or is_high != _is_camera_high:
		_camera_focus = focus
		_is_camera_high = is_high
		_level.camera_rig.focus_on(focus, is_high)
	# Its arm is above the ball at times: there is a hole in it then, to see the ball through.
	for arm: GolemArm in _arms:
		arm.set_window(ball.global_position, 1.5 if is_high else 0.0)


func _is_player_in_control() -> bool:
	return _level == null or _level.state == Level.State.PLAYING


# ---- Poses

func _pose(side: int, elbow: Vector3, degrees_down: float, degrees_out: float) -> Transform3D:
	var side_sign: float = side * 2.0 - 1.0
	return Transform3D(Basis(Vector3.UP, deg_to_rad(degrees_out) * side_sign) * Basis(Vector3.RIGHT, deg_to_rad(degrees_down)),
		Vector3(elbow.x * side_sign, elbow.y, elbow.z))


func _folded_pose(side: int) -> Transform3D:
	return _pose(side, Vector3(5.4, 4.6, 0.5), -88.0, 0.0)


## Its fists up in front of its shoulders, like a boxer.
func _rest_pose(side: int) -> Transform3D:
	return _pose(side, Vector3(6.3, 3.6, -1.2), -42.0, 10.0)


## The arm that doesn't strike makes room.
func _guard_pose(side: int) -> Transform3D:
	if get_attack() == Attack.WHEEL:
		return _pose(side, Vector3(6.6, 3.6, -0.4), 62.0, 40.0)  # leaning on it, out of the view from above
	return _pose(side, Vector3(6.4, 4.0, -0.9), -50.0, 14.0)


func _roar_pose(side: int) -> Transform3D:
	return _pose(side, Vector3(6.6, 5.0, -0.8), -50.0, 42.0)


func _flung_pose(side: int) -> Transform3D:
	return _pose(side, Vector3(6.4, 6.0, -0.6), -62.0, 46.0)


func _raised_pose(side: int) -> Transform3D:
	match get_attack():
		Attack.WHEEL:
			return _pose(side, Vector3(5.6, 7.0, 0.6), 10.0, -25.0)  # its fist over the middle
		Attack.DOUBLE_SLAM:
			return _pose(side, Vector3(5.2, 5.0, -0.4), -52.0, -12.0)
		Attack.RAGE:
			return _pose(side, Vector3(6.2, 6.0, -0.2), -48.0, 22.0)
	return _pose(side, Vector3(5.6, 3.8, -1.0), -56.0, 0.0)


## As far back as it gets, right before the blow.
func _wound_pose(side: int) -> Transform3D:
	match get_attack():
		Attack.WHEEL:
			return _pose(side, Vector3(5.6, 8.6, 0.6), 4.0, -25.0)
		Attack.DOUBLE_SLAM:
			return _pose(side, Vector3(4.9, 5.4, -0.2), -74.0, -14.0)
		Attack.RAGE:
			return _pose(side, Vector3(6.2, 7.0, 0.0), -68.0, 26.0)
	return _pose(side, Vector3(5.4, 3.8, -0.8), -80.0, 0.0)


## The end of the top is level with the floor, and the fist is in it.
func _planted_pose(side: int) -> Transform3D:
	var flat: float = rad_to_deg(asin(3.2 / GolemArm.LENGTH))
	var elbow := Vector3(0.0, 3.2, 3.6 + _strike_reach - FIST_AT)
	match get_attack():
		Attack.WHEEL:
			return _get_hub_pose(side)
		Attack.DOUBLE_SLAM:
			return _pose(side, elbow + Vector3.RIGHT * DOUBLE_OFFSET, flat, 0.0)
		Attack.RAGE:
			return _overhead_pose(side, 5.6, RAGE_OFFSET)
	return _pose(side, elbow, flat, 0.0)


## Its wrist stands right in the middle of the fire wheel, so the flames go around it.
func _get_hub_pose(side: int) -> Transform3D:
	var flat: float = HUB_WRIST_AT * cos(deg_to_rad(HUB_ARM_ANGLE))
	var hub := Vector3(0.0, _wheel.position.y, arena_distance)
	var pose: Transform3D = _pose(side, Vector3.ZERO, HUB_ARM_ANGLE, -rad_to_deg(asin(HUB_ELBOW_X / flat)))
	pose.origin = hub - pose.basis * Vector3(0.0, -HUB_WRIST_DEPTH, HUB_WRIST_AT)
	return pose


## From above its shoulder, at a slant, down next to the arena's middle: from this far
## to the side to that far.
func _overhead_pose(side: int, from: float, to: float) -> Transform3D:
	var down: float = deg_to_rad(WHEEL_ARM_ANGLE)
	var reach: float = GolemArm.LENGTH * cos(down)
	var out: float = asin((to - from) / reach)
	return _pose(side, Vector3(from, GolemArm.LENGTH * sin(down), arena_distance - reach * cos(out)), WHEEL_ARM_ANGLE, rad_to_deg(out))


## The elbow goes around its chest, not through it.
func _get_swing_detour(side: int) -> Vector3:
	return Vector3((side * 2.0 - 1.0) * 2.2, 1.6, 2.2)


# ---- Body

func _build() -> void:
	var upright := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	var looks: Node = BODY.instantiate()
	_add_shape([Vector4(3.0, 2.2, 0.0, -5.0), Vector4(3.4, 2.7, 0.0, 0.0), Vector4(4.3, 3.1, 0.0, 4.2), Vector4(3.9, 3.0, 0.0, TORSO_TOP)], upright)
	_add_look(looks.get_node("Torso"), _torso)
	for side in 2:
		var at := Vector3(SHOULDER.x * (side * 2 - 1), SHOULDER.y, SHOULDER.z)
		_add_shape([Vector4(1.1, 1.1, 0.0, -1.9), Vector4(2.0, 1.9, 0.0, -0.6), Vector4(2.0, 1.9, 0.0, 0.7), Vector4(1.1, 1.1, 0.0, 1.8)], upright, at)
		var shoulder: Node3D = looks.get_node("Shoulder").duplicate()
		_add_look(shoulder, _torso)
		# Modelled for the one at +X.
		shoulder.transform = Transform3D(Basis(Vector3.UP, PI * (1 - side)), at)
	_add_shape([Vector4(1.7, 1.4, 0.0, -0.3), Vector4(2.9, 2.6, 0.0, 2.0), Vector4(3.1, 2.7, 0.0, 3.4), Vector4(2.0, 1.8, 0.0, 5.3)], upright, Vector3(0.0, 0.0, 0.9), _head)
	var head: Node = looks.get_node("Head")
	_add_look(head, _head)
	_skull = head.get_node("Skull")
	_jaw = head.get_node("Jaw")
	_neck = looks.get_node("Neck")
	_add_look(_neck, _torso)
	_brows = [head.get_node("BrowLeft"), head.get_node("BrowRight")]
	_brow_homes = [_brows[0].transform, _brows[1].transform]
	_add_shape([Vector4(2.0, 0.6, 0.0, 0.0), Vector4(2.4, 0.75, 0.0, 2.2), Vector4(1.6, 0.6, 0.0, 3.5)], Basis.IDENTITY, Vector3(0.0, 0.5, 0.0), _jaw)
	for side in 2:
		var plate := Node3D.new()
		_torso.add_child(plate)
		plate.position = Vector3(0.0, CORE_CENTRE.y, 4.0)
		_plates.append(plate)
		_add_shape([Vector4(0.86, 1.7, 0.0, -0.3), Vector4(0.7, 1.4, 0.0, 0.4)], Basis.IDENTITY, Vector3.ZERO, plate)
		_add_look(looks.get_node(["DoorLeft", "DoorRight"][side]), plate)
	looks.free()
	for side in 2:
		var arm := GolemArm.new()
		arm.name = ["ArmLeft", "ArmRight"][side]
		_torso.add_child(arm)
		_arms.append(arm)
		var upper_arm := GolemUpperArm.new()
		upper_arm.name = ["UpperArmLeft", "UpperArmRight"][side]
		_torso.add_child(upper_arm)
		_upper_arms.append(upper_arm)
		arm.upper_arm = upper_arm


## A solid rock on the torso. With a holder it moves along with that.
func _add_shape(outlines: Array[Vector4], axis: Basis, at := Vector3.ZERO, holder: Node3D = null) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = RockHull.create_shape(RockHull.outline_corners(outlines, axis, 0.0, 0))
	shape.position = at
	_torso.add_child(shape)
	if holder != null:
		_held_shapes[shape] = holder
		shape.set_meta(&"offset", at)


## Takes a part of the model, with all that hangs on it.
func _add_look(part: Node, holder: Node3D) -> void:
	part.owner = null
	for child: Node in part.find_children("*", "", true, false):
		child.owner = null
	if part.get_parent() != null:
		part.get_parent().remove_child(part)
	holder.add_child(part)
	for mesh: Node in [part] + part.find_children("*", "MeshInstance3D", true, false):
		_rock_meshes.append(mesh as MeshInstance3D)


## Its upper arms reach for the elbows, and the solid shapes follow the head and the plates.
func _place_joints() -> void:
	var into_torso: Transform3D = _torso.global_transform.affine_inverse()
	for shape: CollisionShape3D in _held_shapes:
		shape.transform = into_torso * _held_shapes[shape].global_transform * Transform3D(Basis.IDENTITY, shape.get_meta(&"offset") as Vector3)
	for side in 2:
		var out: float = side * 2.0 - 1.0
		_upper_arms[side].reach(Vector3(SHOULDER.x * out, SHOULDER.y, SHOULDER.z), _arms[side].transform * Vector3(0.5 * out, -1.5, 0.7))


func _play(player: AudioStreamPlayer3D, sound: AudioStream, pitch: float = 1.0) -> void:
	if sound == null:
		return
	player.stream = sound
	player.pitch_scale = pitch
	player.play()
