class_name TreeSerpentIntro
extends Node
## Scene for when the ball is in the hollow tree: roots close the way back in front of
## the serpent's nose, it climbs up around the tree, comes in at the top, winds down
## along the walls and rears up. Then a hint. The game is paused meanwhile, so the ball
## rolls on exactly as it was afterwards. Plays once per load of the stage, and not
## in Time Attack.
## Accept skips it, except for the hint.

signal _shot_ended

@export_group("References")
@export var serpent: TreeSerpent
## It's outside until then, and gone from here on.
@export var chase: SerpentChase
@export var camera_rig: CameraRig
## Optional.
@export var dialogue: DialogueBox
## Added to it for a character whose power it has cursed. Optional.
@export_multiline var curse_page: String = ""
## Out of the way during the shots. Optional.
@export var hud: CanvasLayer

@export_group("Shots")
@export_range(0.1, 10.0, 0.1, "suffix:s") var outside_duration: float = 2.0
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.09

var is_playing: bool = false

var _has_played: bool = false
var _is_skipped: bool = false
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	serpent.woke.connect(func() -> void: _play.call_deferred())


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
		chase.vanish()
		serpent.finish_entrance()
		return
	_has_played = true
	_is_skipped = false
	var heading: float = camera_rig.global_rotation.y
	var serpent_mode: Node.ProcessMode = serpent.process_mode
	get_tree().paused = true
	if hud != null:
		hud.hide()
	is_playing = true
	chase.hiss()
	await _shoot(outside_duration, _show_outside)
	chase.vanish()
	serpent.process_mode = Node.PROCESS_MODE_ALWAYS
	await _shoot(serpent.enter_time, _show_entrance)
	is_playing = false
	serpent.process_mode = serpent_mode
	serpent.finish_entrance()
	if dialogue != null:
		var power: CharacterPower = CharacterHandling.find_power(serpent.ball)
		if power != null and power.is_cursed and not curse_page.is_empty():
			dialogue.pages.append(curse_page)
		dialogue.process_mode = Node.PROCESS_MODE_ALWAYS
		dialogue.open()
		await dialogue.closed
	if hud != null:
		hud.show()
	camera_rig.snap_to_target(heading)
	get_tree().paused = false


## Runs one shot, unless the scene was skipped.
func _shoot(duration: float, show_shot: Callable) -> void:
	if _is_skipped:
		return
	# In step with the serpent.
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(show_shot, 0.0, 1.0, duration)
	_tween.finished.connect(_shot_ended.emit)
	await _shot_ended


## At the entrance, from inside: it's too late, and goes up.
func _show_outside(progress: float) -> void:
	var edge: float = chase.way.get_baked_length() - chase.plunge
	chase.show_at(edge + lerpf(-1.5, 30.0, smoothstep(0.3, 1.0, progress)))
	_look(Vector3(-3.4, 2.4, 1.0), Vector3(-1.0, 3.4 + 4.0 * smoothstep(0.35, 1.0, progress), 15.0), 0.8 * (1.0 - smoothstep(0.1, 0.5, progress)))


## Up along the walls, and down with it until it towers over the camera.
func _show_entrance(progress: float) -> void:
	var from: Vector3 = Vector3(3.0, 1.2, 9.5).lerp(Vector3(1.6, 0.9, 7.8), smoothstep(0.4, 1.0, progress))
	var head: Vector3 = serpent.to_local(serpent.get_head_position())
	var at: Vector3 = Vector3(0.0, 20.0, 0.0).lerp(head, smoothstep(0.0, 0.3, progress))
	_look(from, at.lerp(head + Vector3.DOWN * 1.2, smoothstep(0.7, 0.9, progress)), smoothstep(0.72, 0.8, progress))


## Both seen from the middle of the arena.
func _look(from: Vector3, at: Vector3, strength: float) -> void:
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * strength
	camera_rig.show_scripted_transform(Transform3D(Basis.IDENTITY, serpent.to_global(from)).looking_at(serpent.to_global(at)).translated_local(offset))
