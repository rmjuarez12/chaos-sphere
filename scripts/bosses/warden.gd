class_name Warden
extends Node3D
## Final boss: the giant suit of armor that built the Chaos Sphere. It gets up from its
## throne, leaps into its hall and walks after the ball with a huge sword.
## In its first phase the ball knocks the armor off its legs. Each round ends with a
## blow that leaves the sword stuck in the floor: ram a shin that shines then.
##   Round 1: the blow that gets stuck. Either leg will do, and loses its greave.
##   Round 2: first the sword goes once all the way around, low over the floor. Close to
##     the Warden it passes overhead. Only the other leg, with its greave, shines now.
##   Round 3: first a quick blow, then around. Without greaves both legs shine.
## Then it sinks to its knee, its breastplate bursts, and there's light inside.
## In its second phase it stands in the middle of the hall and calls the worlds it has made
## (see WardenWorlds): ice, then fire, then cogwheels and ice. Each time that leaves it
## worn out on its knee, and a piece of its armor falls off: bounce on it, into the light.
## In its third phase it has shattered its sword and the railing, and the curse of the Chaos
## Ball has locked it up in a Sphere (see WardenSphere): ram it off the edge as it wobbles there.
## Nothing shows on the floor where it will strike. Its body tells: it winds up in one
## movement, turning with the ball less and less. Halfway through, the edge glows red:
## from then on it's committed, and the ball has to get out of the way. Falling out of its
## hall costs all HP, and once those are lost the whole stage starts over. When only the time
## has run out it keeps its hits, and starts its round over.
## Its curse disables the character's power for as long as the ball is shut in with it, up to
## its third phase: then it's broken.
## Origin: the middle of the hall, on its floor. The entrance is toward local +Z, the
## throne toward -Z.

## It hits the ball (hook for damage).
signal struck(ball: Ball)
## Something small it tossed hits the ball (hook for damage).
signal grazed(ball: Ball)
signal woke
## The ball is back in the hall after a fall, and it goes on.
signal resumed
## It has landed in the hall.
signal has_entered
## A leg was rammed; `hits` so far.
signal hurt(hits: int)
## The ball touched a leg that shines, but too gently, or one that doesn't.
signal tickled
signal defeated
## It has lost its first phase. Whoever wants to show how it takes on its second form calls
## begin_whole_rebirth() right away; or else it's over in a moment.
signal rebirth_began
## The stage starts over: it's back on its throne.
signal went_dormant
## The ball has come into the hall: there's no way back until it falls or wins.
signal ball_shut_in
signal ball_let_out
## The railing breaks away, or is back.
signal hall_opened(is_open: bool)

enum State { DORMANT, RISING, LEAPING, LANDED, WAITING, STALKING, AIMING, WARNING, STRIKING, STUCK, RECOVERING, HURT, FALLING, DEFEATED, REBORN, CASTING, SPENT, DUEL }
enum Attack { CHOP, SWEEP, STUCK_CHOP }
## How it gets from pose to pose: SWING comes down harder and harder, WINDUP never
## comes to rest: it goes straight over into the blow.
enum Ease { SMOOTH, SWING, WINDUP }

const PHASES: int = 3
## Hits it takes in each of them.
const ROUNDS: int = 3
## Its light, seen from its torso, and how close the ball has to come to it.
const HEART := Vector3(0.0, 2.0, 0.0)
const HEART_REACH: float = 1.9
const PIP_COLORS: Array[Color] = [Color(0.72, 0.4, 1.0), Color(1.0, 0.45, 0.62), Color(1.0, 0.36, 0.22)]
## Where it lands, so that the ball at the entrance has time to look at it.
const LANDING := Vector3(0.0, 0.0, -4.0)
## Of a leg, for the ball.
const LEG_RADIUS: float = 0.95
const BLADE_HALF_WIDTH: float = 0.3
## Where the blade is around it as it aims a sweep, in degrees, and how far it goes.
const SWEEP_FROM: float = 110.0
const SWEEP_TURN: float = 470.0
## The ball has to be this far inside before the way back closes behind it.
const ENTRANCE_DEPTH: float = 2.4
## A foot that is this far from where it should be takes a step: walking, standing.
const STEP_AT := Vector2(1.7, 0.35)
## How long that takes: walking, on the spot, in the middle of a blow.
const STEP_TIMES := Vector3(0.5, 0.3, 0.18)
const STEP_HEIGHTS := Vector2(0.95, 0.5)
## A ball this far below the floor of its hall has fallen out.
const LOST_HEIGHT: float = -1.5
## Its feet leave the floor in these, or don't bear its weight.
const LOOSE_FEET: Array[State] = [State.DORMANT, State.LEAPING, State.HURT, State.FALLING, State.DEFEATED, State.REBORN, State.DUEL]
## The moments of its whole rebirth: its eyes light up again, power streams in, it rises,
## its armor bursts, it comes down, is down, and roars.
const REBIRTH_EYES: float = 1.0
const REBIRTH_DRAW: float = 1.5
const REBIRTH_RISE: float = 2.3
const REBIRTH_BURST: float = 4.1
const REBIRTH_DROP: float = 5.3
const REBIRTH_LAND: float = 5.6
const REBIRTH_ROAR: float = 6.1
const REBIRTH_TIME: float = 7.7
const STREAM_COLORS: Array[Color] = [Color(0.4, 0.8, 1.0), Color(1.0, 0.4, 0.1), Color(1.0, 0.75, 0.2)]
const REBIRTH_HEIGHT: float = 3.8
## And those of its last form: it lifts its sword, smashes it, reaches for the power of the
## Chaos Ball, is cursed by it, its Sphere closes around it, comes down, is down, and spins.
const SEAL_EYES: float = 0.7
const SEAL_RAISE: float = 1.5
const SEAL_SMASH: float = 2.15
const SEAL_REACH: float = 3.2
const SEAL_CURSE: float = 4.7
const SEAL_CLOSE: float = 6.9
const SEAL_DROP: float = 8.6
const SEAL_LAND: float = 8.95
const SEAL_ROAR: float = 9.5
const SEAL_TIME: float = 10.9
const SEAL_HEIGHT: float = 4.6
## How big it still is in there.
const SPHERE_SIZE: float = 0.315
const NAMES: Array[String] = ["THE WARDEN", "THE WARDEN OF WORLDS", "THE CHAOS WARDEN"]
## Where it stands in front of its throne, seen from there.
const OFF_THRONE := Vector3(0.0, 0.0, 1.5)

@export var ball: Ball

@export_group("Hall")
@export_range(5.0, 50.0, 0.1, "suffix:m") var arena_radius: float = 15.0
## It stays this close to the middle, so there's always a way around it.
@export_range(0.0, 50.0, 0.1, "suffix:m") var roam_radius: float = 5.0
## Where it sits.
@export var throne := Vector3(0.0, 0.0, -25.6)

@export_group("Rhythm")
@export_range(0.1, 10.0, 0.1, "suffix:s") var rise_time: float = 3.0
@export_range(0.1, 10.0, 0.1, "suffix:s") var leap_time: float = 1.3
@export_range(0.1, 10.0, 0.1, "suffix:s") var land_time: float = 1.7
@export_range(0.1, 20.0, 0.1, "suffix:m/s") var walk_speed: float = 4.2
@export_range(10.0, 720.0, 5.0, "suffix:°/s") var turn_speed: float = 130.0
## At least this long between two attacks, in each round.
@export var stalk_times: Array[float] = [1.3, 1.1, 0.7]
## The first part of the wind-up, in which it still turns with the ball.
@export_range(0.1, 5.0, 0.05, "suffix:s") var aim_time: float = 0.5
## The rest of it, in each round: the time to get out of the way.
@export var chop_commit_times: Array[float] = [0.6, 0.58, 0.55]
@export_range(0.1, 5.0, 0.05, "suffix:s") var sweep_commit_time: float = 0.65
@export_range(0.05, 2.0, 0.01, "suffix:s") var chop_time: float = 0.2
@export_range(0.05, 5.0, 0.05, "suffix:s") var sweep_time: float = 0.95
## How long the sword stays stuck, in each round.
@export var stuck_times: Array[float] = [7.0, 7.5, 6.0]
@export_range(0.1, 10.0, 0.1, "suffix:s") var hurt_time: float = 2.2
@export_range(0.1, 10.0, 0.1, "suffix:s") var fall_time: float = 3.2

@export_group("Blows")
## The ball's middle this close to the middle of the blade is a hit.
@export_range(0.5, 5.0, 0.05, "suffix:m") var chop_half_width: float = 1.45
## Closer to it than this, the sweep passes above the ball.
@export_range(0.0, 20.0, 0.1, "suffix:m") var sweep_inner: float = 5.0
## Away from the blade (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 7.5

@export_group("Ram")
## The ball has to be at least this fast.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var ram_speed: float = 4.0
## The ball bounces off: back and up.
@export var ram_kick := Vector2(7.0, 5.5)

@export_group("Second Phase")
## Of the frozen world, the volcano and the clockwork world: rays go there.
@export var trophies: Array[Node3D] = []
## Until it's back on its feet after its breastplate has burst, and its roar.
@export_range(0.1, 10.0, 0.1, "suffix:s") var burst_time: float = 1.4
@export_range(0.1, 10.0, 0.1, "suffix:s") var reborn_time: float = 1.5
## How long it stays on its knee, in each round.
@export var spent_times: Array[float] = [7.0, 6.5, 6.0]
## How far in front of it the piece of its armor comes down, and how far to the side.
@export_range(3.0, 20.0, 0.1, "suffix:m") var piece_distance: float = 7.0
@export_range(0.0, 90.0, 1.0, "suffix:°") var piece_angle: float = 40.0
## The ball bounces off its light: back and up.
@export var heart_kick := Vector2(6.5, 6.0)

@export_group("Sound")
## Plays during the fight. Empty = the music of every other boss fight.
@export var music: AudioStream
## Louder or quieter than that, to even out how loud it was recorded.
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var music_gain_db: float = 0.0
## Swap for any AudioStream, or clear it for none.
## The full roar is only for the start of a phase and for its end, or it gets old fast.
@export var roar_sound: AudioStream = preload("res://assets/audio/warden_roar.wav")
## Under his breath: when he wakes up, gets angry or pulls at something. They take turns.
@export var growl_sounds: Array[AudioStream] = [
	preload("res://assets/audio/warden_growl_1.wav"),
	preload("res://assets/audio/warden_growl_2.wav"),
]
## When something hits him. They take turns.
@export var grunt_sounds: Array[AudioStream] = [
	preload("res://assets/audio/warden_grunt_1.wav"),
	preload("res://assets/audio/warden_grunt_2.wav"),
	preload("res://assets/audio/warden_grunt_3.wav"),
]
@export var warn_sound: AudioStream = preload("res://assets/audio/impact_clank.wav")
@export var swing_sound: AudioStream = preload("res://assets/audio/scythe_cut.wav")
@export var charge_sound: AudioStream = preload("res://assets/audio/power_charge.wav")
@export var chop_sound: AudioStream = preload("res://assets/audio/golem_slam.wav")
@export var step_sound: AudioStream = preload("res://assets/audio/chess_slam.wav")
@export var hurt_sound: AudioStream = preload("res://assets/audio/golem_hurt.wav")
@export var clank_sound: AudioStream = preload("res://assets/audio/impact_clank.wav")

var state: State = State.DORMANT
var phase: int = 1
## In this phase.
var hits: int = 0

## Each round's attacks. If its leg isn't rammed, they start over.
var _rounds: Array[Array] = [
	[Attack.STUCK_CHOP],
	[Attack.SWEEP, Attack.STUCK_CHOP],
	[Attack.CHOP, Attack.SWEEP, Attack.STUCK_CHOP],
]
var _attack_index: int = 0
var _is_tossing: bool = false
var _calls: Array[WardenWorlds.Attack] = [WardenWorlds.Attack.ICE_AND_GEARS, WardenWorlds.Attack.FIRE_AND_ICE, WardenWorlds.Attack.EVERYTHING]
## Its rebirth as a scene, and how many of its moments have been.
var _is_whole_rebirth: bool = false
var _rebirth_step: int = 0
var _yaw_before: float = 0.0
var _yaw_after: float = 0.0
var _fx := WardenRebirthFx.new()
var _time: float = 0.0
## Something that happens once in the middle of a state has happened.
var _has_turned: bool = false
var _has_struck: bool = false
## The leg the ball has touched without hurting it, until it lets go. -1 = none.
var _tickled_leg: int = -1
## Which way it looks. Its place is that of its body.
var _yaw: float = 0.0
var _greaves: Array[bool] = [true, true]
var _from_pose := WardenPose.seated()
var _to_pose := WardenPose.seated()
var _pose_time: float = 0.0
var _pose_duration: float = 0.0
var _pose_ease: Ease = Ease.SMOOTH
## The pose it bends toward on the way, and how fast it was moving before. Optional.
var _via_pose: WardenPose
var _drift_from: WardenPose
var _drift_to: WardenPose
var _drift_scale: float = 0.0
var _tremble: float = 0.0
## It thrusts its sword up as it calls something: 1 = all the way.
var _thrust: float = 0.0
## 1 = the sweep goes one way around, -1 = the other.
var _sweep_way: float = 1.0
var _last_twist: float = 0.0
var _has_crouched: bool = false
var _walk_velocity := Vector3.ZERO
## In radians per second.
var _turn_velocity: float = 0.0
## 0 = stands, 1 = walks.
var _gait: float = 0.0
## Seen from the hall. Each foot stays where it is until it takes a step.
var _feet: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
## The same, seen from its body.
var _soles: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _step_from: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
## 0 to 1 while a foot is in the air, -1 = it's down.
var _step_shares: Array[float] = [-1.0, -1.0]
## 1 = its weight is on its right foot, -1 = on its left.
var _weight: float = 0.0
## Its knees give way when something heavy comes down: how far, and how fast.
var _dip: float = 0.0
var _growls: int = 0
var _grunts: int = 0
var _dip_velocity: float = 0.0
var _life: float = 0.0
var _gaze := Vector2.ZERO
## It's in its Sphere, and how it holds itself there.
var _is_in_sphere: bool = false
var _sphere_pose := WardenPose.running(0.0, 0.0)
var _run_angle: float = 0.0
var _seal_place := Vector3.ZERO
var _curse_fx := WardenCurseFx.new()
var _is_ball_shut_in: bool = false
## The ball has been shut in with it since it was last put somewhere.
var _is_fight_on: bool = false
var _is_focused: bool = false
var _ball_velocity := Vector3.ZERO
var _level: Level
var _legs: Array[CollisionShape3D] = []
var _gap: CollisionShape3D
var _blade: CollisionShape3D
## Armor that flies off: each with its speed, spin, and seconds left.
var _scraps: Array[Dictionary] = []

@onready var _body: WardenBody = $Body
@onready var _worlds: WardenWorlds = $Worlds
@onready var _sphere: WardenSphere = $Sphere
@onready var _solid: AnimatableBody3D = $Solid
@onready var _dust: GPUParticles3D = $Dust
@onready var _chips: GPUParticles3D = $Chips
@onready var _voice: AudioStreamPlayer3D = $Body/Voice
@onready var _impact: AudioStreamPlayer3D = $Dust/Impact
@onready var _steps: AudioStreamPlayer3D = $Body/Steps
@onready var _bar: CanvasLayer = $BossBar
@onready var _pips: StatPips = $BossBar/Pips
@onready var _name: Label = $BossBar/Name


func _ready() -> void:
	assert(ball != null, "Warden: 'ball' is not assigned.")
	_level = Level.find_around(self)
	add_child(_fx)
	add_child(_curse_fx)
	_build_solid()
	_worlds.trophies = trophies
	_worlds.hall_radius = arena_radius
	_worlds.struck.connect(struck.emit)
	_worlds.grazed.connect(grazed.emit)
	_worlds.tossed.connect(_toss)
	_worlds.get_piece().landed.connect(func() -> void: _strike_floor(_worlds.get_piece().position * Vector3(1.0, 0.0, 1.0), 0.3))
	_worlds.sent.connect(func() -> void:
		_thrust = 1.0
		_dip_velocity -= 1.5)
	_sphere.hit.connect(_hit_ball)
	_sphere.storm.grazed.connect(grazed.emit)
	_sphere.tipped.connect(_on_sphere_tipped)
	_sphere.fell.connect(_on_sphere_fell)
	_sphere.thudded.connect(_strike_floor)
	_sphere.made_sound.connect(func(sound: AudioStream, pitch: float) -> void: _play(_impact, sound, pitch))
	_sphere.tickled.connect(func() -> void:
		_play(_impact, clank_sound)
		tickled.emit())
	ball.teleported.connect(_on_ball_teleported)
	_go_dormant()


## What it's going to do, or doing, in this part of the round. In its first phase.
func get_attack() -> Attack:
	return _rounds[mini(hits, ROUNDS - 1)][_attack_index] as Attack


## The last hit of its last phase has landed.
func is_beaten() -> bool:
	return state == State.DEFEATED or (state == State.FALLING and phase == PHASES)


## It's worn out: the light in its chest can be hit.
func is_heart_open() -> bool:
	return state == State.SPENT


func get_worlds() -> WardenWorlds:
	return _worlds


func get_sphere() -> WardenSphere:
	return _sphere


## On the floor below it.
func get_sphere_place() -> Vector3:
	return _sphere.place * Vector3(1.0, 0.0, 1.0)


## Of its whole body, or of its Sphere.
func get_middle_position() -> Vector3:
	return to_global(_sphere.place) if _is_in_sphere else _body.global_transform * (Vector3.UP * 5.0)


func is_ball_shut_in() -> bool:
	return _is_ball_shut_in


## Its sword is stuck: now is the time.
func is_open_to_attack() -> bool:
	return state == State.STUCK and get_attack() == Attack.STUCK_CHOP


## 0 = left, 1 = right. Only a leg with its greave, as long as there's one.
func is_leg_weak(leg: int) -> bool:
	return is_open_to_attack() and (_greaves[leg] or not _greaves.has(true))


## On the floor.
func get_leg_position(leg: int) -> Vector3:
	return to_global(_body.get_foot(leg))


func get_body_position() -> Vector3:
	return _body.global_position


## Along the floor, where the blade comes down.
func get_strike_line() -> PackedVector3Array:
	return [to_global(_body.position + _get_front() * 1.5), to_global(_body.position + _get_front() * WardenBody.REACH)]


## Seconds until the next change.
func get_time_left() -> float:
	return maxf(_get_duration() - _time, 0.0)


## It has stopped following the ball: now it's time to dodge.
func is_committed() -> bool:
	return state in [State.WARNING, State.STRIKING]


## How far a place is from where the attack goes; less than 0 = it would be hit there.
func get_distance_to_strike(place: Vector3) -> float:
	var at: Vector3 = to_local(place) * Vector3(1.0, 0.0, 1.0)
	if get_attack() == Attack.SWEEP:
		var distance: float = at.distance_to(_body.position)
		return maxf(sweep_inner - distance, distance - WardenBody.REACH - ball.ball_radius)
	var from: Vector3 = _body.position + _get_front() * 1.5
	var to: Vector3 = _body.position + _get_front() * WardenBody.REACH
	return Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) - chop_half_width


## An opening scene can skip the rest of its entrance.
func finish_entrance() -> void:
	while state in [State.RISING, State.LEAPING, State.LANDED]:
		_time = _get_duration()
		_advance_state()


func wake() -> void:
	if state != State.DORMANT:
		return
	_enter(State.RISING)
	woke.emit()


func _physics_process(delta: float) -> void:
	_time += delta
	_watch_ball()
	_advance_state()
	_move(delta)
	if _is_in_sphere and state != State.REBORN:
		_sphere.advance(delta, ball, _is_ball_ready() and state == State.DUEL)
	_place_body(delta)
	_place_solid()
	_worlds.advance(delta, not ball.freeze and _is_player_in_control())
	_focus_camera()
	_fly_scraps(delta)
	_ball_velocity = ball.linear_velocity


func _advance_state() -> void:
	var share: float = clampf(_time / _get_duration(), 0.0, 1.0)
	match state:
		State.DORMANT:
			if _is_ball_ready():
				wake()
		State.RISING:
			# Its eyes light up before it moves.
			if share >= 0.2 and not _has_turned:
				_has_turned = true
				_body.set_awake(true)
				_hold(WardenPose.standing(), rise_time * 0.5, Ease.SMOOTH, WardenPose.heaving())
				_growl()
			_body.position = throne + OFF_THRONE * smoothstep(0.25, 0.65, share)
			if share >= 0.82 and not _has_crouched:
				_has_crouched = true
				_hold(WardenPose.gathering(), rise_time * 0.18)
			if share >= 1.0:
				_enter(State.LEAPING)
		State.LEAPING:
			_leap(share)
			if share >= 1.0:
				_body.position = LANDING
				_enter(State.LANDED)
		State.LANDED:
			if share >= 0.3 and not _has_turned:
				_has_turned = true
				_hold(WardenPose.roaring(), 0.4, Ease.SMOOTH, WardenPose.hoisting())
				_roar()
				_bar.show()
			if share >= 1.0:
				_bar.show()
				_enter(State.WAITING)
				has_entered.emit()
		State.WAITING:
			if share >= 1.0 and _is_ball_ready():
				if phase == 1:
					_enter(State.STALKING)
				elif _body.position.length() < 0.3:
					_enter(State.CASTING)
		State.STALKING:
			if not _is_ball_ready():
				_enter(State.WAITING)
			elif (share >= 1.0 and _is_facing_ball()) or _time > 4.0:
				_enter(State.AIMING)
		State.AIMING:
			if share >= 1.0:
				_enter(State.WARNING)
		State.WARNING:
			if share >= 1.0:
				_enter(State.STRIKING)
		State.STRIKING:
			if get_attack() == Attack.SWEEP:
				_check_sweep()
			if share >= 1.0:
				if get_attack() != Attack.SWEEP:
					_chop()
				_enter(State.STUCK)
		State.STUCK:
			_while_stuck(share)
		State.RECOVERING:
			if share >= 1.0 and phase > 1:
				_enter(State.WAITING)
			elif share >= 1.0:
				_attack_index = (_attack_index + 1) % _rounds[mini(hits, ROUNDS - 1)].size()
				_enter(State.STALKING)
		State.HURT:
			if share >= 0.6 and not _has_turned:
				_has_turned = true
				_hold(WardenPose.roaring(), 0.4, Ease.SMOOTH, WardenPose.hoisting())
				_growl()
			if share >= 1.0:
				_enter(State.WAITING)
		State.FALLING:
			if not _is_in_sphere:
				_fall(share)
			if share >= 1.0:
				if is_beaten():
					_enter(State.DEFEATED)
					defeated.emit()
				else:
					phase += 1
					hits = 0
					_enter(State.REBORN)
		State.REBORN:
			if _is_whole_rebirth and phase == 3:
				_be_sealed()
			elif _is_whole_rebirth:
				_be_reborn()
			else:
				_tremble = 0.05 * (1.0 - share)
				if share >= 1.0:
					_enter(State.DUEL if phase == 3 else State.WAITING)
		State.DUEL:
			# Here and not in the scene, so that it can be seen.
			var power: CharacterPower = CharacterHandling.find_power(ball)
			if power != null:
				power.break_curse()
		State.CASTING:
			if _is_tossing and _pose_time > WardenWorlds.TOSS_TIME + 0.1:
				_is_tossing = false
				_hold(WardenPose.casting(), 0.45)
			if not _worlds.is_running:
				_enter(State.SPENT)
		State.SPENT:
			_while_spent(share)


func _get_duration() -> float:
	var round_index: int = mini(hits, ROUNDS - 1)
	match state:
		State.RISING:
			return rise_time
		State.LEAPING:
			return leap_time
		State.LANDED:
			return land_time
		State.WAITING:
			return 0.4
		State.STALKING:
			return stalk_times[round_index]
		State.AIMING:
			return aim_time
		State.WARNING:
			return sweep_commit_time if get_attack() == Attack.SWEEP else chop_commit_times[round_index]
		State.STRIKING:
			return sweep_time if get_attack() == Attack.SWEEP else chop_time
		State.STUCK:
			return stuck_times[round_index] if get_attack() == Attack.STUCK_CHOP else 0.45
		State.RECOVERING:
			return 0.7
		State.HURT:
			return hurt_time
		State.FALLING:
			return fall_time if is_beaten() else burst_time
		State.REBORN:
			return (SEAL_TIME if phase == 3 else REBIRTH_TIME) if _is_whole_rebirth else reborn_time
		State.CASTING, State.DUEL:
			return INF
		State.SPENT:
			return spent_times[round_index]
	return 1.0


func _enter(to: State) -> void:
	var before: State = state
	state = to
	_time = 0.0
	_has_turned = false
	_has_crouched = false
	_tremble = 0.0
	_body.trail.is_cutting = state == State.STRIKING
	match state:
		State.LEAPING:
			_hold(WardenPose.leaping(), leap_time * 0.5, Ease.SMOOTH, WardenPose.hoisting())
			_play(_impact, swing_sound, 0.6)
		State.LANDED:
			_hold(WardenPose.crouching(), 0.16, Ease.SMOOTH, WardenPose.hoisting())
			_dip_velocity = -5.0
			_strike_floor(_body.position, 0.45)
		State.WAITING, State.STALKING:
			if before != State.RECOVERING and before != State.WAITING:
				_hold(_get_stance(), 0.7, Ease.SMOOTH, WardenPose.heaving() if phase == 1 else null)
		State.AIMING:
			# All the way up to the blow in one go.
			_choose_sweep_way()
			if get_attack() == Attack.SWEEP:
				_hold(WardenPose.sweeping(SWEEP_FROM * _sweep_way), aim_time + sweep_commit_time, Ease.WINDUP, WardenPose.heaving())
			else:
				_hold(WardenPose.raised(), aim_time + chop_commit_times[mini(hits, ROUNDS - 1)], Ease.WINDUP, WardenPose.hewing())
			_play(_impact, swing_sound, 0.45)
		State.WARNING:
			_body.set_danger(true)
			_play(_voice, warn_sound, 1.3 if get_attack() == Attack.SWEEP else 1.7)
		State.STRIKING:
			_has_struck = false
			_last_twist = _pose_now().twist
			_play(_impact, swing_sound, 0.6)
			if get_attack() == Attack.SWEEP:
				_hold(WardenPose.sweeping((SWEEP_FROM - SWEEP_TURN) * _sweep_way), sweep_time)
			else:
				_hold(WardenPose.chopped(), chop_time, Ease.SWING, WardenPose.hewing())
		State.STUCK:
			_body.set_danger(false)
			_tickled_leg = -1
		State.RECOVERING:
			_let_go_of_floor()
			_forget_turns()
			_hold(_get_stance(), 0.95, Ease.SMOOTH, WardenPose.heaving())
		State.HURT:
			_let_go_of_floor()
		State.FALLING:
			_let_go_of_floor()
			if _is_in_sphere:
				_roar()
		State.REBORN:
			_is_whole_rebirth = false
			rebirth_began.emit()
			if not _is_whole_rebirth:
				_burst_out()
				_hold(WardenPose.roaring(), 0.45, Ease.SMOOTH, WardenPose.hoisting())
				_roar()
				_strike_floor(_body.position, 0.5)
		State.DEFEATED:
			if _is_in_sphere:
				_sphere.put_away()
				_body.hide()
				_bar.hide()
		State.CASTING:
			_is_tossing = false
			_hold(WardenPose.casting(), 0.4, Ease.SMOOTH, WardenPose.hoisting())
			_play(_impact, swing_sound, 0.5)
			_worlds.start(_calls[mini(hits, ROUNDS - 1)], ball, _body.position, _body.sword, Vector3(0.0, 0.0, WardenBody.BLADE_LENGTH))
		State.SPENT:
			_hold(WardenPose.spent(), 0.5, Ease.SMOOTH, WardenPose.heaving())
			_dip_velocity = -2.0
			_worlds.shatter_ice()


## With its halo there's no room for the sword on its shoulder.
func _get_stance() -> WardenPose:
	return WardenPose.standing() if phase == 1 else WardenPose.casting()


# ---- Its blows

## Now and then the other way around.
func _choose_sweep_way() -> void:
	_sweep_way = -_sweep_way


func _is_facing_ball() -> bool:
	var to_ball: Vector3 = _get_way_to_ball()
	return to_ball.length() < WardenBody.REACH - 1.0 and absf(angle_difference(_yaw, atan2(to_ball.x, to_ball.z))) < deg_to_rad(15.0)


## It comes down here and now.
func _chop() -> void:
	_strike_floor(_body.position + _get_front() * (WardenBody.REACH - 2.0), 0.28)
	_dip_velocity = -4.0
	if not _can_hit_ball(3.0) or get_distance_to_strike(ball.global_position) >= 0.0:
		return
	var at: Vector3 = _get_way_to_ball()
	var across: Vector3 = _get_front().cross(Vector3.UP)
	var side: float = at.dot(across)
	# In the middle: to where there's more floor.
	if absf(side) < 0.4:
		side = -(_body.position + at).dot(across)
	_hit_ball(across * (1.0 if side >= 0.0 else -1.0))


func _check_sweep() -> void:
	var twist: float = _pose_now().twist
	var from: float = _last_twist
	_last_twist = twist
	if _has_struck or not _can_hit_ball(2.6) or get_distance_to_strike(ball.global_position) >= 0.0:
		return
	var at: Vector3 = _get_way_to_ball()
	var angle: float = rad_to_deg(atan2(at.x, at.z) - _yaw)
	# Wherever the blade has just come past.
	var passed: float = fposmod((from - angle) * _sweep_way, 360.0)
	if passed > absf(twist - from) + 4.0:
		return
	var out: Vector3 = at.normalized()
	_hit_ball((out + out.cross(Vector3.UP) * _sweep_way * 0.7).normalized())


func _can_hit_ball(most_height: float) -> bool:
	return not ball.freeze and _is_player_in_control() and to_local(ball.global_position).y < most_height


## `away`: seen from the hall.
func _hit_ball(away: Vector3) -> void:
	_has_struck = true
	away = global_basis * away
	var missing_speed: float = push_speed * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	ball.take_cut(ball.global_position - away * ball.ball_radius, away, push_speed)
	struck.emit(ball)


func _strike_floor(place: Vector3, strength: float) -> void:
	_play(_impact, chop_sound, 0.9)
	_dust.position = place + Vector3.UP * 0.2
	_dust.restart()
	_shake(strength, 0.5)


func _while_stuck(share: float) -> void:
	if get_attack() == Attack.STUCK_CHOP:
		_tremble = 0.05 * _get_tug()
		var beat: float = 1.0 + 0.09 * sin(_time * 11.0)
		for leg: int in 2:
			_body.set_weak(leg, is_leg_weak(leg), beat)
		if _check_ram():
			return
	if share >= 1.0:
		_enter(State.RECOVERING)


## True once a leg that shines was rammed hard enough.
func _check_ram() -> bool:
	if ball.freeze or not _is_player_in_control() or to_local(ball.global_position).y > 3.5:
		return false
	var at: Vector3 = to_local(ball.global_position) * Vector3(1.0, 0.0, 1.0)
	var leg: int = 0 if at.distance_to(_body.get_foot(0)) < at.distance_to(_body.get_foot(1)) else 1
	var way: Vector3 = _body.get_foot(leg) - at
	var gap: float = way.length() - LEG_RADIUS - ball.ball_radius
	if gap > 0.3:
		if gap > 1.0:
			_tickled_leg = -1
		return false
	way = way.normalized()
	var toward: Vector3 = global_basis * way
	# It may just have bounced off. It doesn't have to be a square hit, but a real one.
	var speed: float = 0.0
	for velocity: Vector3 in [ball.linear_velocity, _ball_velocity] as Array[Vector3]:
		if velocity.dot(toward) > velocity.length() * 0.25:
			speed = maxf(speed, velocity.length())
	if speed >= ram_speed and is_leg_weak(leg):
		_take_hit(leg, -way)
		return true
	if speed > 1.0 and _tickled_leg != leg:
		_tickled_leg = leg
		_play(_impact, clank_sound)
		tickled.emit()
	return false


## It tugs at its sword, over and over: 1 = as hard as it can.
func _get_tug() -> float:
	if state != State.STUCK or get_attack() != Attack.STUCK_CHOP:
		return 0.0
	var share: float = fmod(_time, 1.5) / 1.5
	return smoothstep(0.4, 0.62, share) * (1.0 - smoothstep(0.8, 0.98, share))


func _let_go_of_floor() -> void:
	_blade.disabled = true
	_body.set_danger(false)
	_body.set_heart(false)
	_worlds.take_back_piece(state in [State.HURT, State.FALLING])
	for leg: int in 2:
		_body.set_weak(leg, false)


# ---- Its second phase

## From its first moments on, but without a word: also when a fight goes on after a fall.
func _start_phase(which: int) -> void:
	phase = which
	hits = 0
	_attack_index = 0
	_greaves = [false, false]
	_show_armor()
	_body.set_breastplate(false)
	_body.set_awake(true)
	_body.set_reborn(1.0)
	_worlds.stop()
	_put_in_sphere(which == 3)
	_show_pips()


## Its last form: smaller, without its sword and its halo, and in a hall without a railing.
func _put_in_sphere(on: bool) -> void:
	_is_in_sphere = on
	_body.show()
	_body.scale = Vector3.ONE * (SPHERE_SIZE if on else 1.0)
	_body.sword.visible = not on
	_body.has_halo = not on
	_body.is_beaten = on
	_show_armor()
	for shape: CollisionShape3D in _legs + [_gap] as Array[CollisionShape3D]:
		shape.set_deferred(&"disabled", on)
	if on:
		_body.trail.clear()
		_body.set_heart(false)
		_sphere.put(_sphere.get_far_place(_get_flat(to_local(ball.global_position))), hits)
	else:
		_sphere.put_away()
	hall_opened.emit(on)


## As a scene, from its first moment on: whoever hears `rebirth_began` asks for it, and for
## finish_rebirth() afterwards. Returns the side it will look to, seen from the hall: where
## there's the most room.
func begin_whole_rebirth() -> Vector3:
	_is_whole_rebirth = true
	_rebirth_step = 0
	_bar.hide()
	_yaw_before = _yaw
	_seal_place = _sphere.get_far_place(_get_flat(to_local(ball.global_position)))
	var side: Vector3 = _get_flat(-_body.position)
	side = side.normalized() if side.length() > 2.0 else _get_front()
	if phase == 3:
		side = _get_flat(to_local(ball.global_position)) - _seal_place
		side = side.normalized()
	_yaw_after = atan2(side.x, side.z)
	return side


## Also when the scene has been skipped.
func finish_rebirth() -> void:
	if state != State.REBORN:
		return
	if _body.reborn < 1.0 or phase == 3:
		_start_phase(phase)
	_fx.clear()
	_curse_fx.hide()
	_yaw = _yaw_after
	_body.position.y = 0.0
	_is_whole_rebirth = false
	_show_pips()
	_bar.show()
	_enter(State.DUEL if phase == 3 else State.WAITING)


## Which way it looks, seen from the hall.
func get_front() -> Vector3:
	return _get_front()


func get_chest_position() -> Vector3:
	return to_global(_get_heart(_pose_now()))


func _be_reborn() -> void:
	var moments: Array[float] = [REBIRTH_EYES, REBIRTH_DRAW, REBIRTH_DRAW + 0.4, REBIRTH_DRAW + 0.8, REBIRTH_RISE, REBIRTH_BURST, REBIRTH_DROP, REBIRTH_LAND, REBIRTH_ROAR]
	while _rebirth_step < moments.size() and _time >= moments[_rebirth_step]:
		_rebirth_step += 1
		_reach_moment(_rebirth_step - 1)
	_yaw = lerp_angle(_yaw_before, _yaw_after, smoothstep(REBIRTH_DRAW, REBIRTH_BURST - 0.4, _time))
	var charge: float = smoothstep(REBIRTH_DRAW + 0.6, REBIRTH_BURST, _time)
	if _time < REBIRTH_DROP:
		_body.position.y = REBIRTH_HEIGHT * smoothstep(REBIRTH_RISE, REBIRTH_BURST, _time)
	else:
		_body.position.y = REBIRTH_HEIGHT * maxf(1.0 - pow((_time - REBIRTH_DROP) / (REBIRTH_LAND - REBIRTH_DROP), 2.0), 0.0)
	_tremble = 0.1 * charge if _time < REBIRTH_BURST else 0.0
	_fx.set_heart(get_chest_position(), charge if _time < REBIRTH_BURST else 0.0)
	# Its new form unfolds after the burst.
	if _time > REBIRTH_BURST:
		_body.set_reborn(clampf((_time - REBIRTH_BURST) / 0.8, 0.02, 1.0))
	if _time > REBIRTH_ROAR:
		_pips.value = clampi(int((_time - REBIRTH_ROAR) / 0.22), 0, ROUNDS)


func _reach_moment(which: int) -> void:
	match which:
		0:
			_body.set_awake(true)
			_growl()
		1, 2, 3:
			var trophy: int = which - 1
			if trophy < trophies.size() and trophies[trophy] != null:
				_fx.draw_from(trophies[trophy].global_position + Vector3.UP * 2.0, STREAM_COLORS[trophy])
			_play(_impact, charge_sound, 0.8 + 0.15 * trophy)
		4:
			_hold(WardenPose.ascending(), 1.5, Ease.SMOOTH)
		5:
			_burst_out()
			_fx.burst()
			_play(_impact, hurt_sound, 0.6)
			_grunt()
		6:
			_hold(WardenPose.leaping(), REBIRTH_LAND - REBIRTH_DROP, Ease.SMOOTH, WardenPose.hoisting())
		7:
			_body.position.y = 0.0
			_hold(WardenPose.crouching(), 0.16, Ease.SMOOTH, WardenPose.hoisting())
			_dip_velocity = -6.0
			_strike_floor(_body.position, 0.8)
			_fx.send_ring(to_global(_body.position))
		8:
			_hold(WardenPose.roaring(), 0.4, Ease.SMOOTH, WardenPose.hoisting())
			_roar()
			_pips.value = 0
			_bar.show()


# ---- Its third phase

func _be_sealed() -> void:
	var moments: Array[float] = [SEAL_EYES, SEAL_RAISE, SEAL_SMASH - 0.2, SEAL_SMASH, SEAL_REACH, SEAL_CURSE, SEAL_CLOSE, SEAL_DROP, SEAL_LAND, SEAL_ROAR]
	while _rebirth_step < moments.size() and _time >= moments[_rebirth_step]:
		_rebirth_step += 1
		_reach_last_moment(_rebirth_step - 1)
	if _time < SEAL_CLOSE:
		# The power streams into it, but then rings close in around it, and it shrinks.
		var share: float = smoothstep(SEAL_CURSE, SEAL_CLOSE, _time)
		_body.scale = Vector3.ONE * lerpf(1.0, SPHERE_SIZE, share * share)
		_body.position.y = SEAL_HEIGHT * share
		_tremble = 0.07 * smoothstep(SEAL_REACH, SEAL_CURSE, _time) + 0.12 * share
		_body.spin_halo(14.0 * share * get_physics_process_delta_time())
		if _time < SEAL_CURSE:
			_fx.set_heart(get_chest_position(), 0.55 * smoothstep(SEAL_REACH + 0.5, SEAL_CURSE, _time))
		else:
			_fx.set_heart(get_middle_position(), 0.55 * (1.0 - smoothstep(0.0, 0.3, share)))
			_curse_fx.close_in(to_local(get_middle_position()), (_time - SEAL_CURSE) / (SEAL_CLOSE - SEAL_CURSE), WardenSphere.RADIUS, _time)
			_struggle()
		return
	_curse_fx.hide()
	_yaw = lerp_angle(_yaw_before, _yaw_after, smoothstep(SEAL_CLOSE, SEAL_DROP, _time))
	_sphere.yaw = _yaw
	var up := Vector3.UP * (SEAL_HEIGHT + 2.0)
	var floor_place: Vector3 = _seal_place + Vector3.UP * WardenSphere.RADIUS
	var fallen: float = clampf((_time - SEAL_DROP) / (SEAL_LAND - SEAL_DROP), 0.0, 1.0)
	var over: Vector3 = Vector3.ZERO.lerp(_seal_place, smoothstep(SEAL_CLOSE + 0.6, SEAL_DROP, _time))
	var grown: float = clampf((_time - SEAL_CLOSE) / 0.45, 0.0, 1.0)
	_sphere.set_spin(1.0 if fallen < 1.0 else 24.0 * smoothstep(SEAL_ROAR, SEAL_TIME - 0.5, _time))
	_sphere.pose((over + up).lerp(floor_place, fallen * fallen), 1.0 + 1.6 * pow(grown - 1.0, 3.0) + 0.6 * pow(grown - 1.0, 2.0))
	_fx.set_heart(get_middle_position(), 0.0)
	if _time > SEAL_ROAR:
		_pips.value = clampi(int((_time - SEAL_ROAR) / 0.22), 0, ROUNDS)


func _reach_last_moment(which: int) -> void:
	match which:
		0:
			_body.set_awake(true)
			_growl()
		1:
			# Not behind its head: there are its horns and its halo.
			_hold(WardenPose.hewing(), SEAL_SMASH - 0.2 - SEAL_RAISE, Ease.WINDUP, WardenPose.heaving())
			_play(_impact, swing_sound, 0.5)
		2:
			_hold(WardenPose.chopped(), 0.2, Ease.SWING)
		3:
			_shatter_sword()
		4:
			_hold(WardenPose.reaching(), 0.6, Ease.SMOOTH, WardenPose.heaving())
			_growl()
			_play(_impact, charge_sound, 0.7)
			# Out of the cracks in the sky.
			for i: int in 3:
				var out: Vector3 = _get_front().rotated(Vector3.UP, PI + (i - 1) * 0.9)
				_fx.draw_from(to_global(out * 16.0 + Vector3.UP * 34.0), Color(0.85, 0.55, 1.0))
		5:
			# It isn't worthy.
			_play(_impact, hurt_sound, 0.7)
			_grunt()
			_shake(0.4, 0.5)
		6:
			_fx.burst()
			_put_in_sphere(true)
			_play(_impact, hurt_sound, 0.5)
		7:
			_play(_impact, swing_sound, 0.5)
		8:
			_strike_floor(_seal_place, 0.8)
			_fx.send_ring(to_global(_seal_place))
		9:
			_roar()
			_pips.value = 0
			_pips.lit_color = PIP_COLORS[phase - 1]
			_name.text = NAMES[phase - 1]
			_bar.show()


## One way, and the other: the rings don't let go.
func _struggle() -> void:
	if _pose_time >= _pose_duration:
		_has_struck = not _has_struck
		_hold(WardenPose.struggling(1.0 if _has_struck else -1.0), 0.3)


## On the floor of its hall, whose railing breaks away.
func _shatter_sword() -> void:
	var line: Vector3 = _get_front()
	for i: int in 7:
		_fling(_body.create_shard(i), global_transform * Transform3D(Basis(Vector3.UP, i * 1.3), _body.position + line * (4.5 + i) + Vector3.UP * 0.8),
			Vector3(randf_range(-7.0, 7.0), randf_range(8.0, 14.0), randf_range(-7.0, 7.0)))
	_body.sword.hide()
	_body.trail.clear()
	_strike_floor(_body.position + line * 8.0, 0.8)
	_fx.send_ring(to_global(_body.position))
	_dip_velocity = -5.0
	_grunt()
	hall_opened.emit(true)


## Rammed off the edge.
func _on_sphere_tipped(toward: Vector3) -> void:
	hits += 1
	_chips.position = _sphere.place
	_chips.restart()
	_suffer(-toward, ram_kick)
	if hits >= ROUNDS:
		_enter(State.FALLING)


func _on_sphere_fell(place: Vector3) -> void:
	if hits < ROUNDS:
		_sphere.start_round(hits)
		return
	# That was the last time.
	# Up where everybody can see it.
	var at := Vector3(place.x, 1.0, place.z)
	_fx.set_heart(to_global(at), 0.0)
	_fx.burst()
	_fx.send_ring(to_global(_get_flat(at)))
	for i: int in 12:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0)
		_fling(_body.create_piece(i), global_transform * Transform3D(Basis(Vector3.UP, TAU * i / 12.0), at + out), out * randf_range(3.0, 9.0) + Vector3.UP * randf_range(9.0, 17.0))
	_body.hide()
	_sphere.put_away()
	_shake(0.7, 0.9)
	_play(_impact, chop_sound, 0.6)


## Where its Sphere is, and running, or trying to stay on its feet.
func _place_in_sphere(delta: float) -> WardenPose:
	_yaw = _sphere.yaw
	_body.position = _sphere.place + Vector3.DOWN * (WardenSphere.RADIUS - 0.24)
	var effort: float = clampf(absf(_sphere.spin) / 12.0, 0.0, 1.0)
	_run_angle = wrapf(_run_angle + lerpf(2.0, 19.0, effort) * delta, 0.0, TAU * 10.0)
	var is_locked_up: bool = state == State.REBORN and _is_whole_rebirth and _time < SEAL_LAND
	var is_off_balance: bool = _sphere.move in [WardenSphere.Move.WOBBLING, WardenSphere.Move.TIPPING, WardenSphere.Move.GONE]
	var wanted: WardenPose = WardenPose.balancing(_run_angle * 3.0) if is_off_balance else WardenPose.running(_run_angle, effort)
	if is_locked_up:
		wanted = WardenPose.pounding(_time * 11.0)
	_sphere_pose = WardenPose.between(_sphere_pose, wanted, 1.0 - exp(-16.0 * delta))
	return WardenPose.between(_sphere_pose, _sphere_pose, 0.0)


## Out of its armor, which flies off in pieces.
func _burst_out() -> void:
	var middle: Vector3 = _get_heart(_pose_now())
	for i: int in 9:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 9.0)
		var piece: Node3D = _body.create_piece(i)
		_fling(piece, global_transform * Transform3D(Basis(Vector3.UP, TAU * i / 9.0), middle + out * 1.5 + Vector3.UP * (i % 3 - 1) * 0.8),
			out * randf_range(6.0, 9.0) + Vector3.UP * randf_range(4.0, 9.0))
	for leg: int in 2:
		if _greaves[leg]:
			_fling(_body.copy_greave(leg), _body.get_greave_place(leg), Vector3((leg * 2.0 - 1.0) * 5.0, 8.0, 0.0))
	_chips.position = middle
	_chips.restart()
	_start_phase(phase)


func _show_pips() -> void:
	_pips.value = ROUNDS - hits
	_pips.lit_color = PIP_COLORS[phase - 1]
	_name.text = NAMES[phase - 1]


## A quick throw with its free hand.
func _toss() -> void:
	if state != State.CASTING or _time < 0.45:
		return
	_is_tossing = true
	_hold(WardenPose.tossing(), WardenWorlds.TOSS_TIME, Ease.WINDUP)
	_play(_impact, swing_sound, 1.3)


func _while_spent(share: float) -> void:
	_body.set_heart(true, 1.0 + 0.12 * sin(_time * 9.0))
	if not _has_turned and _time >= 0.3:
		_has_turned = true
		# Never on the side of the sword it leans on: that would be in the way. Straight
		# in front of it if the ball is there already, so it doesn't come up under it.
		var out: Vector3 = _get_front().rotated(Vector3.UP, -deg_to_rad(piece_angle))
		if _get_flat(to_local(ball.global_position) - _body.position - out * piece_distance).length() < 3.0:
			out = _get_front()
		_worlds.drop_piece(to_local(_body.get_piece_place(hits)), _body.position + out * piece_distance, _get_heart(WardenPose.spent()), _body.get_piece_material(hits))
		_chips.position = to_local(_body.get_piece_place(hits))
		_chips.restart()
		_play(_impact, warn_sound, 0.8)
	if _is_player_in_control() and not ball.freeze and to_local(ball.global_position).distance_to(_get_heart(_pose_now())) < HEART_REACH:
		_take_heart_hit()
	elif share >= 1.0 and not _worlds.get_piece().is_throwing():
		_enter(State.RECOVERING)


## Seen from the hall.
func _get_heart(pose: WardenPose) -> Vector3:
	return Transform3D(Basis(Vector3.UP, _yaw), _body.position) * (WardenBody.get_torso_place(pose) * HEART)


func _take_heart_hit() -> void:
	var out: Vector3 = _get_way_to_ball()
	out = out.normalized() if out.length() > 0.1 else _get_front()
	_worlds.get_piece().let_go_of_ball()
	_chips.position = _get_heart(_pose_now())
	_chips.restart()
	hits += 1
	_suffer(out, heart_kick)
	_body.flash_heart()
	_hold(WardenPose.reeling(hits % 2), 0.3)
	_enter(State.HURT if hits < ROUNDS else State.FALLING)


# ---- Getting hurt

## Any hit: the ball bounces off, `out` as seen from the hall.
func _suffer(out: Vector3, kick: Vector2) -> void:
	_show_pips()
	var away: Vector3 = global_basis * out
	ball.linear_velocity = away * kick.x + Vector3.UP * kick.y
	ball.impacted.emit(ball.global_position - away * ball.ball_radius, away, 14.0)
	_play(_impact, hurt_sound)
	_grunt()
	_shake(0.35, 0.6)
	hurt.emit(hits)
	_dip_velocity = -4.5


func _take_hit(leg: int, out: Vector3) -> void:
	hits += 1
	_attack_index = 0
	_suffer(out, ram_kick)
	_chips.position = _body.get_foot(leg) + Vector3.UP * 1.6
	_chips.restart()
	if _greaves[leg]:
		_fling(_body.copy_greave(leg), _body.get_greave_place(leg), out * -3.0 + Vector3.UP * 9.0)
		_greaves[leg] = false
		_show_armor()
	_hold(WardenPose.reeling(leg), 0.3, Ease.SMOOTH, WardenPose.hoisting())
	_enter(State.HURT if hits < ROUNDS else State.FALLING)


## It staggers, sinks to its knee, and its breastplate bursts.
func _fall(share: float) -> void:
	_tremble = 0.06 * (1.0 - share)
	if share >= 0.32 and not _has_turned:
		_has_turned = true
		_hold(WardenPose.kneeling(), 0.5, Ease.SWING)
	if share >= 0.45 and _body.sword.visible and not _has_struck:
		_has_struck = true
		_strike_floor(_body.position + _get_front() * 1.5, 0.4)
		_dip_velocity = -2.5
	if share >= 0.7 and not is_beaten():
		_body.set_awake(false)
	if share >= 0.8 and is_beaten():
		_body.set_awake(false)
		_bar.hide()


func _show_armor() -> void:
	for leg: int in 2:
		# The power that it has drawn in gives it back what it had lost.
		_body.set_greave(leg, _greaves[leg] or _is_in_sphere)


## A piece of its armor flies off and is gone soon after.
func _fling(scrap: Node3D, from: Transform3D, velocity: Vector3) -> void:
	add_child(scrap)
	scrap.global_transform = from
	_scraps.append({"node": scrap, "velocity": velocity, "left": 1.7})


func _fly_scraps(delta: float) -> void:
	for scrap: Dictionary in _scraps.duplicate():
		var node: Node3D = scrap["node"]
		scrap["left"] -= delta
		scrap["velocity"] += Vector3.DOWN * 24.0 * delta
		node.position += scrap["velocity"] * delta
		if node.position.y < 0.7 and _get_flat(node.position).length() < arena_radius and scrap["velocity"].y < 0.0:
			node.position.y = 0.7
			scrap["velocity"] *= Vector3(0.6, -0.4, 0.6)
		node.rotate_x(6.0 * delta)
		if scrap["left"] < 0.4:
			node.scale = Vector3.ONE * maxf(scrap["left"] / 0.4, 0.02)
		if scrap["left"] <= 0.0:
			_scraps.erase(scrap)
			node.queue_free()


# ---- Moving

func _get_front() -> Vector3:
	return Basis(Vector3.UP, _yaw) * Vector3.BACK


## Along the floor, seen from the hall.
func _get_way_to_ball() -> Vector3:
	return (to_local(ball.global_position) - _body.position) * Vector3(1.0, 0.0, 1.0)


func _move(delta: float) -> void:
	var wanted_turn: float = 0.0
	var wanted_velocity := Vector3.ZERO
	if state in [State.STALKING, State.AIMING, State.WAITING, State.CASTING] and _is_ball_ready():
		var to_ball: Vector3 = _get_way_to_ball()
		if to_ball.length() > 0.5:
			# Less and less, the further it is into its wind-up.
			var most: float = deg_to_rad(turn_speed)
			if state == State.AIMING:
				most *= 1.0 - 0.8 * clampf(_time / _get_duration(), 0.0, 1.0)
			elif state == State.CASTING:
				most *= 0.6
			wanted_turn = clampf(angle_difference(_yaw, atan2(to_ball.x, to_ball.z)) * 6.0, -most, most)
		if state == State.STALKING:
			var way: Vector3 = (_body.position + to_ball - to_ball.normalized() * 7.0).limit_length(roam_radius) - _body.position
			# Not backwards: it isn't afraid.
			if to_ball.length() > 7.5 and way.length() > 0.1:
				wanted_velocity = way.normalized() * minf(walk_speed, way.length() * 3.0)
	if state == State.WAITING and phase > 1:
		# Back to the middle of its hall.
		wanted_velocity = (-_body.position * 3.0).limit_length(walk_speed) * Vector3(1.0, 0.0, 1.0)
	if state in [State.STALKING, State.AIMING, State.WAITING, State.CASTING]:
		_turn_velocity = lerpf(_turn_velocity, wanted_turn, 1.0 - exp(-10.0 * delta))
		_yaw = wrapf(_yaw + _turn_velocity * delta, -PI, PI)
		_walk_velocity = _walk_velocity.move_toward(wanted_velocity, 9.0 * delta)
		_body.position = (_body.position + _walk_velocity * delta).limit_length(maxf(roam_radius, _body.position.length()))
	else:
		_turn_velocity = 0.0
		_walk_velocity = Vector3.ZERO
	_gait = move_toward(_gait, clampf(_walk_velocity.length() / walk_speed, 0.0, 1.0), delta * 4.0)


func _leap(share: float) -> void:
	var start: Vector3 = throne + OFF_THRONE
	var up: float = 4.0 * 9.0 * share * (1.0 - share)
	_body.position = start.lerp(LANDING, share) + Vector3.UP * up


## From however it holds itself now, on in the way it was moving, and past `via`.
func _hold(pose: WardenPose, duration: float, how: Ease = Ease.SMOOTH, via: WardenPose = null) -> void:
	const MOMENT: float = 0.02
	var now: WardenPose = _pose_now()
	_drift_from = null
	if _pose_time < _pose_duration and duration > 0.0:
		_pose_time -= MOMENT
		_drift_from = _pose_now()
		_drift_to = now
		# As far as it would go in one second, divided by this.
		_drift_scale = 1.0 / MOMENT
	_from_pose = now
	_to_pose = pose
	_via_pose = via
	_pose_time = 0.0
	_pose_duration = duration
	_pose_ease = how


func _pose_now() -> WardenPose:
	var share: float = 1.0 if _pose_duration <= 0.0 else clampf(_pose_time / _pose_duration, 0.0, 1.0)
	var way: float = smoothstep(0.0, 1.0, share)
	match _pose_ease:
		Ease.SWING:
			way = share * share
		Ease.WINDUP:
			way = lerpf(way, share, 0.6)
	var pose: WardenPose = WardenPose.between(_from_pose, _to_pose, way) if _via_pose == null \
			else WardenPose.curve(_from_pose, _via_pose, _to_pose, way)
	if _drift_from != null and share < 1.0:
		pose.drift(_drift_from, _drift_to, _drift_scale * _pose_time * pow(1.0 - share, 3.0))
	return pose


## After going all the way around, it's where it would be anyway.
func _forget_turns() -> void:
	_to_pose = _pose_now()
	_to_pose.twist = wrapf(_to_pose.twist, -180.0, 180.0)
	_via_pose = null
	_drift_from = null
	_pose_duration = 0.0


func _place_body(delta: float) -> void:
	_pose_time += delta
	_life += delta
	_dip_velocity += (-170.0 * _dip - 13.0 * _dip_velocity) * delta
	_dip += _dip_velocity * delta
	var pose: WardenPose = _place_in_sphere(delta) if _is_in_sphere else _pose_now()
	_place_feet(pose, delta)
	_liven_up(pose, delta)
	_thrust = move_toward(_thrust, 0.0, delta * 3.5)
	if state == State.CASTING:
		pose.hilt += Vector3(0.0, 0.8, 0.25) * smoothstep(0.0, 1.0, _thrust)
	pose.hilt += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _tremble
	# Not `rotation`: it can be small.
	_body.basis = Basis(Vector3.UP, _yaw).scaled(_body.scale)
	_look_at_ball(pose, delta)
	_body.mood = _get_mood()
	_body.take_pose(pose, _gaze, _soles, delta)
	# Each hit has cost it one of them, and one may be lying on the floor.
	for piece: int in ROUNDS:
		var is_off: bool = piece == hits and _worlds.get_piece().phase != WardenArmorPiece.Phase.AWAY
		_body.show_piece(piece, phase == 1 or (phase == 2 and piece >= hits and not is_off))


func _get_mood() -> WardenBody.Mood:
	const Mood := WardenBody.Mood
	match state:
		State.DORMANT, State.RISING, State.LEAPING:
			return Mood.SMUG
		State.LANDED, State.HURT:
			if _has_turned:
				return Mood.FURIOUS
			return Mood.SMUG if state == State.LANDED else Mood.DIZZY
		State.WAITING, State.STALKING:
			return Mood.SMUG if phase == 1 and hits == 0 else Mood.ANGRY
		State.STUCK:
			return Mood.STRAINING if get_attack() == Attack.STUCK_CHOP else Mood.ANGRY
		State.CASTING:
			return Mood.SMUG if _is_tossing else Mood.FURIOUS
		State.SPENT:
			return Mood.TIRED
		State.FALLING:
			return Mood.PANICKING if _is_in_sphere else (Mood.TIRED if _has_turned else Mood.DIZZY)
		State.REBORN:
			if _is_whole_rebirth and phase == 3:
				if _time < SEAL_RAISE:
					return Mood.TIRED
				return Mood.PANICKING if _time > SEAL_CURSE and _time < SEAL_LAND else Mood.FURIOUS
			if _is_whole_rebirth:
				return Mood.TIRED if _time < REBIRTH_RISE else (Mood.STRAINING if _time < REBIRTH_BURST else Mood.FURIOUS)
			return Mood.FURIOUS
		State.DUEL:
			if _sphere.move in [WardenSphere.Move.WOBBLING, WardenSphere.Move.TIPPING, WardenSphere.Move.GONE]:
				return Mood.PANICKING
			return Mood.DIZZY if _sphere.move == WardenSphere.Move.BOUNCING else Mood.FURIOUS
		State.DEFEATED:
			return Mood.PANICKING
	return Mood.ANGRY


## Its feet stay where they are while its body moves on, until one is too far behind:
## then it takes a step to where the body will be.
func _place_feet(pose: WardenPose, delta: float) -> void:
	var body := Transform3D(Basis(Vector3.UP, _yaw), _body.position)
	var is_loose: bool = LOOSE_FEET.has(state)
	var furthest: int = -1
	var most: float = 1.0
	for side: int in 2:
		var home: Transform3D = body * WardenBody.get_foot_place(pose, side)
		if is_loose or _feet[side].origin.distance_to(home.origin) > 5.0:
			_step_shares[side] = -1.0
			var is_far: bool = _feet[side].origin.distance_to(home.origin) > 5.0 and state != State.LEAPING
			_soles[side] = WardenBody.get_foot_place(pose, side) if is_far or state == State.DORMANT \
					else _soles[side].interpolate_with(WardenBody.get_foot_place(pose, side), 1.0 - exp(-12.0 * delta))
			_feet[side] = body * _soles[side]
			continue
		home.origin += _walk_velocity * 0.3
		if _step_shares[side] >= 0.0:
			_take_step(side, home, delta)
		else:
			var off: float = ((home.origin - _feet[side].origin) * Vector3(1.0, 0.0, 1.0)).length() / lerpf(STEP_AT.y, STEP_AT.x, _gait)
			off = maxf(off, _feet[side].basis.z.angle_to(home.basis.z) / 0.4)
			# It's still up in the air from before.
			if _feet[side].origin.y > 0.05:
				off = maxf(off, 2.0)
			if off > most:
				most = off
				furthest = side
		_soles[side] = body.affine_inverse() * _feet[side]
	if furthest >= 0 and _step_shares[1 - furthest] < 0.0:
		_step_shares[furthest] = 0.0
		_step_from[furthest] = _feet[furthest]


func _take_step(side: int, home: Transform3D, delta: float) -> void:
	var duration: float = STEP_TIMES.z if state == State.STRIKING else lerpf(STEP_TIMES.y, STEP_TIMES.x, _gait)
	_step_shares[side] = minf(_step_shares[side] + delta / duration, 1.0)
	var share: float = _step_shares[side]
	var from: Transform3D = _step_from[side]
	var sole: Transform3D = from.interpolate_with(home, smoothstep(0.0, 1.0, share))
	sole.origin.y = lerpf(from.origin.y, 0.0, share) + sin(PI * share) * lerpf(STEP_HEIGHTS.y, STEP_HEIGHTS.x, _gait)
	# It rolls off its toes and comes down on its heel.
	sole.basis = sole.basis * Basis(Vector3.RIGHT, sin(TAU * share) * lerpf(0.15, 0.35, _gait))
	_feet[side] = sole
	if share < 1.0:
		return
	_step_shares[side] = -1.0
	_dip_velocity -= lerpf(0.5, 1.5, _gait)
	_play(_steps, step_sound, randf_range(0.75, 0.9))
	_shake(lerpf(0.02, 0.05, _gait), 0.25)


## What the poses leave out: it breathes, its weight goes from foot to foot, its shoulders
## turn against its hips, and its knees give way under a blow.
func _liven_up(pose: WardenPose, delta: float) -> void:
	if state in [State.DORMANT, State.DEFEATED]:
		_weight = 0.0
		_dip = 0.0
		return
	var before: Transform3D = WardenBody.get_torso_place(pose)
	var before_twist: float = deg_to_rad(pose.twist)
	var is_stuck: bool = state == State.STUCK
	var weight: float = 0.0
	var lift: float = 0.0
	for side: int in 2:
		if _step_shares[side] >= 0.0:
			weight = 1.0 - side * 2.0
			lift = sin(PI * _step_shares[side])
	_weight = lerpf(_weight, weight, 1.0 - exp(-7.0 * delta))
	# How much further its right foot is in front than the pose says.
	var stagger: float = 0.0
	if not LOOSE_FEET.has(state):
		stagger = clampf((_soles[1].origin.z - _soles[0].origin.z - pose.stride[1] + pose.stride[0]) * 0.5, -1.5, 1.5)
	pose.aside += 0.32 * _weight * lerpf(0.5, 1.0, _gait)
	pose.sway -= 3.5 * _weight * lerpf(0.4, 1.0, _gait)
	pose.height += lift * 0.16 * _gait
	pose.lean += 6.0 * _gait
	if not is_stuck:
		pose.twist += 9.0 * stagger * _gait
		pose.left_hand += Vector3(0.0, 0.25 * absf(stagger), 1.4 * stagger) * _gait
		pose.height += sin(_life * 2.0) * 0.06
		pose.lean += sin(_life * 2.0 - 0.7) * 1.3
		pose.sway += sin(_life * 0.9) * 1.2
		pose.left_hand += Vector3(sin(_life * 0.9), sin(_life * 2.0 - 1.2), 0.0) * 0.1
	# Its hands go where its shoulders go.
	var moved: Transform3D = WardenBody.get_torso_place(pose) * before.affine_inverse()
	var turned := Basis(Vector3.UP, before_twist)
	var back := Basis(Vector3.UP, -deg_to_rad(pose.twist))
	if not is_stuck:
		pose.hilt = back * (moved * (turned * pose.hilt))
		pose.blade = back * (moved.basis * (turned * pose.blade))
		pose.flat = back * (moved.basis * (turned * pose.flat))
		pose.left_hand = back * (moved * (turned * pose.left_hand))
	# But not down with its knees, or up when it pulls: its arms give.
	var tug: float = _get_tug()
	pose.height += maxf(_dip, -0.7) + 0.35 * tug
	pose.lean += -_dip * 18.0 - 15.0 * tug
	pose.forward -= 0.35 * tug


func _look_at_ball(pose: WardenPose, delta: float) -> void:
	var wanted := Vector2.ZERO
	if state in [State.DORMANT, State.FALLING, State.DEFEATED]:
		wanted = Vector2(0.0, 18.0)
	elif state == State.REBORN and _is_whole_rebirth:
		wanted.y = 18.0 if _time < REBIRTH_EYES else (-14.0 if _time < REBIRTH_DROP else 0.0)
	elif state not in [State.LANDED, State.HURT, State.REBORN] or not _has_turned:
		var at: Vector3 = Basis(Vector3.UP, -_yaw - deg_to_rad(pose.twist)) * _get_way_to_ball()
		# Not as far toward its sword, which would be in its way.
		wanted.x = clampf(rad_to_deg(atan2(at.x, at.z)), -60.0, 60.0 if _is_in_sphere else 25.0)
		wanted.y = clampf(rad_to_deg(atan2(6.0, maxf(at.length(), 1.0))) - pose.lean * 0.3, 0.0, 35.0 - 0.5 * maxf(wanted.x, 0.0))
		if _is_in_sphere:
			# Now they're as high up as each other.
			wanted.y = -8.0
	_gaze = _gaze.lerp(wanted, 1.0 - exp(-8.0 * delta))


# ---- What the ball rolls into

func _build_solid() -> void:
	for leg: int in 2:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = LEG_RADIUS
		cylinder.height = 4.0
		_legs.append(_add_shape(cylinder))
	# Between them, or the ball would get in there.
	var between := CylinderShape3D.new()
	between.radius = 0.8
	between.height = 4.0
	_gap = _add_shape(between)
	var box := BoxShape3D.new()
	box.size = Vector3(BLADE_HALF_WIDTH * 2.0, 1.1, WardenBody.BLADE_LENGTH - 0.6)
	_blade = _add_shape(box)
	_blade.disabled = true


func _add_shape(shape: Shape3D) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	_solid.add_child(collision)
	return collision


func _place_solid() -> void:
	for leg: int in 2:
		if _is_in_sphere:
			return
		_legs[leg].position = _body.get_foot(leg) + Vector3.UP * (_body.position.y + 2.0)
	_gap.position = (_legs[0].position + _legs[1].position) * 0.5
	# Once the ball is out of the way.
	if state == State.SPENT and _time > 0.6:
		_place_blade(_get_way_to_ball().distance_to(_get_flat(_body.basis * (_body.sword.transform * Vector3(0.0, 0.0, 5.5)))) > 1.6)
	elif state == State.STUCK and get_attack() != Attack.SWEEP:
		_place_blade(get_distance_to_strike(ball.global_position) > BLADE_HALF_WIDTH + ball.ball_radius + 0.05 - chop_half_width)


func _place_blade(is_clear: bool) -> void:
	var sword: Transform3D = _body.transform * _body.sword.transform
	_blade.transform = sword.translated_local(Vector3(0.0, 0.0, 0.6 + (WardenBody.BLADE_LENGTH - 0.6) * 0.5))
	if _blade.disabled and is_clear:
		_blade.disabled = false


func _get_flat(at: Vector3) -> Vector3:
	return at * Vector3(1.0, 0.0, 1.0)


# ---- Starting over

func _go_dormant() -> void:
	phase = 1
	hits = 0
	_worlds.stop()
	_attack_index = 0
	_greaves = [true, true]
	_show_armor()
	_body.set_breastplate(true)
	_body.set_reborn(0.0)
	_put_in_sphere(false)
	_fx.clear()
	_curse_fx.hide()
	_body.set_awake(false)
	_body.position = throne
	_yaw = 0.0
	_bar.hide()
	_show_pips()
	_let_go_of_floor()
	_body.trail.clear()
	_hold(WardenPose.seated(), 0.0)
	_enter(State.DORMANT)
	went_dormant.emit()


## Back at a checkpoint it waits for the ball; from the stage's start all begins
## anew, except in Time Attack, which has no checkpoints to come back to.
func _on_ball_teleported() -> void:
	_shut_in(false)
	_worlds.stop()
	_is_fight_on = false
	if state == State.DORMANT:
		return
	if _level != null and not _level.is_time_attack() and not _level.has_reached_checkpoint():
		_go_dormant()
	elif state == State.FALLING and is_beaten():
		_time = _get_duration()
	elif state == State.DEFEATED:
		# Without checkpoints the ball has to come through here once more.
		if _level != null and _level.is_time_attack():
			ball_let_out.emit()
	else:
		if state == State.FALLING:
			_start_phase(phase + 1)
		elif state == State.REBORN:
			_start_phase(phase)
			_fx.clear()
			_curse_fx.hide()
		_attack_index = 0
		_let_go_of_floor()
		_forget_turns()
		_body.set_awake(true)
		_bar.show()
		_body.position = LANDING if phase == 1 else Vector3.ZERO
		_yaw = 0.0
		if phase == 3:
			_put_in_sphere(true)
		_enter(State.DUEL if phase == 3 else State.WAITING)


func _is_ball_ready() -> bool:
	return _is_player_in_control() and not get_tree().paused and _is_ball_shut_in and _get_ball_distance() < arena_radius + 0.5


## From the middle of the hall.
func _get_ball_distance() -> float:
	var at: Vector3 = to_local(ball.global_position)
	return Vector2(at.x, at.z).length()


## The way back closes behind the ball, and opens for one that got out anyway.
func _watch_ball() -> void:
	var height: float = to_local(ball.global_position).y
	var is_inside: bool = _get_ball_distance() < arena_radius - ENTRANCE_DEPTH and height > 0.0 and height < 12.0
	if is_beaten():
		var power: CharacterPower = CharacterHandling.find_power(ball)
		if power != null:
			power.break_curse()
		_shut_in(false)
	elif not _is_ball_shut_in:
		if is_inside and _is_player_in_control() and ball.is_on_ground():
			_shut_in(true)
			if state != State.DORMANT:
				resumed.emit()
	elif _get_ball_distance() > arena_radius + 2.0:
		_shut_in(false)
	# There's no way out of its hall but down.
	if _is_fight_on and height < LOST_HEIGHT and not is_beaten() and _level != null:
		_is_fight_on = false
		_level.fall_out_for_good()


func _shut_in(is_in: bool) -> void:
	if is_in == _is_ball_shut_in:
		return
	_is_ball_shut_in = is_in
	_is_fight_on = _is_fight_on or is_in
	var power: CharacterPower = CharacterHandling.find_power(ball)
	if power != null and is_in and phase < 3:
		power.curse()
	elif power != null:
		power.lift_curse()
	(ball_shut_in if is_in else ball_let_out).emit()


func _is_player_in_control() -> bool:
	return _level == null or _level.state == Level.State.PLAYING


## On the Warden, also while it falls.
func _focus_camera() -> void:
	var wants_focus: bool = _is_ball_shut_in or state == State.FALLING
	if _level == null or _level.camera_rig == null or wants_focus == _is_focused:
		return
	_is_focused = wants_focus
	_level.camera_rig.focus_on(_body if wants_focus else null)


func _shake(distance: float, duration: float) -> void:
	if _level != null and _level.camera_rig != null:
		_level.camera_rig.shake(distance, duration)


func _roar() -> void:
	_play(_voice, roar_sound)


func _growl() -> void:
	_growls += 1
	_say(growl_sounds, _growls)


func _grunt() -> void:
	_grunts += 1
	_say(grunt_sounds, _grunts)


## One of `sounds` after the other, so that he never makes the same one twice in a row.
func _say(sounds: Array[AudioStream], turn: int) -> void:
	if not sounds.is_empty():
		_play(_voice, sounds[turn % sounds.size()], randf_range(0.95, 1.05))


func _play(player: AudioStreamPlayer3D, sound: AudioStream, pitch: float = 1.0) -> void:
	if sound != null and player.is_inside_tree():
		player.stream = sound
		player.pitch_scale = pitch
		player.play()
