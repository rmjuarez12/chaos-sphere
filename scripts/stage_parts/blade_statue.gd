@tool
class_name BladeStatue
extends FortressPiece
## Stone statue of the Warden that comes alive next to a path: it stands there with its sword
## on its shoulder, lifts it while the edge glows red, and brings it down across the path.
## The same blow as the Warden's own. The blade stays down for a moment, and is in the way then.
## Looks toward +Z, across the path. Origin: middle of the plinth's top, which goes down
## by `depth`.

## It hits the ball (hook for damage).
signal struck(ball: Ball)

## 1 = as big as the Warden itself.
@export_range(0.1, 2.0, 0.01) var size_factor: float = 0.6
## How high the plinth is above the path.
@export_range(0.0, 5.0, 0.05, "suffix:m") var rise: float = 0.6
@export_range(0.0, 80.0, 0.5, "suffix:m") var depth: float = 12.0:
	set(value):
		depth = value
		queue_rebuild()
@export var plinth := Vector2(4.0, 3.4):
	set(value):
		plinth = value
		queue_rebuild()

@export_group("Rhythm")
@export_range(0.1, 20.0, 0.05, "suffix:s") var hold_duration: float = 1.5
## It lifts its sword, and the edge glows.
@export_range(0.1, 10.0, 0.05, "suffix:s") var warning_duration: float = 0.9
@export_range(0.05, 5.0, 0.01, "suffix:s") var chop_duration: float = 0.2
@export_range(0.0, 20.0, 0.05, "suffix:s") var rest_duration: float = 0.9
@export_range(0.1, 20.0, 0.05, "suffix:s") var rise_duration: float = 1.3
## Share of the whole round it is ahead by.
@export_range(0.0, 1.0, 0.01) var phase_offset: float = 0.0

@export_group("Blow")
## The ball's middle this close to the middle of the blade is a hit.
@export_range(0.2, 5.0, 0.05, "suffix:m") var half_width: float = 1.1
## Along the path, out of the way (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 6.0
## Swap for any AudioStream, or clear it for none.
@export var chop_sound: AudioStream = preload("res://assets/audio/chess_slam.wav")
@export var swing_sound: AudioStream = preload("res://assets/audio/scythe_cut.wav")

var elapsed: float = 0.0

var _ball_near: Ball
var _was_down: bool = false
var _ready_pose := WardenPose.standing()
var _tense := WardenPose.raised()
var _swinging := WardenPose.swinging()
var _down := WardenPose.chopped()
var _heaving := WardenPose.heaving()
var _solid_blade: CollisionShape3D

@onready var _body: WardenBody = $Body
@onready var _blade: AnimatableBody3D = $Blade
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	super()
	_body.scale = Vector3.ONE * size_factor
	# Down to the path, which is lower than its feet.
	var fall: float = clampf((_down.hilt.y + rise / size_factor + 0.15) / WardenBody.BLADE_LENGTH, 0.0, 0.9)
	_down.blade = Vector3(0.0, -fall, sqrt(1.0 - fall * fall))
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 1.0, WardenBody.BLADE_LENGTH - 0.6) * size_factor
	_solid_blade = CollisionShape3D.new()
	_solid_blade.shape = box
	_solid_blade.disabled = true
	_blade.add_child(_solid_blade)
	_pose()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	elapsed += delta
	_pose()


func get_cycle() -> float:
	return hold_duration + warning_duration + chop_duration + rest_duration + rise_duration


## How long until the blade comes down. More than the hold and the warning together: it
## has to get up first.
func get_time_to_blow() -> float:
	return fposmod(hold_duration + warning_duration + chop_duration - _get_time(), get_cycle())


## The blade is on its way down, or lies on the path.
func is_down() -> bool:
	var t: float = _get_time() - hold_duration - warning_duration
	return t >= 0.0 and t < chop_duration + rest_duration + rise_duration * 0.35


func _get_time() -> float:
	return fposmod(elapsed + phase_offset * get_cycle(), get_cycle())


func _pose() -> void:
	var t: float = _get_time()
	var pose: WardenPose
	var is_warning: bool = false
	var is_down_now: bool = false
	var is_cutting: bool = false
	if t < hold_duration:
		pose = _ready_pose
	elif t < hold_duration + warning_duration:
		is_warning = true
		pose = WardenPose.curve(_ready_pose, _swinging, _tense, lerpf(smoothstep(0.0, 1.0, (t - hold_duration) / warning_duration), (t - hold_duration) / warning_duration, 0.6))
	else:
		t -= hold_duration + warning_duration
		if t < chop_duration:
			is_warning = true
			is_cutting = true
			pose = WardenPose.curve(_tense, _swinging, _down, pow(t / chop_duration, 2.0))
		else:
			t -= chop_duration
			is_down_now = t < rest_duration
			pose = WardenPose.curve(_down, _heaving, _ready_pose, smoothstep(0.0, 1.0, (t - rest_duration) / rise_duration))
	_body.set_danger(is_warning)
	_body.trail.is_cutting = is_cutting
	_body.take_pose(pose, Vector2(0.0, 25.0))
	if is_down_now and not _was_down:
		_strike()
	_was_down = is_down_now
	if not is_down_now:
		_solid_blade.disabled = true
	elif _solid_blade.disabled and not _is_ball_within(0.2 * size_factor + 0.8):
		var sword: Transform3D = _body.transform * _body.sword.transform
		_solid_blade.transform = Transform3D(sword.basis.orthonormalized(), sword * Vector3(0.0, 0.0, 0.6 + (WardenBody.BLADE_LENGTH - 0.6) * 0.5))
		_solid_blade.disabled = false


func _strike() -> void:
	if elapsed < 0.1:
		return
	if chop_sound != null:
		_sound.stream = chop_sound
		_sound.play()
	if not _is_ball_within(half_width) or _ball_near.freeze:
		return
	var at: Vector3 = to_local(_ball_near.global_position)
	var away: Vector3 = global_basis * Vector3(1.0 if at.x >= 0.0 else -1.0, 0.0, 0.0)
	var missing_speed: float = push_speed * _ball_near.knockback - _ball_near.linear_velocity.dot(away)
	if missing_speed > 0.0:
		_ball_near.apply_central_impulse(away * missing_speed * _ball_near.mass)
	_ball_near.take_cut(_ball_near.global_position - away * _ball_near.ball_radius, away, push_speed)
	struck.emit(_ball_near)


func _is_ball_within(distance: float) -> bool:
	if _ball_near == null:
		var level: Level = Level.find_around(self)
		_ball_near = level.ball if level != null else null
		if _ball_near == null:
			return false
	var at: Vector3 = to_local(_ball_near.global_position)
	return absf(at.x) < distance and at.z > 0.0 and at.z < WardenBody.REACH * size_factor + 0.6 and at.y > -rise and at.y < 2.5


func _build() -> void:
	if depth > 0.0:
		_box(Vector3(plinth.x, depth, plinth.y), Vector3(0.0, -depth * 0.5, 0.0), BRICK)
	# Its body, for a ball that comes flying.
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 2.4 * size_factor
	cylinder.height = 9.0 * size_factor
	shape.shape = cylinder
	shape.position = Vector3(0.0, 4.5 * size_factor, -0.1)
	_add_generated(shape)
