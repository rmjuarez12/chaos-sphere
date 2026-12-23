class_name MenuSounds
extends Node
## Sounds shared by every menu. Registered as the MenuAudio autoload, so a sound
## keeps playing when its menu closes or the scene changes, and while paused.
##
## Menus use the static functions, which do nothing if the autoload is missing.

@export_group("Sounds")
## Swap any of them for another AudioStream (wav, ogg, mp3), or clear it for none.
@export var move_sound: AudioStream = preload("res://assets/audio/menu_move.wav")
@export var accept_sound: AudioStream = preload("res://assets/audio/menu_accept.wav")
## Going back a screen.
@export var cancel_sound: AudioStream = preload("res://assets/audio/menu_cancel.wav")
@export var pause_open_sound: AudioStream = preload("res://assets/audio/pause_open.wav")
@export var pause_close_sound: AudioStream = preload("res://assets/audio/pause_close.wav")

@export_group("Volume")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var move_volume_db: float = -10.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var accept_volume_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var cancel_volume_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var pause_volume_db: float = -6.0

@export_group("Quitting")
## The game waits this long before it closes, so the accept sound can be heard.
@export_range(0.0, 2.0, 0.05, "suffix:s") var quit_delay: float = 0.3

## Last button that lost the selection, and in which frame.
var _left_button: Button
var _left_frame: int = -1

@onready var _player: AudioStreamPlayer = $Player


## Plays the move sound whenever the selection goes to this button from another
## one of the same menu; not when a menu opens and selects its first button.
static func watch(button: Button) -> void:
	button.focus_exited.connect(func() -> void:
		var sounds: MenuSounds = _find(button)
		if sounds != null:
			sounds._left_button = button
			sounds._left_frame = Engine.get_process_frames())
	button.focus_entered.connect(func() -> void:
		var sounds: MenuSounds = _find(button)
		if sounds != null and sounds._came_from_neighbour(button):
			sounds._play(sounds.move_sound, sounds.move_volume_db))


## For a value changing within a row; see watch() for moving between rows.
static func move(from: Node) -> void:
	var sounds: MenuSounds = _find(from)
	if sounds != null:
		sounds._play(sounds.move_sound, sounds.move_volume_db)


static func accept(from: Node) -> void:
	var sounds: MenuSounds = _find(from)
	if sounds != null:
		sounds._play(sounds.accept_sound, sounds.accept_volume_db)


static func cancel(from: Node) -> void:
	var sounds: MenuSounds = _find(from)
	if sounds != null:
		sounds._play(sounds.cancel_sound, sounds.cancel_volume_db)


static func pause_opened(from: Node) -> void:
	var sounds: MenuSounds = _find(from)
	if sounds != null:
		sounds._play(sounds.pause_open_sound, sounds.pause_volume_db)


static func pause_closed(from: Node) -> void:
	var sounds: MenuSounds = _find(from)
	if sounds != null:
		sounds._play(sounds.pause_close_sound, sounds.pause_volume_db)


## Accept sound, then closes the game.
static func accept_and_quit(from: Node) -> void:
	var tree: SceneTree = from.get_tree()
	var sounds: MenuSounds = _find(from)
	if sounds != null:
		accept(from)
		await tree.create_timer(sounds.quit_delay).timeout
	tree.quit()


static func _find(from: Node) -> MenuSounds:
	if not from.is_inside_tree():
		return null
	return from.get_node_or_null(^"/root/MenuAudio") as MenuSounds


func _came_from_neighbour(button: Button) -> bool:
	return is_instance_valid(_left_button) and _left_button != button \
			and _left_frame == Engine.get_process_frames() \
			and _left_button.get_parent() == button.get_parent()


## One at a time: the newest sound matters most.
func _play(sound: AudioStream, volume_db: float) -> void:
	if sound == null:
		return
	_player.stream = sound
	_player.volume_db = volume_db
	_player.play()
