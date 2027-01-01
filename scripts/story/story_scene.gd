class_name StoryScene
extends Node3D
## A scene that tells a piece of the story without a level: shots, one after the other.
## A shot is a function that shows how everything looks at a given time, so any moment can
## be jumped to. Accept skips the one that is playing.

signal _shot_ended

@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.16

var characters: Array[StoryCharacter] = []
var is_playing: bool = false

var _tween: Tween
var _shot: Callable
var _length: float = 0.0
var _is_skipping: bool = false
var _last_time: float = 0.0

@onready var _camera: Camera3D = %Camera
@onready var _flash: ColorRect = %Flash


func skip() -> void:
	if is_playing and _tween != null:
		_tween.kill()
		_is_skipping = true
		_shot.call(_length)
		_is_skipping = false
		_shot_ended.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_playing and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		skip()


## `shot` gets the time, which goes from `from` to `until`.
func _run(shot: Callable, until: float, from: float = 0.0) -> void:
	_shot = shot
	_length = until
	_last_time = from
	is_playing = true
	_tween = create_tween()
	_tween.tween_method(shot, from, until, until - from)
	_tween.finished.connect(_shot_ended.emit)
	await _shot_ended
	is_playing = false


func _say(words: DialogueBox) -> void:
	words.page_shown.connect(_on_page_shown)
	words.mouth_moved.connect(_on_mouth_moved)
	words.open()
	await words.closed
	words.page_shown.disconnect(_on_page_shown)
	words.mouth_moved.disconnect(_on_mouth_moved)
	for character: StoryCharacter in characters:
		character.stop_speaking()


## Whoever talks makes the same face as in the dialogue box. The others keep theirs.
func _on_page_shown(speaker: SpeakerData, face: CharacterModel.Face) -> void:
	for character: StoryCharacter in characters:
		if speaker != null and speaker.character_id == character.data.id:
			character.speak(face)


func _on_mouth_moved(speaker: SpeakerData, is_moved: bool) -> void:
	for character: StoryCharacter in characters:
		if speaker.character_id == character.data.id:
			character.move_mouth(is_moved)


## The one that was played, and next to it everybody else.
func _create_characters(count: int) -> void:
	var chosen: CharacterData = CharacterCatalog.get_selected(self)
	var all: Array[CharacterData] = CharacterCatalog.get_all().filter(func(one: CharacterData) -> bool: return one.model != null)
	all.sort_custom(func(a: CharacterData, b: CharacterData) -> bool:
		return chosen != null and a.id == chosen.id and b.id != chosen.id)
	for data: CharacterData in all.slice(0, count):
		var character := StoryCharacter.new()
		add_child(character)
		character.setup(data)
		characters.append(character)


## The yaw that makes a character look from one place to another.
func _get_heading(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _look(from: Vector3, at: Vector3, strength: float) -> void:
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * strength
	_camera.transform = Transform3D(Basis.IDENTITY, from).looking_at(at).translated_local(offset)


func _is_passing(moment: float, time: float) -> bool:
	return _last_time < moment and time >= moment


func _sound_at(moment: float, time: float, sound: AudioStream, pitch: float = 1.0, volume_db: float = -2.0) -> void:
	if _is_skipping or not _is_passing(moment, time):
		return
	var player := AudioStreamPlayer.new()
	player.stream = sound
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.bus = &"Sounds"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
