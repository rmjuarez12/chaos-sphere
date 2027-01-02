class_name Warden
extends Node3D
## Final boss: the giant suit of armor that built the Chaos Sphere. It gets up from its
## throne, leaps into its hall and walks after the ball with a huge sword.
## In its first phase the ball knocks the armor off its legs. It has two blows: it chops, or
## it hops back across the hall and darts at the ball as soon as it's down, its sword in front
## of it. A chop sends a shockwave over the floor, with gaps to roll through; a thrust wraps
## all of it in a cone of power, and whatever that touches is hit. Each round ends with a chop that
## leaves the sword stuck in the floor: ram a shin that shines then.
##   Round 1: one or two blows first. Either leg will do, and loses its greave.
##   Round 2: up to three, and faster. Only the other leg shines now.
##   Round 3: two or three, faster still. Without greaves both legs shine.
## Which blows come, and when, is left to chance: a chop may be a feint that turns into a
## thrust, or the next blow follows without a step in between, more and more often.
## Then it sinks to its knee, its breastplate bursts, and there's light inside.
## In its second phase it stands in the middle of the hall and calls the worlds it has made
## (see WardenWorlds): ice and cogwheels, fire and the jungle, then all of them. Each time that leaves it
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
enum Attack { CHOP, THRUST, STUCK_CHOP }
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
## A ball this close to its middle is in the way of its legs as it darts past.
const BODY_HALF_WIDTH: float = 3.2
const THRUST_STRETCH: float = 0.1
## How far the aura of a thrust goes past the tip of its sword, and how long it takes to
## flare up and to go out.
const AURA_NOSE: float = 1.7
const AURA_TIMES := Vector2(0.22, 0.16)
const AURA_TAIL: float = -0.4
## Of the one around all of it: how high its middle is, how much taller than wide it is, how
## far back it frays, and how long it is before its arm is stretched out (share of it).
const GREAT_AURA_HEIGHT: float = 3.0
const GREAT_AURA_TALLNESS: float = 1.65
## Behind its back it only hits this far.
const AURA_BACK: float = 1.5
const GREAT_AURA_TAIL: float = -9.0
const GREAT_AURA_SHORT: float = 0.45
## The part of its hop in which it turns to where it will dart.
const HOP_TURN_SHARE: float = 0.45
## Of blows before the one that gets stuck, in each round: at least, at most.
const BLOW_COUNTS: Array[Vector2i] = [Vector2i(1, 2), Vector2i(1, 3), Vector2i(2, 3)]
## At most this many shockwaves at once.
const WAVES: int = 4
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
const STREAM_COLORS: Array[Color] = [Color(0.4, 0.8, 1.0), Color(1.0, 0.4, 0.1), Color(1.0, 0.75, 0.2), Color(0.45, 1.0, 0.35)]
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

@export_group("Camera")
## How far up the view goes while many small things fly around: 0 = not at all, 1 = as steep
## as CameraRig's view from above.
@export_range(0.0, 1.0, 0.05) var high_view: float = 0.45
## It stays up there this long after the last of them.
@export_range(0.0, 5.0, 0.1, "suffix:s") var high_view_linger: float = 0.8

@export_group("Rhythm")
@export_range(0.1, 10.0, 0.1, "suffix:s") var rise_time: float = 3.0
@export_range(0.1, 10.0, 0.1, "suffix:s") var leap_time: float = 1.3
@export_range(0.1, 10.0, 0.1, "suffix:s") var land_time: float = 1.7
@export_range(0.1, 20.0, 0.1, "suffix:m/s") var walk_speed: float = 5.6
@export_range(10.0, 720.0, 5.0, "suffix:°/s") var turn_speed: float = 190.0
## Between two attacks, in each round: anything from a third of it to a bit more.
@export var stalk_times: Array[float] = [0.75, 0.55, 0.35]
## How fast everything else goes in each round: 2 = twice as fast.
@export var tempos: Array[float] = [1.15, 1.28, 1.4]
## Each blow is a bit faster or slower than that (share of it).
@export_range(0.0, 0.5, 0.01) var tempo_spread: float = 0.12
## How far ahead of the ball it aims at most, in each round.
@export var aim_leads: Array[float] = [0.08, 0.16, 0.24]
## How likely a chop is a feint, in each round.
@export var feint_chances: Array[float] = [0.3, 0.4, 0.45]
## How likely it hops once more instead of a thrust, in each round.
@export var second_hop_chances: Array[float] = [0.2, 0.3, 0.35]
## How likely the next blow comes without a step in between, in each round.
@export var combo_chances: Array[float] = [0.45, 0.6, 0.75]
## The first part of the wind-up, in which it still turns with the ball.
@export_range(0.1, 5.0, 0.05, "suffix:s") var aim_time: float = 0.5
## The rest of it: the time to get out of the way.
@export_range(0.1, 5.0, 0.05, "suffix:s") var chop_commit_time: float = 0.58
## How long its hop back takes before a thrust. It darts as soon as it's down.
@export_range(0.1, 5.0, 0.05, "suffix:s") var hop_time: float = 1.05
## It hops back this far to either side at most, so its thrust can come from anywhere.
@export_range(0.0, 90.0, 1.0, "suffix:°") var hop_spread: float = 35.0
## The part of it in which it aims. Its body goes on turning that way for a while.
@export_range(0.05, 0.9, 0.05) var hop_aim_share: float = 0.1
@export_range(0.05, 2.0, 0.01, "suffix:s") var chop_time: float = 0.2
@export_range(0.05, 2.0, 0.01, "suffix:s") var thrust_time: float = 0.2
## Between blows in one go. It turns this fast instead.
@export_range(0.05, 2.0, 0.05, "suffix:s") var combo_pause: float = 0.3
@export_range(10.0, 1080.0, 5.0, "suffix:°/s") var combo_turn_speed: float = 480.0
## How long the sword stays stuck, in each round.
@export var stuck_times: Array[float] = [7.0, 7.0, 6.0]
@export_range(0.1, 10.0, 0.1, "suffix:s") var hurt_time: float = 2.2
@export_range(0.1, 10.0, 0.1, "suffix:s") var fall_time: float = 3.2

@export_group("Blows")
## The ball's middle this close to the middle of the blade is a hit.
@export_range(0.5, 5.0, 0.05, "suffix:m") var chop_half_width: float = 1.45
## Of the cone around the blade in a thrust, at the hilt. Only to be seen.
@export_range(0.3, 5.0, 0.05, "suffix:m") var aura_radius: float = 2.0
## Of the one around all of it, where it stands: a ball that touches it is hit.
@export_range(1.0, 8.0, 0.05, "suffix:m") var great_aura_radius: float = 4.0
## Its push, next to the others.
@export_range(0.5, 3.0, 0.05) var thrust_push: float = 1.3
## How far from the middle of the hall it starts to dart, and where it stops on the other side.
@export var thrust_radii := Vector2(7.5, 6.0)
@export_range(0.0, 10.0, 0.1, "suffix:m") var hop_height: float = 2.2
## Away from the blade (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 7.5

@export_group("Shockwaves")
## In each round.
@export var wave_speeds: Array[float] = [7.5, 8.3, 9.0]
@export var wave_gaps: Array[float] = [4.4, 4.1, 3.8]
@export_range(0.0, 3.0, 0.05, "suffix:s") var wave_swell_time: float = 0.3
## How fast a ball has to go to make it to the nearest gap.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var wave_demanded_speed: float = 2.4
## Only a little, or the ball would hop over the rail.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var wave_hop: float = 2.2
## After a blow or a wave has hit, no wave does for this long.
@export_range(0.0, 5.0, 0.05, "suffix:s") var mercy_time: float = 0.9

@export_group("Ram")
## The ball has to be at least this fast.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var ram_speed: float = 4.0
## The ball bounces off: back and up.
@export var ram_kick := Vector2(7.0, 5.5)
## The same when its dash and Bolt's run into each other.
@export var clash_kick := Vector2(3.5, 4.5)

@export_group("Second Phase")
## Of the frozen world, the volcano, the clockwork world and the jungle: rays go there.
@export var trophies: Array[Node3D] = []
## Until it's back on its feet after its breastplate has burst, and its roar.
@export_range(0.1, 10.0, 0.1, "suffix:s") var burst_time: float = 1.4
@export_range(0.1, 10.0, 0.1, "suffix:s") var reborn_time: float = 1.5
## How long it stays on its knee, in each round.
@export var spent_times: Array[float] = [6.0, 5.5, 5.5]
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
@export var clash_sound: AudioStream = preload("res://assets/audio/lightning_clash.wav")
@export var hurt_sound: AudioStream = preload("res://assets/audio/golem_hurt.wav")
@export var clank_sound: AudioStream = preload("res://assets/audio/impact_clank.wav")

var state: State = State.DORMANT
var phase: int = 1
## In this phase.
var hits: int = 0

## What's coming in this round. Once it's over without a hit, there's a new one.
var _order: Array[Attack] = [Attack.STUCK_CHOP]
## This blow follows right after the one before.
var _is_chained: bool = false
var _is_feint: bool = false
## Its next blow follows at once.
var _is_combo: bool = false
var _blow_tempo: float = 1.0
## Before its thrust it hops this many times more.
var _hops_left: int = 0
var _is_second_hop: bool = false
var _aim_lead: float = 0.0
var _stalk_time: float = 1.0
var _pause: float = 0.4
var _waves: Array[GolemWave] = []
var _mercy_left: float = 0.0
var _attack_index: int = 0
var _is_tossing: bool = false
var _calls: Array[WardenWorlds.Attack] = [WardenWorlds.Attack.ICE_AND_GEARS, WardenWorlds.Attack.FIRE_AND_JUNGLE, WardenWorlds.Attack.EVERYTHING]
## Its rebirth as a scene, and how many of its moments have been.
var _is_whole_rebirth: bool = false
var _rebirth_step: int = 0
var _yaw_before: float = 0.0
var _hop_yaw: float = 0.0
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
## Where it hops or darts from, and to.
var _dash_from := Vector3.ZERO
var _dash_to := Vector3.ZERO
## Its legs don't push the ball around while it's in the air or darts.
var _are_legs_solid: bool = true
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
var _is_view_high: bool = false
var _high_view_left: float = 0.0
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
	for i: int in WAVES:
		var wave := GolemWave.new()
		wave.set_colors(Color(0.26, 0.05, 0.5), Color(0.6, 0.16, 0.92), Color(0.93, 0.42, 1.0), Color(1.0, 0.88, 1.0))
		add_child(wave)
		_waves.append(wave)
	_body.aura.set_shape(aura_radius, AURA_TAIL, WardenBody.BLADE_LENGTH + AURA_NOSE)
	var nose: float = WardenBody.REACH + AURA_NOSE
	_body.great_aura.set_shape(great_aura_radius * (nose - GREAT_AURA_TAIL) / nose, GREAT_AURA_TAIL, nose)
	_body.great_aura.position.y = GREAT_AURA_HEIGHT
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
	_sphere.hit.connect(func(away: Vector3) -> void: _hit_ball(away, 1.0, _sphere.is_hit_heavy()))
	_sphere.storm.grazed.connect(grazed.emit)
	_sphere.tipped.connect(_on_sphere_tipped)
	_sphere.clashed.connect(_on_sphere_clashed)
	_sphere.shoved.connect(_on_sphere_shoved)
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
	return _order[mini(_attack_index, _order.size() - 1)]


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
	var from: Vector3 = _get_strike_start()
	return [to_global(from + _get_strike_front() * 1.5), to_global(from + _get_strike_front() * WardenBody.REACH)]


## Seconds until the next change.
func get_time_left() -> float:
	return maxf(_get_duration() - _time, 0.0)


## It has stopped following the ball: now it's time to dodge.
func is_committed() -> bool:
	return state in [State.WARNING, State.STRIKING]


## How far a place is from where the attack goes; less than 0 = it would be hit there.
func get_distance_to_strike(place: Vector3) -> float:
	var at: Vector3 = to_local(place) * Vector3(1.0, 0.0, 1.0)
	if get_attack() == Attack.THRUST:
		var start: Vector3 = _get_flat(_get_strike_start())
		var front: Vector3 = _get_strike_front()
		var along: float = (at - start).dot(front)
		var beyond: float = along - (_get_dash_end() - start).dot(front)
		var aside: float = absf((at - start).dot(front.cross(Vector3.UP))) - _get_thrust_half_width(maxf(beyond, 0.0))
		return maxf(aside, maxf(-AURA_BACK - along, beyond - WardenBody.REACH - AURA_NOSE))
	var from: Vector3 = _get_flat(_body.position) + _get_front() * 1.5
	var to: Vector3 = _body.position + _get_front() * WardenBody.REACH
	return Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) - chop_half_width


## The shockwaves that are still on their way.
func get_waves() -> Array[GolemWave]:
	return _waves.filter(func(wave: GolemWave) -> bool: return not wave.is_over)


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
	_run_waves(delta)
	_run_aura(delta)
	_worlds.advance(delta, not ball.freeze and _is_player_in_control())
	_focus_camera(delta)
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
			var is_thrust: bool = get_attack() == Attack.THRUST
			if is_thrust:
				_hop(share * hop_aim_share)
			if _is_feint and share >= 0.7:
				_is_feint = false
				_order[_attack_index] = Attack.THRUST
				_enter(State.AIMING)
			# In one go with the blow before, it may have to turn all the way around.
			elif share >= 1.0 and (is_thrust or not _is_chained or _is_facing_ball() or _time > _get_duration() * 1.7):
				_enter(State.WARNING)
		State.WARNING:
			if get_attack() == Attack.THRUST:
				_hop(lerpf(hop_aim_share, 1.0, share))
			if share >= 1.0 and get_attack() == Attack.THRUST and _hops_left > 0:
				_hops_left -= 1
				_is_second_hop = true
				_body.set_danger(false)
				_strike_floor(_body.position, 0.12)
				_enter(State.AIMING)
			elif share >= 1.0:
				_enter(State.STRIKING)
		State.STRIKING:
			if get_attack() == Attack.THRUST:
				_body.position = _dash_from.lerp(_dash_to, sin(share * PI * 0.5))
				_check_thrust()
			if share >= 1.0:
				if get_attack() != Attack.THRUST:
					_chop()
				_enter(State.STUCK)
		State.STUCK:
			_while_stuck(share)
		State.RECOVERING:
			if share >= 1.0 and phase > 1:
				_enter(State.WAITING)
			elif share >= 1.0:
				_go_on()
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
			return _stalk_time
		State.AIMING:
			return _get_hop_time() * hop_aim_share if get_attack() == Attack.THRUST else aim_time / _get_tempo()
		State.WARNING:
			return _get_hop_time() * (1.0 - hop_aim_share) if get_attack() == Attack.THRUST else chop_commit_time / _get_tempo()
		State.STRIKING:
			return (thrust_time if get_attack() == Attack.THRUST else chop_time) / _get_tempo()
		State.STUCK:
			if get_attack() == Attack.STUCK_CHOP:
				return stuck_times[round_index]
			return _pause
		State.RECOVERING:
			return 0.7 / _get_tempo()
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
			_choose_aim()
			if get_attack() == Attack.THRUST:
				_dash_from = _get_flat(_body.position)
				_yaw_before = _yaw
				var back: Vector3 = -_get_way_to_ball().normalized().rotated(Vector3.UP, deg_to_rad(randf_range(-hop_spread, hop_spread)))
				_dash_to = _dash_from + back * _get_way_to_edge(_dash_from, back, thrust_radii.x)
				if _is_second_hop:
					# It is at the edge already: along it, to either side.
					_dash_to = _dash_from.rotated(Vector3.UP, deg_to_rad(randf_range(45.0, 75.0)) * ([-1.0, 1.0].pick_random() as float))
				_hold(WardenPose.coiled(), _get_hop_time() * 0.95, Ease.WINDUP, WardenPose.heaving())
			else:
				_hold(WardenPose.raised(), (aim_time + chop_commit_time) / _get_tempo(), Ease.WINDUP, WardenPose.hewing())
			_play(_impact, swing_sound, 0.45)
		State.WARNING:
			_body.set_danger(true)
			_play(_voice, warn_sound, 1.3 if get_attack() == Attack.THRUST else 1.7)
		State.STRIKING:
			_has_struck = false
			_play(_impact, swing_sound, 0.6)
			if get_attack() == Attack.THRUST:
				# It's down, and off it goes.
				_dash_from = _get_flat(_body.position)
				_dash_to = _get_dash_end()
				_dip_velocity = -3.0
				_play(_steps, step_sound, 0.7)
				_shake(0.2, 0.3)
				_dust.position = _dash_from + Vector3.UP * 0.2
				_dust.restart()
				_hold(WardenPose.thrusting(), THRUST_STRETCH, Ease.SWING)
			else:
				_hold(WardenPose.chopped(), _get_duration(), Ease.SWING, WardenPose.hewing())
		State.STUCK:
			_is_chained = false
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

func _get_tempo() -> float:
	return tempos[mini(hits, ROUNDS - 1)] * _blow_tempo if phase == 1 else 1.0


## It only gets half as much faster as the rest, or nobody could get out of the way.
func _get_hop_time() -> float:
	return hop_time / lerpf(1.0, _get_tempo(), 0.5)


## Nobody knows which blows are coming, nor how many, only that the last one gets stuck. It's
## never the same one three times in a row.
func _plan_round() -> void:
	var counts: Vector2i = BLOW_COUNTS[mini(hits, ROUNDS - 1)]
	_order.clear()
	for i: int in randi_range(counts.x, counts.y):
		var blow: Attack = [Attack.CHOP, Attack.THRUST].pick_random()
		if i > 1 and _order[i - 1] == blow and _order[i - 2] == blow:
			blow = Attack.THRUST if blow == Attack.CHOP else Attack.CHOP
		_order.append(blow)
	_order.append(Attack.STUCK_CHOP)
	_attack_index = 0
	_choose_times()


## On to its next blow.
func _go_on() -> void:
	_attack_index += 1
	if _attack_index >= _order.size():
		_plan_round()
	else:
		_choose_times()


func _choose_times() -> void:
	var round_index: int = mini(hits, ROUNDS - 1)
	_stalk_time = stalk_times[round_index] * randf_range(0.35, 1.15)
	_is_combo = randf() < combo_chances[round_index]
	_blow_tempo = randf_range(1.0 - tempo_spread, 1.0 + tempo_spread)
	_hops_left = int(get_attack() == Attack.THRUST and randf() < second_hop_chances[round_index])
	_is_second_hop = false
	_pause = combo_pause * randf_range(0.7, 1.6) / _get_tempo()


func _choose_aim() -> void:
	var round_index: int = mini(hits, ROUNDS - 1)
	_is_feint = get_attack() == Attack.CHOP and randf() < feint_chances[round_index]
	# A dart goes so far that even a little of it is a lot.
	_aim_lead = randf_range(0.0, aim_leads[round_index]) * (0.3 if get_attack() == Attack.THRUST else 1.0)


## Without a step in between.
func _can_go_on_at_once() -> bool:
	return phase == 1 and get_attack() != Attack.STUCK_CHOP and _is_ball_ready() and _is_combo


## Back across the hall, turning in the air to where the ball is. `share`: 0.5 = as high as it gets.
func _hop(share: float) -> void:
	_body.position = _dash_from.lerp(_dash_to, smoothstep(0.0, 1.0, share)) + Vector3.UP * hop_height * 4.0 * share * (1.0 - share)
	if state == State.AIMING:
		# From where it will land.
		var to_ball: Vector3 = _get_flat(_body.position) + _get_way_to_target() - _dash_to
		_hop_yaw = atan2(to_ball.x, to_ball.z)
	_yaw = lerp_angle(_yaw_before, _hop_yaw, smoothstep(0.0, HOP_TURN_SHARE, share))


## Out from a blow. Its nearest gap is on the side the ball is rolling toward, as long as
## there's room, away from the Warden and its sword.
func _send_wave(from: Vector3) -> void:
	var wave: GolemWave = _waves[0]
	for other: GolemWave in _waves:
		if other.is_over:
			wave = other
			break
	var round_index: int = mini(hits, ROUNDS - 1)
	wave.position = _get_flat(from)
	wave.speed = wave_speeds[round_index]
	wave.gap_width = wave_gaps[round_index]
	wave.swell_time = wave_swell_time
	wave.demanded_speed = wave_demanded_speed
	wave.height = 1.1
	var target: Vector3 = _get_flat(to_local(ball.global_position)) - wave.position
	var velocity: Vector3 = _get_flat(global_basis.inverse() * ball.linear_velocity).limit_length(6.0)
	var best_room: float = -INF
	var best_side: float = 1.0
	for side: float in [-1.0, 1.0]:
		var place: Vector3 = wave.position + Basis(Vector3.UP, wave.get_gap(target, side)) * Vector3.BACK * target.length()
		var room: float = minf(arena_radius - place.length() - 1.0, 2.0) + minf(place.distance_to(_get_flat(_body.position)) - 3.0, 2.0) \
				+ minf(get_distance_to_strike(to_global(place)), 1.5) \
				+ velocity.dot((place - wave.position - target).normalized()) * 0.5
		if room > best_room:
			best_room = room
			best_side = side
	wave.start(target, best_side, -wave.position, arena_radius - 0.4, arena_radius - 0.4)


## They hit a ball on the floor, each one once.
func _run_waves(delta: float) -> void:
	_mercy_left = maxf(_mercy_left - delta, 0.0)
	for wave: GolemWave in _waves:
		wave.advance(delta)
		var at: Vector3 = wave.to_local(ball.global_position)
		if wave.has_hit or _mercy_left > 0.0 or not _can_hit_ball(ball.ball_radius + 0.6) or not wave.is_over_place(at, ball.ball_radius * 0.5):
			continue
		wave.has_hit = true
		_mercy_left = mercy_time
		_push_ball(global_basis.inverse() * Vector3.UP, wave_hop)
		ball.take_hit()
		grazed.emit(ball)


func _stop_waves() -> void:
	for wave: GolemWave in _waves:
		wave.stop()


## How far it is from a place to this far from the middle of the hall. Along the floor.
func _get_way_to_edge(from: Vector3, way: Vector3, radius: float) -> float:
	var along: float = from.dot(way)
	return maxf(sqrt(maxf(along * along - from.length_squared() + radius * radius, 0.0)) - along, 0.0)


## Where it stands when it strikes: in a hop that's where it will land.
func _get_strike_start() -> Vector3:
	return _dash_to if _is_hopping() else _body.position


func _get_strike_front() -> Vector3:
	return Basis(Vector3.UP, _hop_yaw) * Vector3.BACK if _is_hopping() else _get_front()


func _is_hopping() -> bool:
	return get_attack() == Attack.THRUST and state in [State.AIMING, State.WARNING]


## Where a thrust would take it, or takes it.
func _get_dash_end() -> Vector3:
	if state == State.STRIKING and _time > 0.0:
		return _dash_to
	var at: Vector3 = _get_flat(_get_strike_start())
	# Never only a small step, if it cuts a corner.
	var front: Vector3 = _get_strike_front()
	var far: float = minf(_get_way_to_edge(at, front, thrust_radii.x), 9.5)
	return at + front * maxf(_get_way_to_edge(at, front, thrust_radii.y), far)


func _is_facing_ball() -> bool:
	var to_ball: Vector3 = _get_way_to_target() if state == State.AIMING else _get_way_to_ball()
	return to_ball.length() < WardenBody.REACH - 1.0 and absf(angle_difference(_yaw, atan2(to_ball.x, to_ball.z))) < deg_to_rad(15.0)


## It comes down here and now.
func _chop() -> void:
	_strike_floor(_body.position + _get_front() * (WardenBody.REACH - 2.0), 0.28)
	_send_wave((_body.position + _get_front() * (WardenBody.REACH - 4.0)).limit_length(arena_radius - 3.0))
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


## The ball's middle this close to the line of a thrust is a hit, this far in front of its
## body: it's a cone. The ball has to be a bit inside it, so that nobody is hit by what only
## looks close. `reach`: where its tip is.
func _get_thrust_half_width(along: float, reach: float = WardenBody.REACH + AURA_NOSE) -> float:
	return great_aura_radius * clampf(1.0 - along / reach, 0.0, 1.0) + ball.ball_radius - 0.2


## It flares up once it's committed, and is all there before it darts.
func _run_aura(delta: float) -> void:
	var is_on: bool = phase == 1 and state in [State.WARNING, State.STRIKING] and get_attack() == Attack.THRUST
	_body.great_aura.strength = _body.aura.strength
	var stretch: float = GREAT_AURA_SHORT
	if state == State.STRIKING:
		stretch = lerpf(GREAT_AURA_SHORT, 1.0, clampf(_time / THRUST_STRETCH, 0.0, 1.0))
	elif state != State.WARNING:
		stretch = _body.great_aura.scale.z
	_body.great_aura.scale = Vector3(1.0, GREAT_AURA_TALLNESS, stretch)
	_body.aura.strength = move_toward(_body.aura.strength, 1.0 if is_on else 0.0, delta / (AURA_TIMES.x if is_on else AURA_TIMES.y))


## The sword goes ahead of it. Whoever is only in the way of its legs is pushed aside.
func _check_thrust() -> void:
	if not _can_hit_ball(3.0):
		return
	var at: Vector3 = _get_way_to_ball()
	var side: Vector3 = _get_front().cross(Vector3.UP)
	var along: float = at.dot(_get_front())
	var across: float = at.dot(side)
	var out: Vector3 = side * (1.0 if across >= 0.0 else -1.0)
	# Until its arm is stretched out.
	var reach: float = lerpf(GREAT_AURA_SHORT, 1.0, clampf(_time / THRUST_STRETCH, 0.0, 1.0)) * (WardenBody.REACH + AURA_NOSE)
	if not _has_struck and along > -AURA_BACK and along < reach and absf(across) < _get_thrust_half_width(maxf(along, 0.0), reach):
		_hit_ball(out, thrust_push)
	elif absf(along) < 2.0 and absf(across) < BODY_HALF_WIDTH:
		_push_ball(out, push_speed)


func _can_hit_ball(most_height: float) -> bool:
	return not ball.freeze and _is_player_in_control() and to_local(ball.global_position).y < most_height


## `away`: seen from the hall.
func _hit_ball(away: Vector3, strength: float = 1.0, is_heavy: bool = true) -> void:
	_has_struck = true
	_mercy_left = mercy_time
	_push_ball(away, push_speed * strength * ball.knockback)
	away = global_basis * away
	ball.take_cut(ball.global_position - away * ball.ball_radius, away, push_speed)
	if is_heavy:
		struck.emit(ball)
	else:
		grazed.emit(ball)


## At least this fast. `away`: seen from the hall.
func _push_ball(away: Vector3, speed: float) -> void:
	away = global_basis * away
	var missing_speed: float = speed - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)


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
	if share >= 1.0 and _can_go_on_at_once():
		_go_on()
		_is_chained = true
		_let_go_of_floor()
		_enter(State.AIMING)
	elif share >= 1.0:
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
	# The last one stays: all of it at once.
	var first: WardenWorlds.Attack = _calls[randi_range(0, 1)]
	_calls.erase(first)
	_calls.push_front(first)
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
	_are_legs_solid = not on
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
			# The last two at once.
			for i: int in [trophy, 3] if trophy == 2 else [trophy]:
				if i < trophies.size() and trophies[i] != null:
					_fx.draw_from(trophies[i].global_position + Vector3.UP * 2.0, STREAM_COLORS[i])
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
	# It may have rolled there on its own, away from the ball.
	var is_near: bool = _sphere.place.distance_to(to_local(ball.global_position)) < WardenSphere.RADIUS + 2.0
	_suffer(-toward, ram_kick if is_near else Vector2.ZERO)
	if hits >= ROUNDS:
		_enter(State.FALLING)


## By a dash like its own. Costs neither of them anything.
func _on_sphere_clashed(place: Vector3, away: Vector3) -> void:
	var dash := CharacterHandling.find_power(ball) as ChargePower
	if dash != null:
		dash.clash(to_global(place))
	ball.linear_velocity = global_basis * away * clash_kick.x + Vector3.UP * clash_kick.y
	# Or its spin would carry it much further once it's down again.
	ball.angular_velocity = Vector3.ZERO
	_fx.send_ring(to_global(_get_flat(place)))
	_chips.position = place
	_chips.restart()
	_play(_impact, clash_sound)
	_grunt()
	_shake(0.7, 0.7)


func _on_sphere_shoved(toward: Vector3) -> void:
	_dust.position = _get_flat(_sphere.place) - toward * WardenSphere.RADIUS + Vector3.UP * 0.6
	_dust.restart()
	_play(_impact, hurt_sound, 1.2)
	_shake(0.3, 0.4)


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
	var is_off_balance: bool = _sphere.move in [WardenSphere.Move.WOBBLING, WardenSphere.Move.TIPPING, WardenSphere.Move.GONE, WardenSphere.Move.STUNNED]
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
## `kick`: for the ball; zero = it isn't there.
func _suffer(out: Vector3, kick: Vector2) -> void:
	_show_pips()
	var away: Vector3 = global_basis * out
	if not kick.is_zero_approx():
		ball.linear_velocity = away * kick.x + Vector3.UP * kick.y
		ball.impacted.emit(ball.global_position - away * ball.ball_radius, away, 14.0)
	_play(_impact, hurt_sound)
	_grunt()
	_shake(0.35, 0.6)
	hurt.emit(hits)
	_dip_velocity = -4.5


func _take_hit(leg: int, out: Vector3) -> void:
	hits += 1
	_plan_round()
	_stop_waves()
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


## The same to where the ball will be.
func _get_way_to_target() -> Vector3:
	var lead: Vector3 = (global_basis.inverse() * ball.linear_velocity * _aim_lead).limit_length(3.0)
	return _get_flat((to_local(ball.global_position) + lead).limit_length(arena_radius) - _body.position)


## Along the floor, seen from the hall.
func _get_way_to_ball() -> Vector3:
	return (to_local(ball.global_position) - _body.position) * Vector3(1.0, 0.0, 1.0)


func _move(delta: float) -> void:
	var wanted_turn: float = 0.0
	var wanted_velocity := Vector3.ZERO
	if state in [State.STALKING, State.AIMING, State.WAITING, State.CASTING] and _is_ball_ready():
		var to_ball: Vector3 = _get_way_to_target() if state == State.AIMING else _get_way_to_ball()
		if to_ball.length() > 0.5:
			# Less and less, the further it is into its wind-up.
			var most: float = deg_to_rad(turn_speed)
			if state == State.AIMING and get_attack() == Attack.THRUST:
				# In the air (see _hop()).
				most = 0.0
			elif state == State.AIMING and _is_chained:
				most = deg_to_rad(combo_turn_speed) * (1.0 - 0.85 * clampf(_time / _get_duration(), 0.0, 1.0))
			elif state == State.AIMING:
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
			return Mood.DIZZY if _sphere.move in [WardenSphere.Move.BOUNCING, WardenSphere.Move.STUNNED] else Mood.FURIOUS
		State.DEFEATED:
			return Mood.PANICKING
	return Mood.ANGRY


## From its hop on.
func _is_dashing() -> bool:
	return phase == 1 and state in [State.AIMING, State.WARNING, State.STRIKING] and get_attack() == Attack.THRUST


## They go along with its body instead of taking steps.
func are_feet_loose() -> bool:
	return LOOSE_FEET.has(state) or _is_dashing()


## Its feet stay where they are while its body moves on, until one is too far behind:
## then it takes a step to where the body will be.
func _place_feet(pose: WardenPose, delta: float) -> void:
	var body := Transform3D(Basis(Vector3.UP, _yaw), _body.position)
	var is_loose: bool = are_feet_loose()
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
	var duration: float = STEP_TIMES.z if state == State.STRIKING or (state == State.AIMING and _is_chained) else lerpf(STEP_TIMES.y, STEP_TIMES.x, _gait)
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
	if not are_feet_loose():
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
	if _is_in_sphere:
		return
	for leg: int in 2:
		_legs[leg].position = _body.get_foot(leg) + Vector3.UP * (_body.position.y + 2.0)
	_gap.position = (_legs[0].position + _legs[1].position) * 0.5
	_firm_up_legs()
	# Once the ball is out of the way.
	if state == State.SPENT and _time > 0.6:
		_place_blade(_get_way_to_ball().distance_to(_get_flat(_body.basis * (_body.sword.transform * Vector3(0.0, 0.0, 5.5)))) > 1.6)
	elif state == State.STUCK and get_attack() != Attack.THRUST:
		_place_blade(get_distance_to_strike(ball.global_position) > BLADE_HALF_WIDTH + ball.ball_radius + 0.05 - chop_half_width)


## Solid again after a hop or a dash as soon as the ball is clear of them.
func _firm_up_legs() -> void:
	var is_dashing: bool = _is_dashing()
	if is_dashing == not _are_legs_solid:
		return
	if not is_dashing:
		for shape: CollisionShape3D in _legs + [_gap] as Array[CollisionShape3D]:
			var out: Vector3 = _get_flat(to_local(ball.global_position) - shape.position)
			if out.length() < LEG_RADIUS + ball.ball_radius + 0.08 and _can_hit_ball(4.5):
				_push_ball(_get_way_to_ball().normalized(), 5.0)
				return
	_are_legs_solid = not is_dashing
	for shape: CollisionShape3D in _legs + [_gap] as Array[CollisionShape3D]:
		shape.disabled = is_dashing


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
	_stop_waves()
	_plan_round()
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
	_stop_waves()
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
		_plan_round()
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


## On the Warden, also while it falls. From higher up for as long as many small things fly
## around, so that the gaps between them can be seen.
func _focus_camera(delta: float) -> void:
	if _level == null or _level.camera_rig == null:
		return
	var wants_focus: bool = _is_ball_shut_in or state == State.FALLING
	_high_view_left = high_view_linger if _is_hall_full() else maxf(_high_view_left - delta, 0.0)
	var is_high: bool = wants_focus and _high_view_left > 0.0
	if wants_focus == _is_focused and is_high == _is_view_high:
		return
	_is_focused = wants_focus
	_is_view_high = is_high
	_level.camera_rig.focus_on(_body if wants_focus else null, is_high, high_view)


## Of things to dodge: while it calls the worlds, and while its Sphere throws them around.
func _is_hall_full() -> bool:
	if state == State.CASTING:
		return true
	return state == State.DUEL and (_sphere.move == WardenSphere.Move.STORMING or _sphere.storm.get_count() > 0)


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
