class_name GolemIntro
extends Node
## Scene for when the golem wakes up: the camera looks up at it as it rises out
## of the lava, then a hint. The game is paused meanwhile, so the ball rolls on
## exactly as it was afterwards. Plays once per load of the stage, and not in
## Time Attack.
## Accept skips the rise.

signal _shot_ended

@export_group("References")
@export var golem: LavaGolem
@export var camera_rig: CameraRig
## Optional.
@export var dialogue: DialogueBox
## Added to it for a character whose power the golem has cursed. Optional.
@export_multiline var curse_page: String = ""
## Out of the way during the shot. Optional.
@export var hud: CanvasLayer

@export_group("Shot")
## Where the camera stands and looks, seen from the golem.
@export var camera_from := Vector3(7.5, 2.2, 21.0)
@export var camera_to := Vector3(4.5, 1.6, 17.0)
@export var look_from := Vector3(0.0, 1.0, 0.0)
@export var look_to := Vector3(0.0, 6.0, 0.0)
## How long it stays on the golem once it has risen.
@export_range(0.0, 10.0, 0.1, "suffix:s") var hold: float = 0.7
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.08

var is_playing: bool = false

var _has_played: bool = false
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	golem.woke.connect(func() -> void: _play.call_deferred())


func skip() -> void:
	if is_playing and _tween != null:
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
	var heading: float = camera_rig.global_rotation.y
	var golem_mode: Node.ProcessMode = golem.process_mode
	get_tree().paused = true
	golem.process_mode = Node.PROCESS_MODE_ALWAYS
	if hud != null:
		hud.hide()
	is_playing = true
	_tween = create_tween()
	_tween.tween_method(_show, 0.0, 1.0, golem.rise_time + hold)
	_tween.finished.connect(_shot_ended.emit)
	await _shot_ended
	is_playing = false
	golem.finish_rise()
	golem.process_mode = golem_mode
	if dialogue != null:
		var power: CharacterPower = CharacterHandling.find_power(golem.ball)
		if power != null and power.is_cursed and not curse_page.is_empty():
			dialogue.pages.append(curse_page)
		dialogue.process_mode = Node.PROCESS_MODE_ALWAYS
		dialogue.open()
		await dialogue.closed
	if hud != null:
		hud.show()
	camera_rig.snap_to_target(heading)
	get_tree().paused = false


func _show(progress: float) -> void:
	var eased: float = smoothstep(0.0, 1.0, progress)
	var from: Vector3 = golem.to_global(camera_from.lerp(camera_to, eased))
	var at: Vector3 = golem.to_global(look_from.lerp(look_to, smoothstep(0.0, 0.8, progress)))
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * (1.0 - eased)
	camera_rig.show_scripted_transform(Transform3D(Basis.IDENTITY, from).looking_at(at).translated_local(offset))
