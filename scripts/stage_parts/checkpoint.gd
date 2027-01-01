@tool
class_name Checkpoint
extends Area3D
## Glowing line across the path, between two crystals. Rolling through it saves the player's place;
## the level then respawns the ball here instead of at the start.
## It only reports the ball and shows whether it's active; the level owns the rules.
## Origin: middle of the line, on the floor. The ball respawns here, looking along
## local -Z turned by respawn_turn_degrees.

signal reached(checkpoint: Checkpoint)

## Length of the line (local X). Cover the whole path so it can't be missed.
@export_range(1.0, 50.0, 0.1, "suffix:m") var width: float = 4.0:
	set(value):
		width = value
		_apply_size()
## How high above the line it still counts. Taller where the ball can come flying.
@export_range(1.0, 60.0, 0.5, "suffix:m") var height: float = 4.0:
	set(value):
		height = value
		_apply_size()
## Which way the camera faces after respawning here (positive = left).
@export_range(-180.0, 180.0, 1.0, "suffix:°") var respawn_turn_degrees: float = 0.0
## A respawn here gives back the time that was left on arrival, but at least
## this much, so arriving late can't ruin the rest of the run.
@export_range(0.0, 600.0, 1.0, "suffix:s") var min_time: float = 30.0

@export_group("Look")
@export var idle_color: Color = Color(1.0, 0.6, 0.15)
@export var active_color: Color = Color(0.25, 0.75, 1.0)
## Turns the crystals spin when it activates.
@export_range(0.0, 10.0, 0.5) var crystal_turns: float = 2.0
@export_range(0.0, 5.0, 0.05, "suffix:s") var crystal_duration: float = 0.9
## Sound when it activates. Swap for any AudioStream, or clear it for none.
@export var activate_sound: AudioStream = preload("res://assets/audio/checkpoint.wav")

var is_reached: bool = false
## Doesn't count while locked. Set by the level: a gate before it is closed.
var is_locked: bool = false

var _line_material: ShaderMaterial
var _crystal_material: ShaderMaterial
var _crystal_tween: Tween

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _line: MeshInstance3D = $Line
@onready var _left_post: Node3D = $LeftPost
@onready var _right_post: Node3D = $RightPost
@onready var _crystals: Array[Node3D] = [$LeftPost/Crystal, $RightPost/Crystal]
@onready var _sound_player: AudioStreamPlayer3D = $ActivateSound


func _ready() -> void:
	# Own copies, so checkpoints never recolour or resize each other.
	_line_material = _line.mesh.surface_get_material(0).duplicate()
	_line.material_override = _line_material
	var facet: MeshInstance3D = _crystals[0].get_child(0)
	_crystal_material = facet.mesh.surface_get_material(0).duplicate()
	for crystal: Node3D in _crystals:
		for part: MeshInstance3D in crystal.get_children():
			part.material_override = _crystal_material
	_line.mesh = _line.mesh.duplicate()
	_shape.shape = _shape.shape.duplicate()
	_apply_size()
	_apply_color()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)


## Back to not reached (the stage starts over).
func reset() -> void:
	is_reached = false
	_apply_color()


## Where a ball of the given radius respawns.
func get_respawn_transform(ball_radius: float) -> Transform3D:
	return Transform3D(global_basis * Basis(Vector3.UP, deg_to_rad(respawn_turn_degrees)),
		global_position + Vector3.UP * ball_radius)


func _on_body_entered(body: Node3D) -> void:
	if is_reached or is_locked or not body is Ball:
		return
	is_reached = true
	_apply_color()
	_spin_crystals()
	if activate_sound != null:
		_sound_player.stream = activate_sound
		_sound_player.play()
	reached.emit(self)


func _apply_color() -> void:
	var color: Color = active_color if is_reached else idle_color
	_line_material.set_shader_parameter(&"color", color)
	_crystal_material.set_shader_parameter(&"color", color)
	_crystal_material.set_shader_parameter(&"glow_color", color)


## They pop up in size and spin down.
func _spin_crystals() -> void:
	if _crystal_tween != null:
		_crystal_tween.kill()
	_crystal_tween = create_tween().set_parallel()
	for crystal: Node3D in _crystals:
		crystal.rotation.y = 0.0
		crystal.scale = Vector3.ONE * 1.8
		_crystal_tween.tween_property(crystal, "rotation:y", crystal_turns * TAU, crystal_duration) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_crystal_tween.tween_property(crystal, "scale", Vector3.ONE, crystal_duration) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _apply_size() -> void:
	if not is_node_ready():
		return
	(_shape.shape as BoxShape3D).size = Vector3(width, height, (_shape.shape as BoxShape3D).size.z)
	_shape.position.y = height * 0.5
	(_line.mesh as BoxMesh).size.x = width
	_left_post.position.x = -width * 0.5
	_right_post.position.x = width * 0.5
