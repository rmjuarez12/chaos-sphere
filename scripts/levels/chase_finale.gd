class_name ChaseFinale
extends Node
## Scene at the checkpoint past a Chase: a message, then a look back at what
## chased the ball as it pours into the abyss. The game is paused meanwhile, so the ball
## rolls on exactly as it was afterwards. Plays once per load of the stage, and
## not in Time Attack, which has no checkpoints.
## Accept skips the look back.

signal _shot_ended

@export_group("References")
@export var checkpoint: Checkpoint
@export var chase: Chase
@export var camera_rig: CameraRig
@export var ball: Ball
## Optional.
@export var dialogue: DialogueBox
## Out of the way during the look back. Optional.
@export var hud: CanvasLayer

@export_group("Shot")
## How far before the edge it is when the shot begins.
@export_range(0.0, 60.0, 0.5, "suffix:m") var run_up: float = 15.0
@export_range(0.1, 15.0, 0.1, "suffix:s") var duration: float = 5.2
## Where the camera stands, seen from the ball looking back at the edge: to the
## right, up and behind the ball.
@export var camera_offset := Vector3(2.6, 2.2, 6.5)
## How far it closes in on the edge.
@export_range(0.0, 20.0, 0.1, "suffix:m") var approach: float = 2.5
## How far the crash shakes the camera.
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.1

var is_playing: bool = false

var _has_played: bool = false
var _tween: Tween
## At the ball, looking back at the edge it comes over.
var _stand: Transform3D
var _edge: Vector3


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	checkpoint.reached.connect(func(_reached: Checkpoint) -> void: _play.call_deferred())


func skip() -> void:
	if is_playing and _tween != null:
		_tween.kill()
		_shot_ended.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_playing and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		skip()


func _play() -> void:
	if _has_played:
		return
	_has_played = true
	get_tree().paused = true
	if dialogue != null:
		dialogue.process_mode = Node.PROCESS_MODE_ALWAYS
		dialogue.open()
		await dialogue.closed
	await _look_back()
	get_tree().paused = false


func _look_back() -> void:
	var heading: float = camera_rig.global_rotation.y
	var chase_mode: Node.ProcessMode = chase.process_mode
	var was_hud_visible: bool = hud != null and hud.visible
	_edge = chase.get_edge()
	var back: Vector3 = (_edge - ball.global_position) * Vector3(1.0, 0.0, 1.0)
	_stand = Transform3D(Basis.looking_at(back), ball.global_position)
	if hud != null:
		hud.hide()
	chase.process_mode = Node.PROCESS_MODE_ALWAYS
	chase.pour_from(run_up)
	is_playing = true
	_tween = create_tween()
	_tween.tween_method(_show, 0.0, 1.0, duration)
	_tween.finished.connect(_shot_ended.emit)
	await _shot_ended
	_end_shot()
	is_playing = false
	chase.process_mode = chase_mode
	if hud != null:
		hud.visible = was_hud_visible
	camera_rig.snap_to_target(heading)


## Override: leave everything as it is at the end, also if the shot was skipped.
func _end_shot() -> void:
	pass


func _show(progress: float) -> void:
	var from: Vector3 = _stand * (camera_offset + Vector3.FORWARD * approach * smoothstep(0.0, 1.0, progress))
	# Down with it as it falls.
	var at: Vector3 = _edge + Vector3.DOWN * 5.0 * smoothstep(0.35, 0.8, progress)
	# Strongest while it goes over the edge.
	var strength: float = shake * smoothstep(0.1, 0.35, progress) * (1.0 - smoothstep(0.7, 1.0, progress))
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * strength
	camera_rig.show_scripted_transform(Transform3D(Basis.IDENTITY, from).looking_at(at).translated_local(offset))
