class_name GameSettings
extends Node
## The player's options: a volume for each audio bus, and fullscreen. Applies
## them as soon as they change and saves them to SAVE_PATH, apart from the
## progress. Registered as the Settings autoload, before the ones that play
## sounds.
##
## Tests (scripts run with --script) neither load nor touch the player's file.

const SAVE_PATH := "user://settings.json"
## Raise it when the saved data changes shape, and convert older files in _apply().
const SAVE_VERSION := 1
const MUSIC := &"Music"
const SOUNDS := &"Sounds"
const VOICES := &"Voices"
const BUSES: Array[StringName] = [MUSIC, SOUNDS, VOICES]
## Volumes go from 0 (silent) to this (as loud as the sounds were made).
const MAX_VOLUME := 10

var is_fullscreen: bool = false:
	set(value):
		if value == is_fullscreen:
			return
		is_fullscreen = value
		_apply_window()
		_queue_save()

var _volumes: Dictionary[StringName, int] = {}
## File in use. Empty = nothing gets saved.
var _save_path: String = ""
var _is_save_queued: bool = false


## Null if the autoload is missing.
static func find(from: Node) -> GameSettings:
	return from.get_node_or_null(^"/root/Settings") as GameSettings


func _ready() -> void:
	reset()
	# A test replaces the SceneTree by its own script.
	if get_tree().get_script() == null:
		use_save_file(SAVE_PATH)


func get_volume(bus: StringName) -> int:
	return _volumes.get(bus, MAX_VOLUME)


func set_volume(bus: StringName, volume: int) -> void:
	volume = clampi(volume, 0, MAX_VOLUME)
	if volume == get_volume(bus):
		return
	_volumes[bus] = volume
	_apply_volume(bus)
	_queue_save()


## Everything back to how the game comes.
func reset() -> void:
	for bus: StringName in BUSES:
		_volumes[bus] = MAX_VOLUME
		_apply_volume(bus)
	is_fullscreen = false
	_queue_save()


## Takes over the file's settings and saves to it from now on.
func use_save_file(path: String) -> void:
	_save_path = ""
	reset()
	_apply(SaveFile.read(path))
	_save_path = path


func _apply_volume(bus: StringName) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		push_warning("GameSettings: there is no audio bus named %s." % bus)
		return
	var share: float = get_volume(bus) / float(MAX_VOLUME)
	AudioServer.set_bus_mute(index, share <= 0.0)
	# Squared, because equal steps in amplitude sound like most of the change
	# happens at the quiet end.
	if share > 0.0:
		AudioServer.set_bus_volume_linear(index, share * share)


## The game view inside the Godot editor can't go fullscreen.
func _apply_window() -> void:
	if Engine.is_embedded_in_editor():
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if is_fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## Saves once at the end of the frame, however much changes in it.
func _queue_save() -> void:
	if _save_path.is_empty() or _is_save_queued:
		return
	_is_save_queued = true
	_save.call_deferred()


func _save() -> void:
	_is_save_queued = false
	if _save_path.is_empty():
		return
	var error: Error = SaveFile.write(_save_path, {
		"version": SAVE_VERSION,
		"volumes": _volumes,
		"fullscreen": is_fullscreen,
	})
	if error != OK:
		push_warning("GameSettings: couldn't save to %s (%s)." % [_save_path, error_string(error)])


## Skips anything that makes no sense.
func _apply(data: Dictionary) -> void:
	var volumes: Variant = data.get("volumes")
	if volumes is Dictionary:
		for bus: StringName in BUSES:
			var volume: Variant = volumes.get(String(bus))
			if volume is float:
				set_volume(bus, int(volume))
	var fullscreen: Variant = data.get("fullscreen")
	if fullscreen is bool:
		is_fullscreen = fullscreen
