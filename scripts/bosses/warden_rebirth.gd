class_name WardenRebirth
extends Node
## Scene for when the Warden has lost its first phase: it draws power out of the trophies
## of its worlds, rises into the air, bursts out of its armor and comes down in its second
## form. Then a few words. The game is paused meanwhile. Plays once per load of the stage,
## and not in Time Attack: there it's over in a moment.
## Accept skips it, except for the words.

signal _shot_ended

@export var warden: Warden
@export var camera_rig: CameraRig
## Optional.
@export var dialogue: DialogueBox
## Out of the way meanwhile. Optional.
@export var hud: CanvasLayer
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.12

var is_playing: bool = false

var _has_played: bool = false
var _tween: Tween
## The side it's seen from, and where it stands. Both seen from the hall.
var _side := Vector3.BACK
var _front := Vector3.BACK
var _place := Vector3.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	warden.rebirth_began.connect(_on_rebirth_began)


func skip() -> void:
	if is_playing and _tween != null:
		_tween.kill()
		_shot_ended.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_playing and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		skip()


func _on_rebirth_began() -> void:
	var level: Level = Level.find_around(self)
	if _has_played or warden.phase != _get_phase() or (level != null and level.is_time_attack()):
		return
	_has_played = true
	_place = warden.to_local(warden.get_body_position()) * Vector3(1.0, 0.0, 1.0)
	_front = warden.get_front()
	_side = warden.begin_whole_rebirth()
	_play.call_deferred()


func _play() -> void:
	var heading: float = camera_rig.global_rotation.y
	var warden_mode: Node.ProcessMode = warden.process_mode
	get_tree().paused = true
	warden.process_mode = Node.PROCESS_MODE_ALWAYS
	if hud != null:
		hud.hide()
	is_playing = true
	# In step with the Warden.
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(_show, 0.0, _get_length(), _get_length())
	_tween.finished.connect(_shot_ended.emit)
	await _shot_ended
	is_playing = false
	warden.finish_rebirth()
	# It holds still during the words, or it could walk into the ball, which can't move.
	warden.process_mode = warden_mode
	if dialogue != null:
		_prepare_words()
		dialogue.process_mode = Node.PROCESS_MODE_ALWAYS
		dialogue.open()
		await dialogue.closed
	if hud != null:
		hud.show()
	camera_rig.snap_to_target(heading)
	get_tree().paused = false


## Just before the dialogue opens.
func _prepare_words() -> void:
	pass


## The phase it leads to.
func _get_phase() -> int:
	return 2


func _get_length() -> float:
	return Warden.REBIRTH_TIME


## Close to it on its knee; from further away as the streams come; up at it in the air; and
## back as it comes down.
func _show(time: float) -> void:
	var across: Vector3 = _side.cross(Vector3.UP)
	var chest: Vector3 = warden.to_local(warden.get_chest_position())
	if time < Warden.REBIRTH_DRAW:
		var near: float = smoothstep(0.0, 1.0, time / Warden.REBIRTH_DRAW)
		_look(_place + _front * lerpf(9.5, 8.0, near) + _front.cross(Vector3.UP) * 2.2 + Vector3.UP * 1.5, chest + Vector3.UP * 1.2, 0.0)
	elif time < Warden.REBIRTH_BURST - 0.9:
		var share: float = smoothstep(0.0, 1.0, (time - Warden.REBIRTH_DRAW) / (Warden.REBIRTH_BURST - 0.9 - Warden.REBIRTH_DRAW))
		_look(_place + (_side * 15.0 - across * lerpf(5.0, 2.0, share)) + Vector3.UP * lerpf(6.5, 5.0, share), chest + Vector3.UP * 1.0, 0.25 * share)
	elif time < Warden.REBIRTH_DROP:
		var since: float = time - Warden.REBIRTH_BURST
		var strength: float = lerpf(0.3, 0.9, clampf(1.0 + since / 0.9, 0.0, 1.0)) if since < 0.0 else 2.4 * exp(-4.0 * since)
		_look(_place + _side * (10.5 + 2.0 * smoothstep(0.0, 0.4, since)) + across * 2.5 + Vector3.UP * 1.3, chest + Vector3.UP * 0.8, strength)
	else:
		var landed: float = time - Warden.REBIRTH_LAND
		var strength: float = 0.0 if landed < 0.0 else 2.2 * exp(-5.0 * landed) + 0.6 * float(landed > 0.5)
		_look(_place + _side * lerpf(14.5, 13.5, clampf(landed, 0.0, 1.0)) - across * 2.6 + Vector3.UP * 2.4, chest + Vector3.UP * 0.6, strength)


## Both seen from the middle of the hall.
func _look(from: Vector3, at: Vector3, strength: float) -> void:
	# Not into the walls.
	var flat: Vector3 = (from * Vector3(1.0, 0.0, 1.0)).limit_length(warden.arena_radius - 0.8)
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * strength
	camera_rig.show_scripted_transform(Transform3D(Basis.IDENTITY, warden.to_global(flat + Vector3.UP * from.y)).looking_at(warden.to_global(at)).translated_local(offset))
