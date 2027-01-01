class_name TreeSerpent
extends Node3D
## Boss: the giant serpent, in the round hollow of a tree. It hides behind the walls
## and strikes from the holes in them. Each round ends with a lunge that leaves its
## fangs stuck in the floor: ram its head at speed then, three times. Each hit cracks
## the tree.
##   Round 1: twice it shoots right across, into another hole, then the lunge that gets
##     stuck.
##   Round 2: it goes across the middle and its body stays there as a wall, while its tail
##     comes out on the ball's side and slams down three times.
##   Round 3: in a rage, faster, and there are eyes in several holes, but only one pair is
##     its own. It spits venom that stays on the floor, then goes across twice.
## Nothing shows on the floor where it will strike, except for its venom. Its body tells: head or tail follow
## the ball, then pull back and hold still for a moment. From then on it's committed,
## and the ball has to get out of the way. After a fall it keeps its hits and
## starts its round over; once the last HP are lost the fight starts over.
## Its curse disables the character's power for as long as the ball is shut in with it.
## Origin: the middle of the arena, on its floor. The entrance is toward local +Z.

## It hits the ball (hook for damage).
signal struck(ball: Ball)
signal woke
## The ball is back in the arena after a fall, and it goes on.
signal resumed
## It has come in and reared up.
signal has_entered
## Its head was rammed; `hits` so far.
signal hurt(hits: int)
## The ball touched its stuck head, but too gently.
signal tickled
signal defeated
## The stage starts over: it's gone again.
signal went_dormant
## The ball has come into the arena: there's no way back until it falls or wins.
signal ball_shut_in
signal ball_let_out

enum State { DORMANT, ENTERING, DIVING, HIDING, WATCHING, WARNING, STRIKING, CROSSING, SPITTING, STUCK, RETREATING,
	TAIL_RISING, TAIL_AIMING, TAIL_SLAMMING, TAIL_DOWN, TAIL_LEAVING, HURT, DYING, DEFEATED }
## CROSS: into another hole. WALL: the same, but its body stays until the slams are over.
enum Attack { STUCK_LUNGE, CROSS, WALL, SLAMS, SPIT }

const RINGS: int = 56
## Of the holes, from the entrance around.
const HOLE_DEGREES: Array[float] = [48.0, 88.0, 128.0, -128.0, -88.0, -48.0]
const HOLE_HEIGHT: float = 2.6
const HOLE_RADIUS: float = 1.9
const GIRTH: float = 1.15
const TAIL_GIRTH: float = 0.95
## How low its head is while it's stuck.
const STUCK_HEIGHT: float = 0.95
const HEAD_RADIUS: float = 1.2
## How far it comes out of its hole to look for the ball, and how far it pulls back then.
const PEEK: float = 8.0
const PULLED_BACK: float = 5.0
## The ball is within its bite this far in front of where its nose comes down.
const REACH_OF_BITE: float = 0.8
## How far from straight ahead its tail can turn, and how long it gets.
const TAIL_TURN: float = 65.0
const TAIL_LENGTH: float = 21.0
## How steeply the end of its tail rises while it aims, and just before the slam.
const TAIL_ANGLE: float = 58.0
const TAIL_ANGLE_TENSE: float = 84.0
## How far its way across the middle bends toward the ball, when its body stays.
const WALL_BEND: float = 3.0
const ENTRANCE_DEPTH: float = 2.4
const DARK: Material = preload("res://materials/stages/temple_dark.tres")
const BARK: Material = preload("res://materials/stages/log_bark.tres")

@export var ball: Ball

@export_group("Arena")
## Up to the walls.
@export_range(5.0, 50.0, 0.1, "suffix:m") var arena_radius: float = 13.2
@export_range(5.0, 100.0, 0.5, "suffix:m") var arena_height: float = 29.0

@export_group("Rhythm")
@export_range(0.5, 20.0, 0.1, "suffix:s") var enter_time: float = 4.4
@export_range(0.1, 10.0, 0.1, "suffix:s") var hide_time: float = 0.9
## Within a round its attacks come right after each other.
@export_range(0.05, 10.0, 0.05, "suffix:s") var quick_hide_time: float = 0.3
## Its eyes are in the hole, before its head comes out. In each round.
@export var watch_times: Array[float] = [0.9, 0.8, 1.1]
## The same for the further attacks of a round.
@export var quick_watch_times: Array[float] = [0.6, 0.6, 0.75]
## Its head comes out and follows the ball.
@export_range(0.1, 5.0, 0.05, "suffix:s") var peek_time: float = 0.65
## Its head is pulled back and still, right before the lunge, in each round: the time to
## get out of the way.
@export var lunge_hold_times: Array[float] = [1.1, 1.05, 1.05]
## In each round.
@export var strike_speeds: Array[float] = [44.0, 44.0, 50.0]
## How long its fangs stay stuck, in each round.
@export var stuck_times: Array[float] = [4.0, 3.5, 3.0]
@export_range(0.1, 10.0, 0.1, "suffix:s") var hurt_time: float = 1.7
@export_range(0.1, 10.0, 0.1, "suffix:s") var dying_time: float = 3.6

@export_group("Lunge")
## The ball's middle this close to the middle of its way is a hit.
@export_range(0.5, 5.0, 0.05, "suffix:m") var strike_half_width: float = 1.7
## Sideways, out of its way (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 7.5

@export_group("Tail")
## Slams in a row.
@export_range(1, 10, 1) var slam_count: int = 3
@export_range(0.1, 5.0, 0.05, "suffix:s") var tail_rise_time: float = 0.8
## It follows the ball...
@export_range(0.1, 5.0, 0.05, "suffix:s") var tail_aim_time: float = 0.7
## ...and is still, right before the slam: the time to get out of the way.
@export_range(0.1, 5.0, 0.05, "suffix:s") var tail_hold_time: float = 1.0
@export_range(0.05, 2.0, 0.01, "suffix:s") var slam_time: float = 0.24
## It lies on the floor for this long.
@export_range(0.1, 5.0, 0.05, "suffix:s") var tail_down_time: float = 0.45
## The ball's middle this close to the middle of the tail is a hit.
@export_range(0.5, 5.0, 0.05, "suffix:m") var slam_half_width: float = 1.5

@export_group("Venom")
@export_range(1, 10, 1) var spit_count: int = 4
@export_range(0.05, 2.0, 0.01, "suffix:s") var spit_gap: float = 0.2
## Its head is pulled back and still, before it spits.
@export_range(0.05, 5.0, 0.05, "suffix:s") var spit_hold_time: float = 0.4
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var venom_push_speed: float = 5.0
## After any hit, nothing else hurts the ball for this long.
@export_range(0.0, 5.0, 0.05, "suffix:s") var mercy_time: float = 1.0

@export_group("Ram")
## The ball has to be at least this fast.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var ram_speed: float = 4.0
## The ball bounces off: back and up.
@export var ram_kick := Vector2(7.0, 6.0)

@export_group("Sound")
## Swap for any AudioStream, or clear it for none.
@export var hiss_sound: AudioStream = preload("res://assets/audio/serpent_hiss.wav")
@export var bite_sound: AudioStream = preload("res://assets/audio/serpent_bite.wav")
@export var hurt_sound: AudioStream = preload("res://assets/audio/golem_hurt.wav")
@export var crack_sound: AudioStream = preload("res://assets/audio/golem_slam.wav")
@export var tail_sound: AudioStream = preload("res://assets/audio/log_swing.wav")
@export var spit_sound: AudioStream = preload("res://assets/audio/plant_snap.wav")
@export var tickle_sound: AudioStream = preload("res://assets/audio/impact_clank.wav")

var state: State = State.DORMANT
var hits: int = 0

## Each round's attacks. If its head isn't rammed, they start over.
var _rounds: Array[Array] = [
	[Attack.CROSS, Attack.CROSS, Attack.STUCK_LUNGE],
	[Attack.WALL, Attack.SLAMS, Attack.STUCK_LUNGE],
	[Attack.SPIT, Attack.CROSS, Attack.CROSS, Attack.STUCK_LUNGE],
]
var _attack_index: int = 0
var _time: float = 0.0
## The hole it strikes from, and where its nose comes down.
var _hole: int = 0
var _target := Vector3.ZERO
## The hole its head goes into, on its way across.
var _far_hole: int = 0
## Where its venom will come down, and how much of it has been spat.
var _spit_places: Array[Vector3] = []
var _spat: int = 0
var _mercy_left: float = 0.0
## Holes with eyes that aren't its own.
var _decoys: Array[int] = []
var _front: float = 0.0
var _has_struck: bool = false
## How far it was out when it began to pull back.
var _retreat_from: float = 0.0
var _was_too_gentle: bool = false
## From here on the attack goes where it's aimed, whatever the ball does.
var _is_committed: bool = false
var _slams_done: int = 0
## Where the tail goes, on the floor, and how much of it is out.
var _tail_way := Vector3.FORWARD
var _tail_length: float = 0.0
var _is_ball_shut_in: bool = false
## The last HP were lost: the next try is a new fight.
var _is_fight_lost: bool = false
var _ball_velocity := Vector3.ZERO
var _random := RandomNumberGenerator.new()
var _level: Level
var _entry := Curve3D.new()
## Where on that way it rears up.
var _rear_at: float = 0.0
## See _get_recoil().
var _recoil := Vector2.ZERO
var _eyes: Array[Node3D] = []
var _decoy_eyes: Array[Node3D] = []
var _solid_shapes: Array[CollisionShape3D] = []
var _head_shape: CollisionShape3D
var _cracks: Array[Node3D] = []

@onready var _tube: SerpentTube = $Tube
@onready var _head: SerpentHead = $Head
@onready var _crossing: SerpentCrossing = $Crossing
@onready var _venom: SerpentVenom = $Venom
@onready var _solid: AnimatableBody3D = $Solid
@onready var _splinters: GPUParticles3D = $Splinters
@onready var _light: OmniLight3D = $Light
@onready var _voice: AudioStreamPlayer3D = $Head/Voice
@onready var _impact: AudioStreamPlayer3D = $Splinters/Impact
@onready var _bar: CanvasLayer = $BossBar
@onready var _pips: StatPips = $BossBar/Pips


func _ready() -> void:
	assert(ball != null, "TreeSerpent: 'ball' is not assigned.")
	_level = Level.find_around(self)
	_build()
	ball.teleported.connect(_on_ball_teleported)
	if _level != null:
		_level.game_over.connect(func() -> void: _is_fight_lost = true)
	_go_dormant()


## What it's going to do, or doing, in this part of the round.
func get_attack() -> Attack:
	return _rounds[mini(hits, _rounds.size() - 1)][_attack_index] as Attack


## Its fangs are stuck: now is the time.
func is_open_to_attack() -> bool:
	return state == State.STUCK and get_attack() == Attack.STUCK_LUNGE


## Seconds until the next change.
func get_time_left() -> float:
	return maxf(_get_duration() - _time, 0.0)


func get_head_position() -> Vector3:
	return _head.global_position


## Where it strikes from and to, on the floor.
func get_strike_line() -> PackedVector3Array:
	return [to_global(_hole_floor()), to_global(_target)]


## It has stopped following the ball: now it's time to dodge.
func is_committed() -> bool:
	return _is_committed


## How far a place is from where the attack goes; less than 0 = it would be hit there.
func get_distance_to_strike(place: Vector3) -> float:
	var at: Vector3 = to_local(place) * Vector3(1.0, 0.0, 1.0)
	if _is_tail_out():
		var from: Vector3 = _hole_floor()
		return Geometry3D.get_closest_point_to_segment(at, from, from + _tail_way * _tail_length).distance_to(at) - slam_half_width
	match get_attack():
		Attack.CROSS, Attack.WALL:
			return _crossing.get_distance(at) - strike_half_width
		Attack.SPIT:
			var nearest: float = INF
			for spit_place: Vector3 in _spit_places:
				nearest = minf(nearest, spit_place.distance_to(at) - _venom.radius - ball.ball_radius * 0.5)
			return nearest
	return Geometry3D.get_closest_point_to_segment(at, _hole_floor(), _target).distance_to(at) - strike_half_width


## The same for its venom, where it is or is about to come down.
func get_distance_to_venom(place: Vector3) -> float:
	return _venom.get_distance(to_local(place)) - ball.ball_radius * 0.5


## Its body lies across the arena. Which side of it a place is on then: 1 or -1, or else 0.
func get_side_of_wall(place: Vector3) -> float:
	return _crossing.get_side(to_local(place)) if _crossing.state == SerpentCrossing.State.LYING else 0.0


## An opening scene can skip the rest of its entrance.
func finish_entrance() -> void:
	if state == State.ENTERING:
		_time = _get_duration()
		_advance_state()


func wake() -> void:
	if state != State.DORMANT:
		return
	_enter(State.ENTERING)
	woke.emit()


func _process(_delta: float) -> void:
	_crossing.show_ball(ball)


func _physics_process(delta: float) -> void:
	_time += delta
	_mercy_left = maxf(_mercy_left - delta, 0.0)
	_watch_ball()
	_advance_state()
	_crossing.advance(delta, to_local(ball.global_position), ball.ball_radius)
	_venom.advance(delta)
	_check_venom()
	_place_look()
	_ball_velocity = ball.linear_velocity


func _advance_state() -> void:
	var share: float = clampf(_time / _get_duration(), 0.0, 1.0)
	match state:
		State.DORMANT:
			if _is_ball_ready():
				wake()
		State.ENTERING:
			_front = _rear_at * (1.0 - pow(1.0 - minf(share / 0.72, 1.0), 1.7))
			if share >= 0.72 and not _has_struck:
				_has_struck = true
				_play(_voice, hiss_sound)
				_bar.show()
			if share >= 1.0:
				_front = _rear_at
				_bar.show()
				_enter(State.DIVING)
				has_entered.emit()
		State.DIVING:
			_front = lerpf(_rear_at, _entry.get_baked_length() + 42.0, share * share)
			if share >= 1.0:
				_enter(State.HIDING)
		State.HIDING:
			if share >= 1.0 and _is_ball_ready():
				_choose_attack()
		State.WATCHING:
			if share >= 1.0:
				_enter(State.WARNING)
		State.WARNING:
			_peek()
			if share >= 1.0:
				match get_attack():
					Attack.CROSS, Attack.WALL:
						_enter(State.CROSSING)
					Attack.SPIT:
						_enter(State.SPITTING)
					_:
						_enter(State.STRIKING)
		State.STRIKING:
			_front = lerpf(PULLED_BACK, _strike_length(), share)
			_check_strike()
			if share >= 1.0:
				_land()
				_enter(State.STUCK)
		State.CROSSING:
			_front = lerpf(PULLED_BACK, _crossing.get_way_length(), share)
			_crossing.come(_front, lerpf(HOLE_HEIGHT, 0.0, share * 4.0))
			_check_strike()
			if share >= 1.0:
				_arrive()
		State.SPITTING:
			_front = PULLED_BACK + 2.2 * smoothstep(0.0, 0.12, _time)
			while _spat < _spit_places.size() and _time >= _spat * spit_gap + 0.06:
				_venom.spit(_head.position - _head.basis.z * 1.5, _spit_places[_spat])
				_play(_voice, spit_sound, 0.8 + 0.08 * _spat)
				_spat += 1
			if share >= 1.0:
				_enter(State.RETREATING)
		State.STUCK:
			_while_stuck(share)
		State.RETREATING:
			_front = _retreat_from * (1.0 - share * share)
			if share >= 1.0:
				_next_attack()
		State.TAIL_RISING:
			if share >= 1.0:
				_enter(State.TAIL_AIMING)
		State.TAIL_AIMING:
			if _time < tail_aim_time:
				_aim_tail()
			elif not _is_committed:
				_is_committed = true
				_play(_voice, hiss_sound, 1.3)
			if share >= 1.0:
				_enter(State.TAIL_SLAMMING)
		State.TAIL_SLAMMING:
			if share >= 1.0:
				_slam()
				_enter(State.TAIL_DOWN)
		State.TAIL_DOWN:
			if _solid_shapes[0].disabled and not _is_ball_in_body():
				_set_solid(true)
			if share >= 1.0:
				_enter(State.TAIL_RISING if _slams_done < slam_count else State.TAIL_LEAVING)
		State.TAIL_LEAVING:
			if share >= 1.0:
				_next_attack()
		State.HURT:
			_front = (_strike_length() - 4.0 * smoothstep(0.0, 0.2, share)) * (1.0 - smoothstep(0.5, 1.0, share))
			if share >= 1.0:
				_enter(State.HIDING)
				if hits == _rounds.size() - 1:
					# Now it's really angry.
					_play(_voice, hiss_sound, 0.75)
					_shake(0.3, 0.9)
		State.DYING:
			_front = (_strike_length() - 4.5 * smoothstep(0.0, 0.14, share)) * (1.0 - smoothstep(0.62, 1.0, share))
			# Its head drops to the floor.
			if share >= 0.5 and not _has_struck:
				_has_struck = true
				_land(_head.position)
			if share >= 1.0:
				_bar.hide()
				_enter(State.DEFEATED)
				defeated.emit()


func _get_duration() -> float:
	var round_index: int = mini(hits, _rounds.size() - 1)
	match state:
		State.ENTERING:
			return enter_time
		State.DIVING:
			return 1.6
		State.HIDING:
			return hide_time if _attack_index == 0 else quick_hide_time
		State.WATCHING:
			return (watch_times if _attack_index == 0 else quick_watch_times)[round_index]
		State.WARNING:
			return peek_time + (spit_hold_time if get_attack() == Attack.SPIT else lunge_hold_times[round_index])
		State.STRIKING:
			return maxf(_strike_length() - PULLED_BACK, 1.0) / strike_speeds[round_index]
		State.CROSSING:
			return (_crossing.get_way_length() - PULLED_BACK) / strike_speeds[round_index]
		State.SPITTING:
			return spit_count * spit_gap + 0.3
		State.STUCK:
			return stuck_times[round_index]
		State.RETREATING:
			return 0.7
		State.TAIL_RISING:
			return tail_rise_time
		State.TAIL_AIMING:
			return tail_aim_time + tail_hold_time
		State.TAIL_SLAMMING:
			return slam_time
		State.TAIL_DOWN:
			return tail_down_time
		State.TAIL_LEAVING:
			return 0.7
		State.HURT:
			return hurt_time
		State.DYING:
			return dying_time
	return 1.0


func _enter(to: State) -> void:
	state = to
	_time = 0.0
	match state:
		State.ENTERING:
			_has_struck = false
		State.HIDING:
			_front = 0.0
			_calm_down()
		State.WATCHING:
			_choose_hole()
			_show_eyes(true)
		State.WARNING:
			_is_committed = false
			_aim()
			_show_eyes(false)
		State.STRIKING:
			_has_struck = false
		State.CROSSING:
			_has_struck = false
			_play(_impact, tail_sound, 0.85)
		State.SPITTING:
			_spat = 0
		State.STUCK:
			# There has to be room for a run-up.
			_venom.dry()
			_is_committed = false
			_was_too_gentle = false
		State.RETREATING:
			_is_committed = false
			_retreat_from = _front
			_set_solid(false)
		State.TAIL_RISING:
			_set_solid(false)
			if _slams_done == 0:
				_choose_hole()
				_tail_way = -_hole_floor().normalized()
				_tail_length = 12.0
				_aim_tail(1.0)
				_play(_voice, hiss_sound, 0.85)
		State.TAIL_AIMING:
			_is_committed = false
		State.TAIL_SLAMMING:
			_play(_impact, tail_sound, 1.2)
		State.TAIL_DOWN:
			_is_committed = false
			_slams_done += 1
		State.TAIL_LEAVING:
			_set_solid(false)
			_crossing.leave()
		State.HURT:
			_set_solid(false)
			_play(_voice, hurt_sound)
		State.DYING:
			_has_struck = false
			_set_solid(false)
			_play(_voice, hiss_sound, 0.7)


func _choose_attack() -> void:
	_slams_done = 0
	_enter(State.TAIL_RISING if get_attack() == Attack.SLAMS else State.WATCHING)


func _next_attack() -> void:
	_attack_index = (_attack_index + 1) % _rounds[mini(hits, _rounds.size() - 1)].size()
	_enter(State.HIDING)


## Its head is in the other hole; its body follows, or stays.
func _arrive() -> void:
	_crossing.arrive(get_attack() == Attack.WALL)
	_splinters.position = _hole_place(_far_hole) * 0.93
	_splinters.restart()
	_play(_impact, crack_sound, 1.3)
	_shake(0.2, 0.3)
	_next_attack()


# ---- Lunging

## One that isn't too close to the ball, and not the last one again.
func _choose_hole() -> void:
	var at: Vector3 = to_local(ball.global_position)
	var others: Array[int] = []
	for i: int in HOLE_DEGREES.size():
		if i != _hole and not (_crossing.is_there() and i == _far_hole):
			others.append(i)
	if _crossing.state == SerpentCrossing.State.LYING:
		# On the ball's side of its body.
		others = others.filter(func(i: int) -> bool: return _crossing.get_side(_hole_place(i)) == _crossing.get_side(at))
	var far: Array[int] = others.filter(func(i: int) -> bool: return (_hole_place(i) - at).length() > 9.0)
	if get_attack() == Attack.SLAMS:
		# From the others its tail can't get at the ball.
		var in_reach: Array[int] = far.filter(_is_in_reach_of_tail)
		if in_reach.is_empty():
			in_reach = others.filter(_is_in_reach_of_tail)
		if in_reach.is_empty() and not _crossing.is_there() and _is_in_reach_of_tail(_hole):
			in_reach.append(_hole)
		if not in_reach.is_empty():
			far = in_reach
	if far.is_empty():
		far = others
	# The player should see its eyes, so one in front of the camera if there is any.
	var seen: Array[int] = far.filter(_is_in_view)
	_hole = (far if seen.is_empty() else seen)[_random.randi_range(0, (far if seen.is_empty() else seen).size() - 1)]
	_decoys.clear()
	if hits == 2:
		var decoys: Array[int] = []
		for i: int in HOLE_DEGREES.size():
			if i != _hole:
				decoys.insert(_random.randi_range(0, decoys.size()), i)
		_decoys = decoys.filter(_is_in_view)
		_decoys.append_array(decoys.filter(func(i: int) -> bool: return not _is_in_view(i)))
		_decoys.resize(2)


func _is_in_reach_of_tail(hole: int) -> bool:
	var from: Vector3 = _hole_place(hole) * Vector3(1.0, 0.0, 1.0)
	var to_ball: Vector3 = to_local(ball.global_position) * Vector3(1.0, 0.0, 1.0) - from
	return (-from).angle_to(to_ball) < deg_to_rad(TAIL_TURN) and to_ball.length() < TAIL_LENGTH + 1.0


func _is_in_view(hole: int) -> bool:
	if _level == null or _level.camera_rig == null:
		return true
	var camera: Node3D = _level.camera_rig
	var way: Vector3 = (to_global(_hole_place(hole)) - ball.global_position) * Vector3(1.0, 0.0, 1.0)
	return (-camera.global_basis.z * Vector3(1.0, 0.0, 1.0)).angle_to(way) < deg_to_rad(50.0)


## Out of its hole, after the ball; then back, holding still.
func _peek() -> void:
	if _time < peek_time:
		_aim()
		_front = PEEK * smoothstep(0.0, 0.7, _time / peek_time)
		return
	if not _is_committed:
		_is_committed = true
		_play(_voice, hiss_sound, 1.25)
	_front = lerpf(PEEK, PULLED_BACK, smoothstep(0.0, 0.35, _time - peek_time))


## At the ball where it is now, and a bit beyond.
func _aim() -> void:
	var from: Vector3 = _hole_floor()
	var at: Vector3 = to_local(ball.global_position) * Vector3(1.0, 0.0, 1.0)
	match get_attack():
		Attack.CROSS, Attack.WALL:
			_aim_across(from, at)
			return
		Attack.SPIT:
			_aim_venom(at)
			return
	var way: Vector3 = (at - from).normalized() if at.distance_to(from) > 0.5 else -from.normalized()
	var reach: float = maxf(at.distance_to(from) + 2.5, 8.0)
	# There should be room all around its head to take a run-up. But it always gets at the
	# ball, or nobody would be in danger along the wall.
	var least: float = maxf(at.distance_to(from) - REACH_OF_BITE, 8.0)
	while reach > least and (from + way * reach).length() > arena_radius - 3.6:
		reach -= 0.25
	_target = from + way * reach


## Past the ball and into the hole that is most nearly straight ahead then. If its body
## stays, across the middle: there has to be enough room on both sides.
func _aim_across(from: Vector3, at: Vector3) -> void:
	if get_attack() == Attack.WALL:
		_far_hole = (_hole + 3) % HOLE_DEGREES.size()
		_target = at.limit_length(WALL_BEND)
	else:
		_target = at.limit_length(arena_radius - 1.4)
		if _target.distance_to(from) < 8.0:
			_target = from + (_target - from).normalized() * 8.0
		var least: float = INF
		for i: int in HOLE_DEGREES.size():
			var onward: Vector3 = _hole_place(i) * Vector3(1.0, 0.0, 1.0) - _target
			if i == _hole or onward.length() < 5.0:
				continue
			var bend: float = (_target - from).angle_to(onward)
			if bend < least:
				least = bend
				_far_hole = i
	_crossing.aim(from, _target, _hole_place(_far_hole) * Vector3(1.0, 0.0, 1.0))


## One at the ball, the others around it.
func _aim_venom(at: Vector3) -> void:
	_target = at
	_spit_places = [at]
	# The same way around it all the time, or it would seem to change its mind.
	var turn: float = _hole * 1.3
	for i: int in spit_count - 1:
		var place: Vector3 = at + Vector3.BACK.rotated(Vector3.UP, turn + TAU * i / (spit_count - 1)) * 5.2
		_spit_places.append(place.limit_length(arena_radius - 1.5))


func _strike_length() -> float:
	return maxf(_hole_place(_hole).distance_to(_target + Vector3.UP * STUCK_HEIGHT), 1.0)


func _check_strike() -> void:
	if _has_struck or not _can_hit():
		return
	var at: Vector3 = to_local(ball.global_position)
	if state == State.CROSSING:
		if at.y < 4.0 and _crossing.get_closest_offset(at) < _front + 1.0 and get_distance_to_strike(ball.global_position) < 0.0:
			var offset: float = _crossing.get_closest_offset(at)
			var along: Vector3 = (_crossing.get_place(offset + 0.5) - _crossing.get_place(offset - 0.5)) * Vector3(1.0, 0.0, 1.0)
			_hit_ball(_way_out(along.normalized(), _crossing.get_closest(at)))
		return
	var way: Vector3 = (_target - _hole_floor()).normalized()
	if at.y > 4.0 or (at - _hole_floor()).dot(way) > _front + 1.0 or get_distance_to_strike(ball.global_position) >= 0.0:
		return
	_hit_ball(_way_out(way))


## Sideways, out of the way of an attack. `from`: any place on it.
func _way_out(way: Vector3, from: Vector3 = _hole_floor()) -> Vector3:
	var at: Vector3 = to_local(ball.global_position) * Vector3(1.0, 0.0, 1.0)
	var across: Vector3 = way.cross(Vector3.UP)
	var side: float = (at - from).dot(across)
	# In the middle: to where there's more floor.
	if absf(side) < 0.6:
		side = -at.dot(across) if absf(at.dot(across)) > 0.1 else 1.0
	return global_basis * across * signf(side)


func _can_hit() -> bool:
	return _mercy_left <= 0.0 and not ball.freeze and _is_player_in_control()


func _hit_ball(away: Vector3, speed: float = push_speed) -> void:
	_has_struck = true
	_mercy_left = mercy_time
	var missing_speed: float = speed * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	ball.take_cut(ball.global_position - away * ball.ball_radius, away, speed)
	struck.emit(ball)


## Out of a puddle, but not into the wall.
func _check_venom() -> void:
	if _venom.get_count() == 0 or not _can_hit() or state in [State.DYING, State.DEFEATED]:
		return
	var at: Vector3 = to_local(ball.global_position)
	var middle: Vector3 = _venom.get_pool_at(at, ball.ball_radius * 0.5)
	if middle == Vector3.INF:
		return
	var out: Vector3 = (at - middle) * Vector3(1.0, 0.0, 1.0)
	var inward: Vector3 = -at * Vector3(1.0, 0.0, 1.0) / arena_radius
	var has_struck: bool = _has_struck
	_hit_ball(global_basis * (out.normalized() + inward).normalized(), venom_push_speed)
	# That wasn't the attack it's busy with.
	_has_struck = has_struck


func _land(place: Vector3 = _target) -> void:
	_play(_impact, bite_sound)
	_splinters.position = place * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.2
	_splinters.restart()
	_shake(0.2, 0.4)


func _while_stuck(share: float) -> void:
	if _solid_shapes[0].disabled and not _is_ball_in_body():
		_set_solid(true)
	if _check_ram():
		return
	if share >= 1.0:
		_enter(State.RETREATING)


## True once it was rammed hard enough.
func _check_ram() -> bool:
	if ball.freeze or not _is_player_in_control():
		return false
	var at: Vector3 = to_local(ball.global_position)
	var axis: Vector3 = _head.basis.z
	var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(at, _head.position - axis * 1.1, _head.position + axis * 0.9)
	var gap: float = nearest.distance_to(at) - HEAD_RADIUS - ball.ball_radius
	if gap > 0.25:
		_was_too_gentle = _was_too_gentle and gap < 1.0
		return false
	var toward: Vector3 = global_basis * ((nearest - at) * Vector3(1.0, 0.0, 1.0)).normalized()
	# It may just have bounced off.
	var speed: float = maxf(ball.linear_velocity.dot(toward), _ball_velocity.dot(toward))
	if speed >= ram_speed:
		_take_hit(-toward)
		return true
	if speed > 1.0 and not _was_too_gentle:
		_was_too_gentle = true
		_play(_impact, tickle_sound)
		tickled.emit()
	return false


func _is_ball_in_body() -> bool:
	var at: Vector3 = to_local(ball.global_position)
	var gap: float = HEAD_RADIUS + ball.ball_radius + 0.1
	if not _is_tail_out() and _head.position.distance_to(at) < gap + 1.0:
		return true
	for i: int in 24:
		if _lying_point(i / 23.0).distance_to(at) < gap:
			return true
	return false


## Along the head's neck, or the tail on the floor; 0 = at the hole.
func _lying_point(share: float) -> Vector3:
	if _is_tail_out():
		var out: float = _tail_length * share
		return _hole_floor() + _tail_way * out + Vector3.UP * _tail_base(out)
	return _strike_point((_strike_length() - 2.4) * share)


func _set_solid(on: bool) -> void:
	if on:
		for i: int in _solid_shapes.size():
			var from: Vector3 = _lying_point(float(i) / _solid_shapes.size())
			var to: Vector3 = _lying_point(float(i + 1) / _solid_shapes.size())
			var capsule := _solid_shapes[i].shape as CapsuleShape3D
			capsule.radius = _tail_thickness(_tail_length * (i + 0.5) / _solid_shapes.size()) if _is_tail_out() else GIRTH * 0.95
			capsule.height = from.distance_to(to) + capsule.radius * 2.0
			_solid_shapes[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5)
		_head_shape.transform = _head.transform * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -0.1))
	for shape: CollisionShape3D in _solid_shapes:
		shape.disabled = not on
	_head_shape.disabled = not on or _is_tail_out()


# ---- The tail

func _is_tail_out() -> bool:
	return state in [State.TAIL_RISING, State.TAIL_AIMING, State.TAIL_SLAMMING, State.TAIL_DOWN, State.TAIL_LEAVING]


## Turns toward the ball, and reaches a bit beyond it.
func _aim_tail(turn_share: float = 0.2) -> void:
	var to_ball: Vector3 = to_local(ball.global_position) * Vector3(1.0, 0.0, 1.0) - _hole_floor()
	var inward: Vector3 = -_hole_floor().normalized()
	# Not along the wall.
	var turn: float = clampf(inward.signed_angle_to(to_ball, Vector3.UP), deg_to_rad(-TAIL_TURN), deg_to_rad(TAIL_TURN))
	_tail_way = _tail_way.slerp(inward.rotated(Vector3.UP, turn), turn_share).normalized()
	# Up to the wall on the other side.
	var room: float = 2.0 * arena_radius * _tail_way.dot(inward) - 0.6
	if _crossing.state == SerpentCrossing.State.LYING:
		# Or up to its own body.
		var clear: float = 6.0
		while clear < room and _crossing.get_distance(_hole_floor() + _tail_way * clear) > GIRTH + 0.8:
			clear += 0.25
		room = minf(room, clear)
	_tail_length = lerpf(_tail_length, minf(clampf(to_ball.length() + 5.0, 12.0, TAIL_LENGTH), room), turn_share)


func _slam() -> void:
	var reach: float = _tail_length * 0.6
	if get_distance_to_strike(ball.global_position) < 0.0 and to_local(ball.global_position).y < 3.0 \
			and _can_hit():
		_hit_ball(_way_out(_tail_way))
	_splinters.position = _hole_floor() + _tail_way * reach + Vector3.UP * 0.2
	_splinters.restart()
	_play(_impact, crack_sound, 1.15)
	_shake(0.25, 0.4)


## 1 = its end is raised to aim, 0 = it lies on the floor.
func _get_tail_lift() -> float:
	var share: float = clampf(_time / _get_duration(), 0.0, 1.0)
	match state:
		State.TAIL_RISING:
			return 1.0 if _slams_done == 0 else smoothstep(0.0, 1.0, share)
		State.TAIL_AIMING:
			return 1.0 + 0.16 * smoothstep(0.0, 0.25, _time - tail_aim_time)
		State.TAIL_SLAMMING:
			return 1.16 * (1.0 - share * share)
		State.TAIL_LEAVING:
			return 0.35 * smoothstep(0.0, 0.5, share)
	return 0.0


## Height of its middle while it lies on the floor: down from the hole first.
func _tail_base(along: float) -> float:
	return lerpf(HOLE_HEIGHT, _tail_thickness(along), smoothstep(0.0, 5.5, along))


func _tail_thickness(along: float) -> float:
	return TAIL_GIRTH * lerpf(0.3, 1.0, smoothstep(0.0, 6.0, _tail_length - along))


# ---- Getting hurt

func _take_hit(out: Vector3) -> void:
	hits += 1
	_attack_index = 0
	_pips.value = _rounds.size() - hits
	ball.linear_velocity = out * ram_kick.x + Vector3.UP * ram_kick.y
	ball.impacted.emit(ball.global_position - out * ball.ball_radius, out, 14.0)
	_play(_impact, crack_sound)
	# The last one goes right through the tree.
	_shake(0.4, 0.8 if hits < _rounds.size() else dying_time)
	_show_cracks()
	hurt.emit(hits)
	_venom.dry()
	_enter(State.HURT if hits < _rounds.size() else State.DYING)


func _show_cracks() -> void:
	for i: int in _cracks.size():
		_cracks[i].visible = i < hits
	_light.light_energy = 1.1 + 0.5 * hits
	# In its rage.
	_light.light_color = Color(1.0, 0.62, 0.5) if hits == _rounds.size() - 1 else Color(1.0, 0.88, 0.66)


# ---- Starting over

func _go_dormant() -> void:
	hits = 0
	_attack_index = 0
	_front = 0.0
	_bar.hide()
	_pips.value = _rounds.size()
	_show_cracks()
	_calm_down()
	_clear_arena()
	_enter(State.DORMANT)
	went_dormant.emit()


func _calm_down() -> void:
	_is_committed = false
	_show_eyes(false)
	_set_solid(false)


func _clear_arena() -> void:
	_mercy_left = 0.0
	_crossing.vanish()
	_venom.clear()


## Back at a checkpoint it waits for the ball; from the stage's start all begins
## anew, except in Time Attack, which has no checkpoints to come back to.
func _on_ball_teleported() -> void:
	_shut_in(false)
	var is_fight_lost: bool = _is_fight_lost
	_is_fight_lost = false
	_clear_arena()
	if state == State.DORMANT:
		return
	if _level != null and not _level.is_time_attack() and not _level.has_reached_checkpoint():
		_go_dormant()
	elif state == State.DYING:
		_time = _get_duration()
	elif state == State.DEFEATED:
		# Without checkpoints the ball has to come through here once more.
		if _level != null and _level.is_time_attack():
			ball_let_out.emit()
	else:
		if is_fight_lost:
			hits = 0
			_pips.value = _rounds.size()
			_show_cracks()
		_attack_index = 0
		_enter(State.HIDING)


func _is_ball_ready() -> bool:
	return _is_player_in_control() and _is_ball_shut_in and _get_ball_distance() < arena_radius


func _get_ball_distance() -> float:
	var at: Vector3 = to_local(ball.global_position)
	return Vector2(at.x, at.z).length()


## The way back closes behind the ball, and opens for one that got out anyway.
func _watch_ball() -> void:
	var height: float = to_local(ball.global_position).y
	var is_inside: bool = _get_ball_distance() < arena_radius - ENTRANCE_DEPTH and height > 0.0 and height < 12.0
	if state in [State.DYING, State.DEFEATED]:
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


func _shut_in(is_in: bool) -> void:
	if is_in == _is_ball_shut_in:
		return
	_is_ball_shut_in = is_in
	var power: CharacterPower = CharacterHandling.find_power(ball)
	if power != null and is_in:
		power.curse()
	elif power != null:
		power.lift_curse()
	(ball_shut_in if is_in else ball_let_out).emit()


func _is_player_in_control() -> bool:
	return _level == null or _level.state == Level.State.PLAYING


# ---- What it looks like

func _place_look() -> void:
	var is_tail: bool = _is_tail_out()
	var is_entering: bool = state in [State.ENTERING, State.DIVING]
	var is_out: bool = is_tail or is_entering or (state in [State.WARNING, State.STRIKING, State.CROSSING, State.SPITTING, State.STUCK, State.RETREATING, State.HURT, State.DYING] and _front > 0.05)
	_tube.visible = is_out and state != State.CROSSING
	_head.visible = is_out and not is_tail
	if not is_out:
		return
	if is_tail:
		_place_tail()
	elif is_entering:
		_place_body(_entry_point, _entry.get_baked_length())
		_head.mouth = _get_entry_rear()
		_head.mood = SerpentHead.Mood.ANGRY
	elif state == State.CROSSING:
		_place_crossing_head()
	else:
		_recoil = _get_recoil()
		_place_body(_strike_point, _strike_length())
		_pose_head()


## Along a way that begins at a distance of 0 and ends at `total`, both behind walls.
func _place_body(point_at: Callable, total: float) -> void:
	var middles := PackedVector3Array()
	var thicknesses := PackedFloat32Array()
	var distances := PackedFloat32Array()
	for ring: int in RINGS + 1:
		var share: float = float(ring) / RINGS
		var behind: float = 1.5 + 40.0 * (share * 0.6 + share * share * 0.4)
		var at: float = _front - behind
		middles.append(point_at.call(clampf(at, 0.0, total)))
		var neck: float = lerpf(0.62, 1.0, smoothstep(2.0, 9.0, behind))
		thicknesses.append(0.0 if at <= 0.0 or at >= total else GIRTH * neck * sqrt(1.0 - smoothstep(0.55, 1.0, share) * 0.99))
		distances.append(behind)
	_tube.set_rings(middles, thicknesses, distances)
	var middle: float = _front - 1.9
	_head.visible = middle > 0.0 and middle < total + 1.0
	var ahead: Vector3 = point_at.call(clampf(_front, 0.0, total)) - point_at.call(clampf(_front - 2.6, 0.0, total))
	_head.position = point_at.call(clampf(middle, 0.0, total))
	if ahead.length() > 0.01 and absf(ahead.normalized().y) < 0.99:
		_head.basis = Basis.looking_at(ahead)


func _place_crossing_head() -> void:
	var middle: float = _front - 1.9
	_head.visible = middle < _crossing.get_way_length() - SerpentCrossing.BEHIND_WALL + 0.6
	_head.position = _crossing.get_place(middle)
	_head.basis = Basis.looking_at(_crossing.get_place(_front) - _crossing.get_place(_front - 2.6))
	_head.jewel_size = 1.0
	_head.mouth = 1.0
	_head.mood = SerpentHead.Mood.EAGER


## From its hole down to the floor, winding a little.
func _strike_point(at: float) -> Vector3:
	var from: Vector3 = _hole_place(_hole)
	var length: float = _strike_length()
	var share: float = at / length
	var way: Vector3 = ((_target - from) * Vector3(1.0, 0.0, 1.0)).normalized()
	var place: Vector3 = (from * Vector3(1.0, 0.0, 1.0)).lerp(_target, share)
	place.y = lerpf(HOLE_HEIGHT, STUCK_HEIGHT, smoothstep(0.05, 0.55, share))
	place += way.cross(Vector3.UP) * sin(at / 8.0 * TAU) * 0.55 * sin(PI * share)
	# Its head and neck together, or they'd come apart.
	var bend: float = 1.0 - smoothstep(SerpentHead.SKULL_LENGTH, 11.0, _front - at)
	return place + (Vector3.UP * _recoil.y + way.cross(Vector3.UP) * _recoil.x) * bend


## How far its front is thrown sideways and up while it's hurt.
func _get_recoil() -> Vector2:
	var share: float = clampf(_time / _get_duration(), 0.0, 1.0)
	match state:
		State.WARNING:
			# Up a bit, to look down at the ball.
			return Vector2(sin(_time * 5.0) * 0.35 * (1.0 - smoothstep(0.0, 0.2, _time - peek_time)), 0.5 * smoothstep(0.0, 0.5, _time / peek_time))
		State.STRIKING:
			return Vector2(0.0, 0.5 * (1.0 - smoothstep(0.0, 0.4, share)))
		State.HURT:
			var up: float = smoothstep(0.0, 0.16, share) * (1.0 - smoothstep(0.4, 0.8, share))
			return Vector2(sin(_time * 10.0) * 1.2 * up, 1.5 * up)
		State.DYING:
			# Up, swaying, and down to the floor.
			var high: float = smoothstep(0.0, 0.12, share) * (1.0 - pow(clampf((share - 0.36) / 0.14, 0.0, 1.0), 2.0))
			return Vector2(sin(_time * 7.0) * 1.7 * high, 2.4 * high)
	return Vector2.ZERO


func _pose_head() -> void:
	var share: float = clampf(_time / _get_duration(), 0.0, 1.0)
	_head.jewel_size = 1.0
	_head.mood = _get_mood(share)
	match state:
		State.WARNING:
			# Its mouth opens as it pulls back.
			_head.mouth = lerpf(0.12, 1.0, smoothstep(0.0, 0.25, _time - peek_time))
			if _is_committed:
				_head.rotate_object_local(Vector3.BACK, sin(_time * 60.0) * 0.04)
		State.STRIKING:
			_head.mouth = 1.0
		State.SPITTING:
			_head.mouth = 0.75 + 0.25 * sin(_time / spit_gap * TAU)
		State.STUCK:
			_head.mouth = 0.35
			# Its nose in the floor; it tugs, more and more.
			_head.rotate_object_local(Vector3.RIGHT, -0.32)
			_head.rotate_object_local(Vector3.BACK, sin(_time * 17.0) * (0.05 + 0.1 * share))
			if is_open_to_attack():
				_head.jewel_size = 1.5 + 0.35 * sin(_time * 9.0)
		State.HURT:
			_head.mouth = 1.0 - smoothstep(0.4, 0.7, share)
			_head.jewel_size = 0.6
		State.DYING:
			_head.mouth = 1.0 - 0.85 * smoothstep(0.36, 0.5, share)
			_head.jewel_size = 0.6 * (1.0 - smoothstep(0.3, 0.5, share)) + 0.01
		_:
			_head.mouth = 0.2


func _get_mood(share: float) -> SerpentHead.Mood:
	match state:
		State.STRIKING, State.SPITTING:
			return SerpentHead.Mood.EAGER
		State.STUCK:
			# Seeing stars: now's the time to ram it.
			return SerpentHead.Mood.DIZZY if is_open_to_attack() else SerpentHead.Mood.ANGRY
		State.HURT:
			return SerpentHead.Mood.HURT if share < 0.75 else SerpentHead.Mood.ANGRY
		State.DYING:
			return SerpentHead.Mood.HURT if share < 0.36 else SerpentHead.Mood.DIZZY
	return SerpentHead.Mood.ANGRY


## Out of its hole and along the floor, not as far as the ball, with its end raised. It draws
## back before the slam, which throws it out to its full length.
func _place_tail() -> void:
	var share: float = clampf(_time / _get_duration(), 0.0, 1.0)
	var lift: float = _get_tail_lift()
	var tension: float = maxf(lift - 1.0, 0.0) / 0.16
	var length: float = lerpf(_tail_length, clampf(_tail_length - 6.0, 7.0, 14.0) - 2.0 * tension, minf(lift, 1.0))
	if state == State.TAIL_RISING and _slams_done == 0:
		length *= smoothstep(0.0, 1.0, share)
	elif state == State.TAIL_LEAVING:
		length *= 1.0 - share * share
	# It sways while it follows the ball, and quivers when it's about to come down.
	var sway: float = 0.13 * sin(_time * 6.0) if not _is_committed else 0.03 * sin(_time * 55.0)
	var middles := PackedVector3Array()
	var thicknesses := PackedFloat32Array()
	var distances := PackedFloat32Array()
	var out: float = 0.0
	var up: float = 0.0
	var step: float = length / RINGS
	for ring: int in RINGS + 1:
		var along: float = step * ring
		var raised: float = smoothstep(length - 6.5, length - 3.0, along)
		var angle: float = lerpf(TAIL_ANGLE, TAIL_ANGLE_TENSE, tension) * minf(lift, 1.0) * raised
		middles.append(_hole_floor() + _tail_way * out + Vector3.UP * (_tail_base(along) + up)
			+ _tail_way.cross(Vector3.UP) * sway * lift * along * raised)
		thicknesses.append(_tail_thickness(_tail_length - length + along) if length > 0.3 else 0.0)
		distances.append(length - along)
		out += cos(deg_to_rad(angle)) * step
		up += sin(deg_to_rad(angle)) * step
	# From its tip, as if that were the head: then the pattern has the right way up.
	middles.reverse()
	thicknesses.reverse()
	distances.reverse()
	_tube.set_rings(middles, thicknesses, distances)


## Down along the walls, then up in the middle. A fall in height, as it's a way.
func _entry_point(at: float) -> Vector3:
	# Around the corners of its way, not into them.
	var place := Vector3.ZERO
	for aside: float in [-2.4, -1.2, 0.0, 1.2, 2.4]:
		place += _entry.sample_baked(clampf(at + aside, 0.0, _entry.get_baked_length()), true) / 5.0
	var behind: float = _front - at
	return place + Vector3.UP * _get_entry_rear() * (4.8 * (1.0 - smoothstep(SerpentHead.SKULL_LENGTH, 10.5, behind)) - SerpentHead.get_dip(behind))


## 1 while it towers in the middle and hisses.
func _get_entry_rear() -> float:
	if state == State.DIVING:
		return 1.0 - smoothstep(0.0, 0.35, _time / _get_duration())
	return smoothstep(0.66, 0.8, _time / _get_duration())


func _show_eyes(on: bool) -> void:
	for i: int in _eyes.size():
		_eyes[i].visible = on and i == _hole
		# They go out as its head comes out.
		_decoy_eyes[i].visible = on and state == State.WATCHING and _decoys.has(i)


func _shake(distance: float, duration: float) -> void:
	if _level != null and _level.camera_rig != null:
		_level.camera_rig.shake(distance, duration)


func _play(player: AudioStreamPlayer3D, sound: AudioStream, pitch: float = 1.0) -> void:
	if sound != null and player.is_inside_tree():
		player.stream = sound
		player.pitch_scale = pitch
		player.play()


# ---- Building

func _hole_place(hole: int) -> Vector3:
	var turn: float = deg_to_rad(HOLE_DEGREES[hole])
	return Vector3(sin(turn) * (arena_radius + 0.3), HOLE_HEIGHT, cos(turn) * (arena_radius + 0.3))


func _hole_floor() -> Vector3:
	return _hole_place(_hole) * Vector3(1.0, 0.0, 1.0)


func _build() -> void:
	for i: int in HOLE_DEGREES.size():
		_add_hole(i)
	for i: int in 6:
		_solid_shapes.append(_add_capsule(GIRTH * 0.95, 4.0))
	_head_shape = _add_capsule(HEAD_RADIUS, 4.0)
	_build_entry()
	var random := RandomNumberGenerator.new()
	random.seed = 11
	for i: int in _rounds.size():
		var group := Node3D.new()
		add_child(group)
		_cracks.append(group)
		for j: int in 4:
			_add_crack(group, random, (j + 0.33 * i) * TAU / 4.0 + 0.35)


func _add_capsule(radius: float, height: float) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	shape.shape = capsule
	shape.disabled = true
	_solid.add_child(shape)
	return shape


func _add_hole(index: int) -> void:
	var hole := Node3D.new()
	var place: Vector3 = _hole_place(index)
	var inward: Vector3 = -(place * Vector3(1.0, 0.0, 1.0)).normalized()
	# Its -Z looks into the arena.
	hole.transform = Transform3D(Basis.looking_at(inward), place + inward * 0.5)
	add_child(hole)
	var rim := TorusMesh.new()
	rim.inner_radius = HOLE_RADIUS - 0.1
	rim.outer_radius = HOLE_RADIUS + 0.45
	rim.rings = 20
	rim.ring_segments = 8
	rim.material = BARK
	var dark := CylinderMesh.new()
	dark.top_radius = HOLE_RADIUS + 0.1
	dark.bottom_radius = HOLE_RADIUS + 0.1
	dark.height = 0.1
	dark.material = DARK
	for mesh: Mesh in [rim, dark]:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.rotation.x = PI * 0.5
		hole.add_child(instance)
	for is_decoy: bool in [false, true]:
		var eyes := Node3D.new()
		eyes.position.z = -0.3
		for side: float in [-1.0, 1.0]:
			_add_ball(eyes, Vector3(side * 0.62, 0.15, 0.0), Vector3(0.42, 0.36, 0.16), Color(0.55, 0.95, 0.5) if is_decoy else Color(1.0, 0.8, 0.15))
			# A round pupil gives the others away.
			_add_ball(eyes, Vector3(side * 0.62, 0.15, -0.13), Vector3(0.15, 0.15, 0.08) if is_decoy else Vector3(0.09, 0.33, 0.08), Color(0.05, 0.03, 0.05))
		hole.add_child(eyes)
		(_decoy_eyes if is_decoy else _eyes).append(eyes)


func _add_ball(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	sphere.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = sphere
	instance.position = at
	instance.scale = size
	parent.add_child(instance)


## In at the top, down along the walls, to the middle, and into a hole.
func _build_entry() -> void:
	_entry.bake_interval = 0.4
	var turns: int = 40
	for i: int in turns + 1:
		var share: float = float(i) / turns
		var turn: float = deg_to_rad(lerpf(-270.0, 175.0, share))
		var out: float = lerpf(arena_radius - 1.6, arena_radius - 4.0, smoothstep(0.7, 1.0, share))
		_entry.add_point(Vector3(sin(turn) * out, lerpf(arena_height + 2.0, GIRTH, pow(share, 0.85)), cos(turn) * out))
	# It came around at the back: across the middle, facing the entrance.
	_entry.add_point(Vector3(-2.2, GIRTH, -8.6))
	_entry.add_point(Vector3(-2.6, GIRTH, -6.4))
	_entry.add_point(Vector3(-1.4, GIRTH, -4.2))
	_entry.add_point(Vector3(-0.4, GIRTH, -2.0))
	_rear_at = _entry.get_baked_length()
	_entry.add_point(Vector3(1.0, GIRTH, 0.0))
	_entry.add_point(Vector3(3.6, GIRTH, 1.2))
	_entry.add_point(Vector3(7.5, 1.6, 1.0))
	_entry.add_point(_hole_place(1))


## A jagged crack in the wall that lets the light in, with a ray of it.
func _add_crack(group: Node3D, random: RandomNumberGenerator, turn: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rays := SurfaceTool.new()
	rays.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up: float = random.randf_range(5.5, 8.0)
	var steps: int = 9
	var last_left := Vector3.ZERO
	var last_right := Vector3.ZERO
	# The light falls in at a slant, and fades before it gets down to the holes.
	var slant: Vector3 = (Vector3(-sin(turn), 0.0, -cos(turn)) * 0.7 + Vector3.DOWN)
	for i: int in steps + 1:
		var share: float = float(i) / steps
		var half: float = (0.05 + 0.42 * sin(PI * share)) / arena_radius
		turn += (random.randf_range(0.05, 0.13) * (1.0 if i % 2 == 0 else -1.0)) if i > 0 else 0.0
		var left := Vector3(sin(turn - half), 0.0, cos(turn - half)) * (arena_radius - 0.12) + Vector3.UP * up
		var right := Vector3(sin(turn + half), 0.0, cos(turn + half)) * (arena_radius - 0.12) + Vector3.UP * up
		if i > 0:
			for point: Vector3 in [last_left, last_right, right, last_left, right, left]:
				surface.add_vertex(point)
			var ends: Array[Vector3] = [(last_left + last_right) * 0.5, (left + right) * 0.5]
			var faded: Array[Vector3] = [ends[0] + slant * maxf(ends[0].y - 5.0, 0.0), ends[1] + slant * maxf(ends[1].y - 5.0, 0.0)]
			for corner: Array in [[ends[0], 1.0], [ends[1], 1.0], [faded[1], 0.0], [ends[0], 1.0], [faded[1], 0.0], [faded[0], 0.0]]:
				rays.set_color(Color(1.0, 1.0, 1.0, corner[1]))
				rays.add_vertex(corner[0])
		last_left = left
		last_right = right
		up += random.randf_range(0.8, 1.9)
	for part: Array in [[surface, Color(1.0, 0.96, 0.74, 1.0)], [rays, Color(1.0, 0.93, 0.6, 0.2)]]:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.albedo_color = part[1]
		if (part[1] as Color).a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.vertex_color_use_as_albedo = true
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var instance := MeshInstance3D.new()
		instance.mesh = (part[0] as SurfaceTool).commit()
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(instance)
