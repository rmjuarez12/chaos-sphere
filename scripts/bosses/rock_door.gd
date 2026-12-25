@tool
@abstract class_name RockDoor
extends StagePiece
## Slab of rock across the way that sinks into the ground and comes up again.
## What opens and closes it is up to the subclasses.
## Origin: middle of the bottom edge while it's closed. It spans local X and faces
## along Z.

signal opened
signal closed

@export var guardian: LavaGolem
@export var size := Vector3(5.0, 5.0, 1.2):
	set(value):
		size = value
		queue_rebuild()
@export_range(0.1, 10.0, 0.1, "suffix:s") var open_duration: float = 1.6
@export_range(0.0, 10.0, 0.05, "suffix:s") var close_duration: float = 0.0
## Swap for any AudioStream, or clear it for none.
@export var open_sound: AudioStream = preload("res://assets/audio/rock_sink.wav")
@export var close_sound: AudioStream

var is_open: bool = false

var _tween: Tween

@onready var _closed_at: Vector3 = position
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _open() -> void:
	is_open = true
	_move_to(_open_place(), open_duration, Tween.EASE_IN)
	_play(open_sound)
	opened.emit()


func _close() -> void:
	is_open = false
	_move_to(_closed_at, close_duration, Tween.EASE_OUT)
	_play(close_sound)
	closed.emit()


func _open_place() -> Vector3:
	return _closed_at + Vector3.DOWN * (size.y + 0.1)


func _move_to(place: Vector3, duration: float, easing: Tween.EaseType) -> void:
	if _tween != null:
		_tween.kill()
	if duration <= 0.0:
		position = place
		return
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, "position", place, duration).set_trans(Tween.TRANS_QUAD).set_ease(easing)


func _play(sound: AudioStream) -> void:
	if sound != null and is_node_ready():
		_sound_player.stream = sound
		_sound_player.play()


func _build() -> void:
	_add_box(size, Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5))


func _default_material() -> Material:
	return preload("res://materials/stages/golem_rock.tres")
