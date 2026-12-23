@tool
class_name BoostPad
extends Area3D
## Arrow panel that shoots the ball along its local -Z.
## - Flat (launch_angle_degrees 0): raises the ball's speed that way to at least
##   `speed`; faster balls and sideways motion are left alone.
## - As a launcher (angle above 0): sets the exact launch velocity, so the arc is
##   the same every time however the ball rolled on.
## Origin: centre of the panel, on the floor. On a slope, rotate it with the slope.

## Emitted on every boost (hook for effects).
signal boosted(ball: Ball)

@export_range(0.5, 20.0, 0.1, "suffix:m") var width: float = 3.0:
	set(value):
		width = value
		_apply_look()
@export_range(0.5, 20.0, 0.1, "suffix:m") var length: float = 3.0:
	set(value):
		length = value
		_apply_look()

@export_group("Boost")
@export_range(1.0, 40.0, 0.5, "suffix:m/s") var speed: float = 20.0
## 0 = push along the floor; higher throws the ball up at this angle.
@export_range(0.0, 90.0, 1.0, "suffix:°") var launch_angle_degrees: float = 0.0:
	set(value):
		launch_angle_degrees = value
		_apply_look()
## Sound on a boost. Swap for any AudioStream, or clear it for none.
@export var boost_sound: AudioStream = preload("res://assets/audio/boost.wav")

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _panel: MeshInstance3D = $Panel
@onready var _sound_player: AudioStreamPlayer3D = $BoostSound


func _ready() -> void:
	# Own copies, so resizing one pad never changes another.
	_shape.shape = _shape.shape.duplicate()
	_panel.mesh = _panel.mesh.duplicate()
	_apply_look()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)


## Direction and speed a launcher throws the ball with.
func get_launch_velocity() -> Vector3:
	return (global_basis * Basis(Vector3.RIGHT, deg_to_rad(launch_angle_degrees)) * Vector3.FORWARD).normalized() * speed


func _on_body_entered(body: Node3D) -> void:
	if not body is Ball:
		return
	var ball := body as Ball
	var boost: Vector3 = get_launch_velocity()
	if launch_angle_degrees > 0.0:
		ball.linear_velocity = boost
	else:
		var forward: Vector3 = boost.normalized()
		var missing: float = speed - ball.linear_velocity.dot(forward)
		if missing <= 0.0:
			return
		ball.linear_velocity += forward * missing
	# Spin to match, or friction would eat part of the boost.
	ball.angular_velocity = global_basis.y.normalized().cross(ball.linear_velocity) / ball.ball_radius
	if boost_sound != null:
		_sound_player.stream = boost_sound
		_sound_player.play()
	ball.boosted.emit()
	boosted.emit(ball)


func _apply_look() -> void:
	if not is_node_ready():
		return
	(_shape.shape as BoxShape3D).size = Vector3(width, 1.0, length)
	(_panel.mesh as PlaneMesh).size = Vector2(width, length)
	_panel.set_instance_shader_parameter(&"half_size", Vector2(width, length) * 0.5)
	_panel.set_instance_shader_parameter(&"launcher", 1.0 if launch_angle_degrees > 0.0 else 0.0)
