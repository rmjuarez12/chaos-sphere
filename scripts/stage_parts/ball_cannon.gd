@tool
class_name BallCannon
extends FortressPiece
## Huge cannon to roll into: it swallows the ball, lifts its barrel, and shoots it to
## `landing`, always the same way. Its mouth is toward local +Z, level with the floor.
## Origin: the floor in front of the mouth.
## The camera stays outside and watches: its walls don't count while the ball is in it.

signal loaded(ball: Ball)
signal fired(ball: Ball)

enum State { READY, LOADING, AIMING, PAUSE }

const OUTER: float = 1.75
const INNER: float = 1.3
const LENGTH: float = 5.2
## The barrel turns around this place. Its lower side is sunk into the floor.
const PIVOT := Vector3(0.0, 1.32, -3.4)
const MUZZLE: float = 3.4
## How deep in the barrel the ball sits, seen from the pivot.
const SEAT: float = 0.4
## What the camera doesn't count as a wall (see CameraRig.wall_ignore_group).
const CAMERA_IGNORE: StringName = &"camera_ignore"

## Where the ball comes down, seen from the parent (the Stage).
@export var landing: Vector3 = Vector3(0.0, 10.0, -40.0)
## How far the arc goes above the higher end.
@export_range(0.5, 30.0, 0.5, "suffix:m") var clearance: float = 5.0
@export_range(0.1, 5.0, 0.05, "suffix:s") var load_time: float = 0.3
@export_range(0.1, 5.0, 0.05, "suffix:s") var aim_time: float = 0.9
## How much of the usual steering works until the ball lands.
@export_range(0.0, 1.0, 0.01) var steering: float = 0.1
## Most speed the ball keeps as it lands.
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var landing_speed: float = 5.0

@export_group("Sound")
@export var load_sound: AudioStream = preload("res://assets/audio/rock_sink.wav")
@export var fire_sound: AudioStream = preload("res://assets/audio/cannon_fire.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = -4.0

var state: State = State.READY

var _held: Ball
var _from: Vector3
var _time: float = 0.0
var _throw := BallThrow.new()
var _barrel: CannonBarrel
var _mouth: Area3D
var _player: AudioStreamPlayer3D


func _ready() -> void:
	super()
	set_physics_process(not Engine.is_editor_hint())
	_player = AudioStreamPlayer3D.new()
	_player.volume_db = volume_db
	_player.unit_size = 14.0
	_player.bus = &"Sounds"
	add_child(_player)


func _physics_process(delta: float) -> void:
	_throw.update(delta)
	_time += delta
	if _held != null and not _held.freeze:
		_let_go()
	match state:
		State.READY:
			for body: Node3D in _mouth.get_overlapping_bodies():
				if body is Ball and not (body as Ball).freeze:
					_load(body as Ball)
					return
		State.LOADING:
			var share: float = clampf(_time / load_time, 0.0, 1.0)
			_held.global_position = _from.lerp(_seat(), smoothstep(0.0, 1.0, share))
			if share >= 1.0:
				_enter(State.AIMING)
		State.AIMING:
			var share: float = clampf(_time / aim_time, 0.0, 1.0)
			_barrel.rotation.x = lerpf(PI, _get_aim(), smoothstep(0.0, 0.75, share))
			_held.global_position = _seat()
			if share >= 1.0:
				_fire()
		State.PAUSE:
			_barrel.rotation.x = lerpf(_get_aim(), PI, smoothstep(1.0, 2.0, _time))
			if _time >= 2.0:
				_barrel.rotation.x = PI
				remove_from_group(CAMERA_IGNORE)
				_enter(State.READY)


func _load(ball: Ball) -> void:
	_held = ball
	_from = ball.global_position
	ball.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	ball.freeze = true
	add_to_group(CAMERA_IGNORE)
	_play(load_sound)
	_enter(State.LOADING)
	loaded.emit(ball)


func _fire() -> void:
	var ball: Ball = _held
	var level := owner as Level
	if level != null and level.state != Level.State.PLAYING:
		return  # time over or game over: it's held for that, and comes back by a respawn
	_held = null
	var out: Vector3 = to_global(PIVOT + _barrel.basis * Vector3.FORWARD * (MUZZLE + 0.4))
	ball.global_position = out
	ball.freeze = false
	var goal: Vector3 = (get_parent() as Node3D).to_global(landing) + Vector3.UP * ball.ball_radius
	var rise: float = goal.y - out.y
	_throw.steering = steering
	_throw.landing_speed = landing_speed
	_throw.start(ball, BallThrow.get_velocity(out, goal, rise, clearance, ball.gravity_strength),
		BallThrow.get_air_time(rise, clearance, ball.gravity_strength))
	_barrel.puff()
	_play(fire_sound)
	_enter(State.PAUSE)
	fired.emit(ball)


## A respawn took it away while it was inside, and is about to move it.
func _let_go() -> void:
	_held = null
	_enter(State.PAUSE)


func _enter(to: State) -> void:
	state = to
	_time = 0.0


func _seat() -> Vector3:
	return to_global(PIVOT + _barrel.basis * Vector3.FORWARD * SEAT)


## From facing the ball over the top toward where it goes: the angle of the shot.
func _get_aim() -> float:
	var from: Vector3 = to_global(PIVOT)
	var to: Vector3 = (get_parent() as Node3D).to_global(landing)
	var way: Vector3 = BallThrow.get_velocity(from, to, to.y - from.y, clearance, 24.0)
	return atan2(way.y, (way * Vector3(1.0, 0.0, 1.0)).length())


func _play(sound: AudioStream) -> void:
	if sound != null:
		_player.stream = sound
		_player.play()


func _build() -> void:
	# Solid around the barrel as it lies there. The way in stays free.
	var length: float = LENGTH
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.7, 2.6, length - 0.7), Vector3(side * (OUTER + 0.4), 1.3, -length * 0.5 - 0.35), STONE)
		_box(Vector3(0.9, 0.5, length - 0.4), Vector3(side * (OUTER + 0.4), 2.75, -length * 0.5 - 0.35), GOLD)
		_add_wall(Vector3(0.45, 3.0, length), Vector3(side * (INNER + 0.22), 1.5, -length * 0.5))
	_box(Vector3(OUTER * 2.0 + 1.5, 2.6, 0.7), Vector3(0.0, 1.3, -length - 0.35), STONE)
	_add_wall(Vector3(INNER * 2.0, 0.4, length), Vector3(0.0, PIVOT.y + INNER + 0.4, -length * 0.5))
	_barrel = CannonBarrel.create(MUZZLE, LENGTH - MUZZLE - 0.3, OUTER, INNER)
	_barrel.position = PIVOT
	_barrel.rotation.x = PI
	_add_generated(_barrel)
	_mouth = Area3D.new()
	_mouth.collision_layer = 0
	_mouth.collision_mask = 1  # the ball
	_mouth.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(INNER * 1.8, 1.6, 1.2)
	shape.shape = box
	shape.position = Vector3(0.0, 1.0, -1.0)
	_mouth.add_child(shape)
	_add_generated(_mouth)


func _add_wall(size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	_add_generated(shape)
