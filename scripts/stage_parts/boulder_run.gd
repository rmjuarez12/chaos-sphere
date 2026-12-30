@tool
class_name BoulderRun
extends Node3D
## Big round boulders that come rolling down a ramp, always at the same rhythm
## and speed, and drop over the edge at the other end. Whoever is in front of one
## is hit, which costs HP (Level.fire_damage), and tossed over the rail and out of the
## stage, without a way back. Nothing to land on may lie on that side. From the side
## or behind they are just solid. Wait next to the ramp until one has passed.
## Origin: middle of the floor at the top, where they come out (see StoneMouth).
## They roll toward -Z: over flat floor, down the ramp, and over flat floor again.
## The floors themselves aren't part of it.

signal struck(ball: Ball)

## Seen along the way they roll.
enum FlingSide { LEFT = -1, RIGHT = 1 }

@export_group("Way")
## Flat floor before the ramp.
@export_range(0.0, 50.0, 0.1, "suffix:m") var top_length: float = 9.0
## Distance along the incline.
@export_range(1.0, 100.0, 0.1, "suffix:m") var ramp_length: float = 30.0
@export_range(0.0, 45.0, 0.5, "suffix:°") var ramp_degrees: float = 12.0
## Flat floor after the ramp. They fall off the end of it.
@export_range(0.0, 50.0, 0.1, "suffix:m") var foot_length: float = 9.0

@export_group("Boulders")
@export_range(0.5, 6.0, 0.05, "suffix:m") var radius: float = 1.9
@export_range(1.0, 30.0, 0.1, "suffix:m/s") var speed: float = 7.0
## Time from one boulder to the next.
@export_range(1.0, 30.0, 0.1, "suffix:s") var interval: float = 5.5
## How far along it is at the start. The first ones are on their way already.
@export_range(0.0, 30.0, 0.1, "suffix:s") var start_time: float = 0.0
@export var boulder_material: Material = preload("res://materials/stages/boulder.tres")

@export_group("Hit")
## Where to whoever is in front is tossed. Has to be a side with a drop.
@export var fling_side: FlingSide = FlingSide.LEFT
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var fling_up_speed: float = 22.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var fling_speed: float = 22.0
## Along with the boulder, too, clear of the opening it came from.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var fling_along_speed: float = 4.0

@export_group("Sound")
## Loops on each boulder. Swap for any AudioStream, or clear it for none.
@export var roll_sound: AudioStream = preload("res://assets/audio/boulder_roll.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var roll_volume_db: float = -10.0
@export var hit_sound: AudioStream = preload("res://assets/audio/bumper.wav")

## Boulders start this far behind the opening, out of sight.
const HIDDEN: float = 2.5
const FALL_TIME: float = 1.6
const GRAVITY: float = 24.0
## So long after a hit they pass through the ball, which is on its way over them.
const PASS_TIME: float = 0.7
## First up, over the rail, and then to the side for so long that nothing brings the
## ball back.
const LIFT_TIME: float = 0.05
const TOSS_TIME: float = 2.6
## At first nothing else is in its way either: not the rail, nor the opening above it.
const CLEAR_TIME: float = 0.25
const GROUP := &"boulder_runs"

var _time: float = 0.0
var _boulders: Array[AnimatableBody3D] = []
var _pass_time_left: float = 0.0
var _hit_player: AudioStreamPlayer3D
var _ball: Ball
## The one on its way out of the stage.
var _tossed: Ball
var _toss_time: float = 0.0


func _ready() -> void:
	set_physics_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	add_to_group(GROUP)
	_time = start_time
	var count: int = ceili((_way_length() / speed + FALL_TIME) / interval)
	for i: int in count:
		_boulders.append(_create_boulder())
	_hit_player = AudioStreamPlayer3D.new()
	_hit_player.stream = hit_sound
	_hit_player.bus = &"Sounds"
	add_child(_hit_player)
	_place_boulders()


## Time until the next boulder passes a place this far from the opening, seen
## from above.
func get_time_to_pass(distance: float) -> float:
	return fposmod((distance + HIDDEN) / speed - _time, interval)


## How long ago the last one passed there.
func get_time_since_pass(distance: float) -> float:
	return interval - get_time_to_pass(distance)


func _physics_process(delta: float) -> void:
	_time += delta
	_place_boulders()
	_pass_time_left -= delta
	if _pass_time_left <= 0.0 and _ball != null:
		_let_pass(_ball, false)
		_ball = null
	_toss(delta)
	for boulder: AnimatableBody3D in _boulders:
		var feeler: Area3D = boulder.get_child(2)
		for body: Node3D in feeler.get_overlapping_bodies():
			if body is Ball and _ball == null and _is_in_front(boulder, body):
				_hit(body as Ball)


func _is_in_front(boulder: Node3D, ball: Node3D) -> bool:
	if boulder.position.z < -_way_length() + HIDDEN:
		return false  # it's falling already
	var way: Vector3 = to_local(ball.global_position) - boulder.position
	return -way.z > way.length() * 0.35


func _hit(ball: Ball) -> void:
	_ball = ball
	_pass_time_left = PASS_TIME
	_let_pass(ball, true)
	ball.linear_velocity = Vector3.UP * fling_up_speed
	ball.collision_mask &= ~StagePiece.STAGE_LAYER
	_tossed = ball
	_toss_time = 0.0
	if not ball.teleported.is_connected(_end_toss):
		ball.teleported.connect(_end_toss, CONNECT_ONE_SHOT)
	var power: CharacterPower = CharacterHandling.find_power(ball)
	if power != null:
		power.is_lost = true
	ball.take_hit()
	_hit_player.global_position = ball.global_position
	if hit_sound != null:
		_hit_player.play()
	struck.emit(ball)


## Neither these boulders nor those next to them stop the ball in the air.
func _let_pass(ball: Ball, passes: bool) -> void:
	for run: Node in get_tree().get_nodes_in_group(GROUP):
		for boulder: AnimatableBody3D in (run as BoulderRun)._boulders:
			if passes:
				boulder.add_collision_exception_with(ball)
			else:
				boulder.remove_collision_exception_with(ball)


## Steering doesn't help: it keeps its speed to the side.
func _toss(delta: float) -> void:
	if _tossed == null:
		return
	_toss_time += delta
	if _toss_time > CLEAR_TIME:
		_tossed.collision_mask |= StagePiece.STAGE_LAYER
	if _tossed.freeze or _toss_time > TOSS_TIME:
		_end_toss()
	elif _toss_time > LIFT_TIME:
		var away: Vector3 = global_basis.x.normalized() * fling_side * fling_speed - global_basis.z.normalized() * fling_along_speed
		_tossed.linear_velocity = Vector3(away.x, _tossed.linear_velocity.y, away.z)


func _end_toss() -> void:
	if _tossed != null:
		_tossed.collision_mask |= StagePiece.STAGE_LAYER
	_tossed = null


func _way_length() -> float:
	return HIDDEN + top_length + ramp_length * cos(deg_to_rad(ramp_degrees)) + foot_length


func _place_boulders() -> void:
	for i: int in _boulders.size():
		var since: float = fposmod(_time - i * interval, _boulders.size() * interval)
		var boulder: AnimatableBody3D = _boulders[i]
		var is_there: bool = since < _way_length() / speed + FALL_TIME
		boulder.visible = is_there
		boulder.position = _place_at(since) if is_there else Vector3(0.0, -200.0, 0.0)
		(boulder.get_child(1) as Node3D).rotation.x = -since * speed / radius
		var player: AudioStreamPlayer3D = boulder.get_child(3)
		if is_there and not player.playing and roll_sound != null:
			player.play()
		elif not is_there:
			player.stop()


## Middle of a boulder so long after it set off.
func _place_at(since: float) -> Vector3:
	var along: float = speed * since - HIDDEN
	var incline: float = deg_to_rad(ramp_degrees)
	var on_ramp: float = radius / cos(incline) - (along - top_length) * tan(incline)
	var bottom: float = -ramp_length * sin(incline) + radius
	var up: float = maxf(minf(radius, on_ramp), bottom)
	var falling: float = maxf(0.0, since - _way_length() / speed)
	return Vector3(0.0, up - 0.5 * GRAVITY * falling * falling, -along)


func _create_boulder() -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.collision_layer = StagePiece.STAGE_LAYER
	body.collision_mask = 0
	body.add_to_group(&"camera_ignore")
	body.add_to_group(&"crash_ignore")
	var ball_shape := SphereShape3D.new()
	ball_shape.radius = radius
	var solid := CollisionShape3D.new()
	solid.shape = ball_shape
	body.add_child(solid)
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 28
	sphere.rings = 14
	sphere.material = boulder_material
	var look := MeshInstance3D.new()
	look.mesh = sphere
	body.add_child(look)
	var feeler := Area3D.new()
	feeler.collision_layer = 0
	feeler.collision_mask = 1  # the ball
	feeler.monitorable = false
	var reach := SphereShape3D.new()
	reach.radius = radius + 0.15
	var feeler_shape := CollisionShape3D.new()
	feeler_shape.shape = reach
	feeler.add_child(feeler_shape)
	body.add_child(feeler)
	var player := AudioStreamPlayer3D.new()
	player.stream = roll_sound
	player.volume_db = roll_volume_db
	player.unit_size = 7.0
	player.max_distance = 32.0
	player.bus = &"Sounds"
	body.add_child(player)
	add_child(body)
	return body
