@tool
class_name RootGate
extends StagePiece
## Thick roots that shoot up out of the ground across an opening of a HollowTree. The
## one at the entrance closes while the ball is shut in with the serpent; the one at
## the way out is closed until it's beaten.
## Origin: the middle of the tree, on its floor. The opening is toward local +Z.

enum Role { ENTRANCE, WAY_OUT }

@export var serpent: TreeSerpent
@export var role: Role = Role.ENTRANCE
## From the middle of the tree.
@export_range(2.0, 60.0, 0.1, "suffix:m") var distance: float = 14.1:
	set(value):
		distance = value
		queue_rebuild()
@export_range(1.0, 40.0, 0.1, "suffix:m") var width: float = 9.5:
	set(value):
		width = value
		queue_rebuild()
@export_range(1.0, 40.0, 0.1, "suffix:m") var height: float = 8.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 10.0, 0.05, "suffix:s") var close_duration: float = 0.45
@export_range(0.0, 10.0, 0.05, "suffix:s") var open_duration: float = 1.4
## Swap for any AudioStream, or clear it for none.
@export var close_sound: AudioStream = preload("res://assets/audio/golem_slam.wav")
@export var open_sound: AudioStream = preload("res://assets/audio/rock_sink.wav")

var is_open: bool = false

var _tween: Tween

@onready var _closed_at: Vector3 = position
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	super()
	if Engine.is_editor_hint() or serpent == null:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS  # it closes during the boss's opening scene
	if role == Role.ENTRANCE:
		is_open = true
		position = _open_place()
		serpent.ball_shut_in.connect(close)
		serpent.ball_let_out.connect(_let_out)
	else:
		serpent.defeated.connect(open)
	serpent.went_dormant.connect(_start_over)


func open() -> void:
	if not is_open:
		is_open = true
		_move_to(_open_place(), open_duration, Tween.EASE_IN)
		_play(open_sound)


func close() -> void:
	if is_open:
		is_open = false
		_move_to(_closed_at, close_duration, Tween.EASE_OUT)
		_play(close_sound)


## Not once the serpent is beaten: there's no way back then.
func _let_out() -> void:
	if serpent.state != TreeSerpent.State.DYING:
		open()


func _start_over() -> void:
	is_open = role == Role.ENTRANCE
	_move_to(_open_place() if is_open else _closed_at, 0.0, Tween.EASE_OUT)


func _open_place() -> Vector3:
	return _closed_at + Vector3.DOWN * (height + 0.6)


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
	var half: float = asin(clampf(width * 0.5 / distance, 0.0, 1.0))
	var count: int = maxi(ceili(width / 1.35), 2)
	for i: int in count:
		var side: float = lerpf(-1.0, 1.0, (i + 0.5) / count)
		var turn: float = side * half
		# Under the arch of the opening, and a bit uneven.
		var up: float = height * pow(maxf(1.0 - side * side * 0.8, 0.05), 0.4) * (0.94 + 0.06 * (i % 2))
		var root: MeshInstance3D = _add_cylinder(0.52, up, Transform3D(Basis.IDENTITY, Vector3(sin(turn) * distance, up * 0.5, cos(turn) * distance)))
		(root.mesh as CylinderMesh).top_radius = 0.2


func _default_material() -> Material:
	return preload("res://materials/stages/log_bark.tres")
