class_name FloodIntro
extends Node
## Scene for when a flood of lava sets off behind the ball, or another Chase: a message,
## then a look back at the lava as it bursts in, and round to the usual view. The game is
## paused meanwhile, so the ball rolls on exactly as it was afterwards. Plays once
## per load of the stage, and not in Time Attack.
## Accept skips it, except for the message, which it moves on.

signal _shot_ended

@export_group("References")
@export var chase: Chase
@export var camera_rig: CameraRig
@export var ball: Ball
## Optional.
@export var dialogue: DialogueBox
## Out of the way during the shots. Optional.
@export var hud: CanvasLayer

@export_group("Shots")
## Where its front is when the scene ends, and play goes on.
@export_range(0.0, 200.0, 0.5, "suffix:m") var end_front: float = 21.0
@export_range(0.1, 10.0, 0.05, "suffix:s") var burst_duration: float = 2.3
@export_range(0.1, 10.0, 0.05, "suffix:s") var turn_duration: float = 0.8
## Where the camera stands, seen from the ball: to the right, up and ahead of it.
@export var camera_offset := Vector3(1.9, 1.3, -3.6)
## What it looks at, seen from the ball the same way.
@export var look_offset := Vector3(0.0, 0.9, 4.0)
## How far the rumble shakes the camera.
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.09

@export_group("Text")
@export_range(0.0, 10.0, 0.05, "suffix:s") var run_text_duration: float = 1.0

var is_playing: bool = false

var _has_played: bool = false
var _is_skipped: bool = false
var _tween: Tween
## At the ball, looking the way it has to run.
var _stand: Transform3D

@onready var _run_label: Label = %RunLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run_label.hide()
	chase.has_set_off.connect(func() -> void: _play.call_deferred())


func skip() -> void:
	if is_playing and not _is_skipped and _tween != null:
		_is_skipped = true
		_tween.kill()
		_shot_ended.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_playing and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		skip()


func _play() -> void:
	var level: Level = Level.find_around(self)
	if _has_played or (level != null and level.is_time_attack()):
		return
	_has_played = true
	_is_skipped = false
	var heading: float = camera_rig.global_rotation.y
	var was_hud_visible: bool = hud != null and hud.visible
	get_tree().paused = true
	if dialogue != null:
		dialogue.process_mode = Node.PROCESS_MODE_ALWAYS
		dialogue.open()
		await dialogue.closed
	if hud != null:
		hud.hide()
	var offset: float = chase.way.get_closest_offset(ball.global_position)
	var ahead: Vector3 = chase.way.sample_baked(offset + 2.0) - chase.way.sample_baked(offset)
	_stand = Transform3D(Basis.looking_at(ahead * Vector3(1.0, 0.0, 1.0)), ball.global_position)
	is_playing = true
	await _shoot(burst_duration, _show_burst)
	_show_run_text()
	await _shoot(turn_duration, _show_turn.bind(heading))
	is_playing = false
	chase.show_at(end_front)
	if hud != null:
		hud.visible = was_hud_visible
	camera_rig.snap_to_target(heading)
	get_tree().paused = false


## Runs one shot, unless the scene was skipped.
func _shoot(duration: float, show_shot: Callable) -> void:
	if _is_skipped:
		return
	_tween = create_tween()
	_tween.tween_method(show_shot, 0.0, 1.0, duration)
	_tween.finished.connect(_shot_ended.emit)
	await _shot_ended


## From ahead of the ball, back at the lava that comes after it.
func _show_burst(progress: float) -> void:
	chase.show_at(lerpf(chase.start_front, end_front, smoothstep(0.15, 1.0, progress)))
	_look(camera_offset + Vector3.FORWARD * 1.5 * progress, look_offset, smoothstep(0.1, 0.4, progress))


## Over the ball to behind it, where the camera is in play. Close by in between, as
## there are walls on both sides.
func _show_turn(progress: float, heading: float) -> void:
	var from: Vector3 = camera_offset + Vector3.FORWARD * 1.5
	var back: Vector3 = _stand.basis.inverse() * (Basis(Vector3.UP, heading) * Vector3.BACK)
	var turn: float = smoothstep(0.0, 1.0, progress)
	var angle: float = lerp_angle(atan2(from.x, from.z), atan2(back.x, back.z), turn)
	var distance: float = lerpf(Vector2(from.x, from.z).length(), camera_rig.follow_distance, turn) * (1.0 - 0.7 * sin(turn * PI))
	_look(Vector3(sin(angle) * distance, lerpf(from.y, camera_rig.follow_height, turn) + 0.8 * sin(turn * PI), cos(angle) * distance),
		look_offset.lerp(Vector3.UP * camera_rig.look_height, turn), 1.0 - turn)


## Both seen from the ball.
func _look(from: Vector3, at: Vector3, strength: float) -> void:
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * strength
	camera_rig.show_scripted_transform(Transform3D(Basis.IDENTITY, _stand * from).looking_at(_stand * at).translated_local(offset))


## Stays up a little into play.
func _show_run_text() -> void:
	_run_label.pivot_offset = _run_label.size * 0.5
	_run_label.scale = Vector2.ONE * 1.8
	_run_label.show()
	var tween: Tween = _run_label.create_tween()
	tween.tween_property(_run_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(run_text_duration)
	tween.tween_callback(_run_label.hide)
