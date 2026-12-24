class_name CameraLook
extends Node
## Lets the player turn the camera rig it's a child of to the left and right,
## with the camera_* actions. Only while the ball can be steered.
## It doesn't look up or down: the view's tilt shows the stage's.

@export_range(10.0, 720.0, 5.0, "suffix:°/s") var turn_speed: float = 140.0
## How quickly turning starts and stops. Higher = more direct.
@export_range(1.0, 60.0, 0.5) var smoothing_rate: float = 14.0

var _rig: CameraRig
var _level: Level
## Degrees per second, to the right.
var _speed: float = 0.0


func _ready() -> void:
	process_priority = -1  # before the rig places the camera
	_rig = get_parent() as CameraRig
	_level = Level.find_around(self)


func can_look() -> bool:
	return _level != null and _level.state == Level.State.PLAYING


func _process(delta: float) -> void:
	if not can_look():
		_speed = 0.0
		return
	var input: float = Input.get_axis(&"camera_left", &"camera_right")
	_speed = lerpf(_speed, input * turn_speed, 1.0 - exp(-smoothing_rate * delta))
	if is_zero_approx(input) and absf(_speed) < 1.0:
		_speed = 0.0
		return
	_rig.look(deg_to_rad(_speed) * delta)


func _unhandled_input(event: InputEvent) -> void:
	if can_look() and event.is_action_pressed(&"camera_center"):
		_rig.recenter()
