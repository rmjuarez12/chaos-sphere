@tool
class_name WardenGate
extends FortressPiece
## Row of iron spears that shoots up out of the floor. The one at the entrance of the
## Warden's hall closes while the ball is shut in there; the one in front of the
## throne is closed until the Warden is beaten.
## Origin: middle of the bottom while it's closed. It spans local X.

## How much of the spears is left to see once the camera is on the other side.
const CUT_AWAY: float = 0.12

enum Role { ENTRANCE, WAY_OUT }

@export var warden: Warden
@export var role: Role = Role.ENTRANCE
@export_range(1.0, 40.0, 0.1, "suffix:m") var width: float = 8.0:
	set(value):
		width = value
		queue_rebuild()
@export_range(1.0, 40.0, 0.1, "suffix:m") var height: float = 3.2:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 10.0, 0.05, "suffix:s") var close_duration: float = 0.35
@export_range(0.0, 10.0, 0.05, "suffix:s") var open_duration: float = 1.0
## Swap for any AudioStream, or clear it for none.
@export var close_sound: AudioStream = preload("res://assets/audio/chess_slam.wav")
@export var open_sound: AudioStream = preload("res://assets/audio/gate_open.wav")

var is_open: bool = false

var _tween: Tween
## Height of what's to see of the spears: 1 = all.
var _shown: float = 1.0

@onready var _closed_at: Vector3 = position
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	super()
	if Engine.is_editor_hint() or warden == null:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS  # it closes during the boss's opening scene
	if role == Role.ENTRANCE:
		is_open = true
		position = _open_place()
		warden.ball_shut_in.connect(close)
		warden.ball_let_out.connect(_let_out)
	else:
		warden.defeated.connect(open)
	warden.went_dormant.connect(_start_over)


## Out of the way of a camera that looks into the hall from outside. They stay solid.
func _process(delta: float) -> void:
	# Menus show the stage without its boss.
	if Engine.is_editor_hint() or not is_instance_valid(warden) or not warden.is_inside_tree():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	var middle: Vector3 = warden.global_position
	var out: Vector3 = (_closed_at - warden.position) * Vector3(1.0, 0.0, 1.0)
	var is_behind: bool = not is_open and camera != null and warden.is_ball_shut_in() \
			and (camera.global_position - middle).dot(warden.global_basis * out.normalized()) > out.length() - 1.5
	var shown: float = move_toward(_shown, CUT_AWAY if is_behind else 1.0, delta * 5.0)
	if shown == _shown:
		return
	_shown = shown
	for node: Node in _generated_nodes:
		var mesh := node as MeshInstance3D
		if mesh != null:
			if not mesh.has_meta(&"height"):
				mesh.set_meta(&"height", mesh.position.y)
			mesh.scale.y = _shown
			mesh.position.y = float(mesh.get_meta(&"height")) * _shown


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


## Not once the Warden is beaten: there's no way back then.
func _let_out() -> void:
	if warden.state != Warden.State.FALLING:
		open()


func _start_over() -> void:
	is_open = role == Role.ENTRANCE
	_move_to(_open_place() if is_open else _closed_at, 0.0, Tween.EASE_OUT)


func _open_place() -> Vector3:
	return _closed_at + Vector3.DOWN * (height + 0.3)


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
	var count: int = maxi(ceili(width / 0.95), 2)
	for i: int in count:
		var x: float = lerpf(-0.5, 0.5, (i + 0.5) / count) * width
		_cone(0.17, 0.17, -0.2, height - 0.7, IRON, Vector3(x, 0.0, 0.0), 8)
		_cone(0.3, 0.02, height - 0.7, height, GOLD, Vector3(x, 0.0, 0.0), 6)
