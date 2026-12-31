class_name WardenIntro
extends Node
## Scene for when the ball is in the throne hall: the Warden's eyes light up, it stands
## up from its throne and leaps into the hall. Then a few words. The game is paused
## meanwhile, so the ball rolls on exactly as it was afterwards. Plays once per load of
## the stage, and not in Time Attack.
## Accept skips it, except for the words.

signal _shot_ended

@export_group("References")
@export var warden: Warden
@export var camera_rig: CameraRig
## Optional.
@export var dialogue: DialogueBox
## Added to it for a character whose power it has cursed. Optional.
@export_multiline var curse_page: String = ""
## Out of the way during the shots. Optional.
@export var hud: CanvasLayer

@export_group("Shots")
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.12

var is_playing: bool = false

var _has_played: bool = false
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	warden.woke.connect(func() -> void: _play.call_deferred())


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
		warden.finish_entrance()
		return
	_has_played = true
	var heading: float = camera_rig.global_rotation.y
	var warden_mode: Node.ProcessMode = warden.process_mode
	get_tree().paused = true
	warden.process_mode = Node.PROCESS_MODE_ALWAYS
	if hud != null:
		hud.hide()
	is_playing = true
	# In step with the Warden.
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var length: float = warden.rise_time + warden.leap_time + warden.land_time
	_tween.tween_method(_show, 0.0, length, length)
	_tween.finished.connect(_shot_ended.emit)
	await _shot_ended
	is_playing = false
	warden.finish_entrance()
	warden.process_mode = warden_mode
	if dialogue != null:
		var power: CharacterPower = CharacterHandling.find_power(warden.ball)
		if power != null and power.is_cursed and not curse_page.is_empty():
			dialogue.pages.append(curse_page)
		dialogue.process_mode = Node.PROCESS_MODE_ALWAYS
		dialogue.open()
		await dialogue.closed
	if hud != null:
		hud.show()
	camera_rig.snap_to_target(heading)
	get_tree().paused = false


## Up at it in front of its throne, then from the entrance as it comes flying.
func _show(time: float) -> void:
	var body: Vector3 = warden.to_local(warden.get_body_position())
	if time < warden.rise_time:
		var share: float = smoothstep(0.0, 1.0, time / warden.rise_time)
		_look(Vector3(4.2, 1.5, -20.4).lerp(Vector3(3.6, 1.1, -21.6), share), body + Vector3.UP * lerpf(4.8, 6.2, share), 0.0)
		return
	var landed: float = time - warden.rise_time - warden.leap_time
	var strength: float = 0.0 if landed < 0.0 else 1.6 * exp(-5.0 * landed) + 0.5 * float(landed > warden.land_time * 0.3)
	_look(Vector3(4.2, 2.6, 12.5).lerp(Vector3(3.2, 2.0, 11.0), clampf(landed / warden.land_time, 0.0, 1.0)), body + Vector3.UP * 5.2, strength)


## Both seen from the middle of the hall.
func _look(from: Vector3, at: Vector3, strength: float) -> void:
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * strength
	camera_rig.show_scripted_transform(Transform3D(Basis.IDENTITY, warden.to_global(from)).looking_at(warden.to_global(at)).translated_local(offset))
