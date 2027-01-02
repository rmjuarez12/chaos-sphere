class_name WardenStorm
extends Node3D
## What the Warden's Sphere throws around as it spins, before it charges: many small shots
## in patterns with gaps to slip through. Each round has its own, never the same one twice in
## a row (PLANS):
##   Round 1: a spiral of cogwheels that turns the other way somewhere in the middle, or
##     rings of embers.
##   Round 2: rings of embers or such a spiral, and fans of ice toward the ball, while the
##     Sphere rolls around.
##   Round 3: two spirals against each other, or one and fans of ice, and rings of embers.
## Shots fly low: a character that can fly gets over them.
## Origin: the middle of the hall, on its floor.

signal grazed(ball: Ball)

enum Stream { SPIRAL, COUNTER_SPIRAL, RING, FAN }

## What each round can be like: [what, when the first one, time between them, how many], in
## seconds.
const PLANS: Array[Array] = [
	[
		[[Stream.SPIRAL, 0.5, 0.27, 24]],
		[[Stream.RING, 0.5, 1.15, 6]],
	],
	[
		[[Stream.RING, 0.5, 1.4, 5], [Stream.FAN, 1.2, 1.4, 4]],
		[[Stream.SPIRAL, 0.5, 0.32, 20], [Stream.FAN, 1.6, 1.9, 3]],
	],
	[
		[[Stream.SPIRAL, 0.5, 0.34, 21], [Stream.COUNTER_SPIRAL, 0.67, 0.34, 21], [Stream.RING, 2.4, 2.4, 2]],
		[[Stream.RING, 0.5, 1.9, 4], [Stream.SPIRAL, 1.0, 0.34, 20], [Stream.FAN, 1.5, 1.9, 3]],
	],
]
## From the middle of the Sphere.
const START: float = 1.9

## How fast everything comes, each time a bit different: 2 = twice as fast.
@export var paces := Vector2(1.1, 1.35)
@export var spiral_arms: Array[int] = [3, 3, 2]
## Between two shots of an arm.
@export_range(0.0, 90.0, 0.5, "suffix:°") var spiral_step: float = 13.0
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var spiral_speed: float = 5.3
@export_range(3, 40, 1) var ring_size: int = 10
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var ring_speed: float = 4.7
@export_range(1, 15, 1) var fan_size: int = 3
@export_range(0.0, 90.0, 1.0, "suffix:°") var fan_step: float = 20.0
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var fan_speed: float = 6.0
## What a dash throws around: the least and the most.
@export var shed_speeds := Vector2(2.6, 5.5)
@export var shed_reaches := Vector2(6.0, 14.0)
@export_range(0.0, 90.0, 1.0, "suffix:°") var shed_spread: float = 50.0
@export_range(0.0, 20.0, 0.1, "suffix:m") var least_distance: float = 3.6
## No other hit for this long after one.
@export_range(0.0, 5.0, 0.05, "suffix:s") var mercy_time: float = 1.1
## Further out than this a hit doesn't push the ball toward the edge.
@export_range(0.0, 50.0, 0.1, "suffix:m") var safe_radius: float = 10.0

var is_running: bool = false

var _plan: Array = []
var _which: int = 0
var _time: float = 0.0
var _pace: float = 1.0
var _sent: Array[int] = []
var _turn: float = 0.0
var _spiral_turn: float = 0.0
var _spiral_way: float = 1.0
## When a spiral turns the other way (share of it).
var _spiral_turns_at: float = 0.5
var _mercy_left: float = 0.0
var _shots := WardenShots.new()


func _ready() -> void:
	_shots.safe_radius = safe_radius
	_shots.hit.connect(func(ball: Ball) -> void:
		spare()
		grazed.emit(ball))
	add_child(_shots)


func start(which: int, ball_at: Vector3) -> void:
	_which = which
	_plan = PLANS[which].filter(func(plan: Array) -> bool: return plan != _plan).pick_random()
	_spiral_way = [-1.0, 1.0].pick_random()
	_spiral_turns_at = randf_range(0.35, 0.65)
	_time = 0.0
	_sent.assign(_plan.map(func(_entry: Array) -> int: return 0))
	_turn = atan2(ball_at.x, ball_at.z)
	_spiral_turn = 0.0
	_pace = randf_range(paces.x, paces.y)
	is_running = true


func stop() -> void:
	is_running = false
	_shots.clear()
	_mercy_left = 0.0


## The ball has just been hit by something else.
func spare() -> void:
	_mercy_left = mercy_time


## Around where something heavy has come down.
func splash(place: Vector3) -> void:
	_shots.shoot_ring(WardenShots.Kind.EMBER, place, START, ring_size, randf() * TAU, ring_speed)


## Something off the track of a dash, whatever it is. Not right next to the ball: nobody could
## get out of its way.
func shed(place: Vector3, way: Vector3, ball_at: Vector3) -> void:
	var from: Vector3 = place + way * START
	if from.distance_to(ball_at * Vector3(1.0, 0.0, 1.0)) < least_distance:
		return
	way = way.rotated(Vector3.UP, deg_to_rad(randf_range(-shed_spread, shed_spread)))
	_shots.shoot(_pick_kind(), from, way * randf_range(shed_speeds.x, shed_speeds.y), randf_range(shed_reaches.x, shed_reaches.y))


## Back into the hall, from where a dash has ended.
func burst(place: Vector3, way: Vector3, count: int, ball_at: Vector3) -> void:
	for i: int in count:
		var out: Vector3 = way.rotated(Vector3.UP, PI * ((i + randf_range(0.2, 0.8)) / count - 0.5))
		var from: Vector3 = place + out * START
		if from.distance_to(ball_at * Vector3(1.0, 0.0, 1.0)) >= least_distance:
			_shots.shoot(_pick_kind(), from, out * randf_range(shed_speeds.x, shed_speeds.y) * 1.2, 16.0)


func _pick_kind() -> WardenShots.Kind:
	return [WardenShots.Kind.EMBER, WardenShots.Kind.COG, WardenShots.Kind.SHARD].pick_random()


## Less than 0 = a ball there would be hit `ahead` seconds from now.
func get_distance(place: Vector3, ahead: float = 0.0) -> float:
	return _shots.get_distance(place, ahead)


func get_count() -> int:
	return _shots.get_count()


## `middle`: of the Sphere, on the floor.
func advance(delta: float, ball: Ball, ball_at: Vector3, middle: Vector3, can_hit: bool) -> void:
	_mercy_left = maxf(_mercy_left - delta, 0.0)
	_shots.advance(delta, ball, can_hit and _mercy_left <= 0.0)
	if not is_running:
		return
	_time += delta * _pace
	var is_done: bool = true
	for i: int in _plan.size():
		var entry: Array = _plan[i]
		if _sent[i] < entry[3] and _time >= float(entry[1]) + float(entry[2]) * _sent[i]:
			_send(entry[0] as Stream, _sent[i], entry[3], ball_at, middle)
			_sent[i] += 1
		is_done = is_done and _sent[i] >= entry[3]
	if is_done:
		is_running = false


func _send(what: Stream, number: int, count: int, ball_at: Vector3, middle: Vector3) -> void:
	match what:
		Stream.SPIRAL:
			# It only turns back by itself; against another one it goes on.
			var is_alone: bool = not _plan.any(func(entry: Array) -> bool: return entry[0] == Stream.COUNTER_SPIRAL)
			var way: float = -1.0 if is_alone and number >= count * _spiral_turns_at else 1.0
			_spiral_turn += deg_to_rad(spiral_step) * way * _spiral_way
			_shots.shoot_ring(WardenShots.Kind.COG, middle, START, spiral_arms[_which], _turn + _spiral_turn, spiral_speed)
		Stream.COUNTER_SPIRAL:
			_shots.shoot_ring(WardenShots.Kind.SHARD, middle, START, spiral_arms[_which], _turn - deg_to_rad(spiral_step) * number * _spiral_way, spiral_speed)
		Stream.RING:
			# Every other one goes through the gaps of the one before.
			_shots.shoot_ring(WardenShots.Kind.EMBER, middle, START, ring_size, _turn + PI / ring_size * (number % 2), ring_speed)
		Stream.FAN:
			var to_ball: Vector3 = (ball_at - middle) * Vector3(1.0, 0.0, 1.0)
			for i: int in fan_size:
				var way: Vector3 = to_ball.normalized().rotated(Vector3.UP, deg_to_rad(fan_step) * (i - (fan_size - 1) * 0.5))
				_shots.shoot(WardenShots.Kind.SHARD, middle + way * START, way * fan_speed)
