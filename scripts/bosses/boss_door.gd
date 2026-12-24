@tool
class_name BossDoor
extends StagePiece
## Slab of rock across the way that sinks into the ground once the boss is
## beaten, and comes back when the stage starts over. Other than a SectionGate it
## is there in Time Attack too.
## Origin: middle of the bottom edge. It spans local X and faces along Z.

signal opened

@export var guardian: LavaGolem
@export var size := Vector3(5.0, 5.0, 1.2):
	set(value):
		size = value
		queue_rebuild()
@export_range(0.1, 10.0, 0.1, "suffix:s") var open_duration: float = 1.6
## Swap for any AudioStream, or clear it for none.
@export var open_sound: AudioStream = preload("res://assets/audio/rock_sink.wav")

var is_open: bool = false

var _tween: Tween

@onready var _closed_at: Vector3 = position
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	super()
	if Engine.is_editor_hint() or guardian == null:
		return
	guardian.defeated.connect(_open)
	guardian.went_dormant.connect(_close)


func _open() -> void:
	is_open = true
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, "position", _closed_at + Vector3.DOWN * (size.y + 0.1), open_duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if open_sound != null:
		_sound_player.stream = open_sound
		_sound_player.play()
	opened.emit()


func _close() -> void:
	is_open = false
	if _tween != null:
		_tween.kill()
	position = _closed_at


func _build() -> void:
	_add_box(size, Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5))


func _default_material() -> Material:
	return preload("res://materials/stages/golem_rock.tres")
