class_name RiftGoalSequence
extends GoalSequence
## Goal celebration that leads to the next world: the ball floats up, a SkyRift tears open
## in front of it, and after a few words it flies in. In Time Attack the ball just floats
## away. Accept skips it, except for the words.

signal _shot_ended

## When the sky tears, bit by bit, once the ball has begun to rise.
const TEARS: Array[float] = [1.3, 1.95, 2.6]
const TEAR_SOUND: AudioStream = preload("res://assets/audio/ice_crack.wav")
const OPEN_SOUND: AudioStream = preload("res://assets/audio/golem_slam.wav")
const FLY_SOUND: AudioStream = preload("res://assets/audio/power_wind.wav")

@export var rift: SkyRift
## Shown once per load of the stage. Optional.
@export var dialogue: DialogueBox
## Out of the way meanwhile. Optional.
@export var hud: CanvasLayer
@export_range(0.1, 15.0, 0.1, "suffix:s") var tear_duration: float = 3.9
@export_range(0.1, 15.0, 0.1, "suffix:s") var fly_duration: float = 1.9
## Where the camera stands while it looks up: this far behind the ball's place, above it, and
## to the right. High enough that the goal isn't in the way.
@export_range(1.0, 20.0, 0.1, "suffix:m") var view_distance: float = 6.0
@export_range(0.0, 20.0, 0.1, "suffix:m") var view_height: float = 3.4
@export_range(-10.0, 10.0, 0.1, "suffix:m") var view_aside: float = 2.4
## It looks this far below the middle of the rift, which leaves room for the words.
@export_range(0.0, 45.0, 0.5, "suffix:°") var view_drop: float = 9.0
@export_range(0.0, 20.0, 0.1, "suffix:m") var hover_height: float = 5.6
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.14

var _ball: Ball
var _camera_rig: CameraRig
var _place: Vector3
var _view: Transform3D
var _tween: Tween
var _is_shot: bool = false
var _is_skipping: bool = false
var _has_spoken: bool = false
var _last_time: float = 0.0


func skip() -> void:
	if _is_shot:
		_tween.kill()
		_is_skipping = true
		_shot_ended.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _is_shot and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		skip()


func _leave(ball: Ball, camera_rig: CameraRig) -> void:
	var level: Level = Level.find_around(self)
	if rift == null or camera_rig == null or (level != null and level.is_time_attack()):
		await super(ball, camera_rig)
		return
	_ball = ball
	_camera_rig = camera_rig
	_place = ball.global_position
	_view = camera_rig.get_view()
	if hud != null:
		hud.hide()
	await _run(_show_tear, tear_duration)
	if dialogue != null and not _has_spoken:
		_has_spoken = true
		dialogue.open()
		await dialogue.closed
	await _run(_show_flight, fly_duration)
	rift.open(0.0)
	if hud != null:
		hud.show()


func _run(shot: Callable, length: float) -> void:
	_last_time = 0.0
	_is_skipping = false
	_is_shot = true
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(shot, 0.0, length, length)
	_tween.finished.connect(_shot_ended.emit)
	await _shot_ended
	_is_shot = false
	if _is_skipping:
		shot.call(length)
	_is_skipping = false


func _show_tear(time: float) -> void:
	_ball.global_position = _get_hover(time)
	var share: float = 0.0
	var strength: float = 0.0
	for i: int in TEARS.size():
		# Slits first, then all at once.
		share += [0.07, 0.13, 0.8][i] * _ease_out((time - TEARS[i]) / (0.2 if i < 2 else 0.55))
		if time >= TEARS[i]:
			strength += (0.7 if i < 2 else 1.8) * exp(-4.5 * (time - TEARS[i]))
			if _last_time < TEARS[i] and not _is_skipping:
				_play_sound(TEAR_SOUND, 0.8 - 0.12 * i)
				if i == TEARS.size() - 1:
					_play_sound(OPEN_SOUND, 0.7)
	rift.open(share)
	_look(smoothstep(0.0, 1.2, time), strength)
	_last_time = time


func _show_flight(time: float) -> void:
	if _last_time == 0.0 and not _is_skipping:
		_play_sound(FLY_SOUND, 0.9)
	var share: float = time / fly_duration
	_ball.global_position = _get_hover(tear_duration).lerp(rift.to_global(Vector3(0.0, 0.0, 30.0)), pow(share, 3.0))
	rift.open(1.0)
	_look(1.0, 0.0)
	_last_time = maxf(time, 0.001)


func _get_hover(time: float) -> Vector3:
	return _place + Vector3.UP * hover_height * smoothstep(0.0, 1.6, time)


## `share`: 0 = where the camera was, 1 = behind the ball, looking up at the rift.
func _look(share: float, strength: float) -> void:
	var away: Vector3 = ((_place - rift.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	# Around the ball, not through it.
	var before: Vector3 = _view.origin - _place
	var before_flat := Vector3(before.x, 0.0, before.z)
	var turn: float = before_flat.signed_angle_to(away, Vector3.UP) * share
	var from: Vector3 = _place + before_flat.normalized().rotated(Vector3.UP, turn) * lerpf(before_flat.length(), view_distance, share) + Vector3.UP * lerpf(before.y, view_height, share)
	from += Vector3.UP.cross(away) * view_aside * share
	var wanted: Basis = Basis.looking_at(rift.global_position - from) * Basis(Vector3.RIGHT, -deg_to_rad(view_drop))
	var first: Basis = Basis(Vector3.UP, turn) * _view.basis
	var turned := Basis(first.get_rotation_quaternion().slerp(wanted.get_rotation_quaternion(), share))
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * strength
	_camera_rig.show_scripted_transform(Transform3D(turned, from).translated_local(offset))


func _ease_out(share: float) -> float:
	return 1.0 - pow(1.0 - clampf(share, 0.0, 1.0), 3.0)


func _play_sound(sound: AudioStream, pitch: float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = sound
	player.pitch_scale = pitch
	player.volume_db = -2.0
	player.bus = &"Sounds"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
