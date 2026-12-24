@tool
class_name ThinIce
extends StagePiece
## Ice that can't carry the ball for long. It cracks in three steps while the
## ball is on it and then breaks. Getting off stops the cracking, but what's
## cracked stays cracked. It freezes over again a little after breaking, so the
## way is never gone for good. After a respawn it's whole again.
## Also a way down: put a piece over a lower floor.
## Origin: centre of the top surface.

## Emitted when it gives way.
signal broken

const CRACK_STEPS: int = 3

@export var size: Vector2 = Vector2(3.0, 3.0):
	set(value):
		size = value
		queue_rebuild()
@export_range(0.1, 5.0, 0.05, "suffix:m") var thickness: float = 0.25:
	set(value):
		thickness = value
		queue_rebuild()

@export_group("Breaking")
## How long it carries the ball, all visits added up.
@export_range(0.1, 10.0, 0.05, "suffix:s") var hold_time: float = 1.5
## Time until it's frozen over again. It waits longer if the ball is in the way.
@export_range(0.1, 30.0, 0.1, "suffix:s") var return_delay: float = 3.0

@export_group("Sounds")
## Played at each step of cracking, a little higher every time. Empty = none.
@export var crack_sound: AudioStream = preload("res://assets/audio/ice_crack.wav")
## Empty = none.
@export var break_sound: AudioStream = preload("res://assets/audio/ice_break.wav")

var is_broken: bool = false

var _time_carried: float = 0.0
var _time_to_return: float = 0.0
var _trigger: Area3D
var _shape: CollisionShape3D
var _mesh: MeshInstance3D

@onready var _sound_player: AudioStreamPlayer3D = $Sound
@onready var _pieces: CPUParticles3D = $Pieces


func _ready() -> void:
	super()
	set_physics_process(not Engine.is_editor_hint())
	if not Engine.is_editor_hint() and owner != null:
		var ball := owner.find_child("Ball", false) as Ball
		if ball != null:
			ball.teleported.connect(_freeze_over)


## How cracked it is: 0 = whole, CRACK_STEPS = about to break.
func get_crack_step() -> int:
	if _time_carried <= 0.0:
		return 0
	return mini(1 + int(_time_carried / hold_time * CRACK_STEPS), CRACK_STEPS)


func _build() -> void:
	var box := Vector3(size.x, thickness, size.y)
	_mesh = _add_box(box, Transform3D(Basis.IDENTITY, Vector3.DOWN * thickness * 0.5))
	_shape = _generated_nodes[0] as CollisionShape3D
	# Reaches from inside the ice to just above it: feels the ball resting on
	# top, and one that would be trapped when it freezes over.
	_trigger = Area3D.new()
	_trigger.collision_layer = 0
	_trigger.collision_mask = 1  # the ball
	_trigger.monitorable = false
	var trigger_box := BoxShape3D.new()
	trigger_box.size = box + Vector3.UP * 0.1
	var trigger_shape := CollisionShape3D.new()
	trigger_shape.shape = trigger_box
	trigger_shape.position = Vector3.DOWN * (thickness * 0.5 - 0.05)
	_trigger.add_child(trigger_shape)
	_add_generated(_trigger)


func _physics_process(delta: float) -> void:
	if is_broken:
		_time_to_return -= delta
		if _time_to_return <= 0.0 and not _trigger.has_overlapping_bodies():
			_freeze_over()
	elif _trigger.has_overlapping_bodies():
		var step: int = get_crack_step()
		if step == 0:
			_mesh.set_instance_shader_parameter(&"crack_from", _trigger.get_overlapping_bodies()[0].global_position)
		_time_carried += delta
		if _time_carried >= hold_time:
			_break()
		elif get_crack_step() != step:
			_show_cracks()
			_play(crack_sound, 0.9 + 0.12 * get_crack_step())


func _break() -> void:
	is_broken = true
	_time_to_return = return_delay
	_shape.disabled = true
	_mesh.hide()
	_pieces.emission_box_extents = Vector3(size.x * 0.45, 0.05, size.y * 0.45)
	_pieces.restart()
	_play(break_sound, 1.0)
	broken.emit()


func _freeze_over() -> void:
	is_broken = false
	_time_carried = 0.0
	_shape.disabled = false
	_show_cracks()
	_mesh.show()
	_mesh.scale = Vector3(0.2, 1.0, 0.2)
	create_tween().tween_property(_mesh, "scale", Vector3.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_cracks() -> void:
	_mesh.set_instance_shader_parameter(&"crack_step", float(get_crack_step()))


func _play(sound: AudioStream, pitch: float) -> void:
	if sound == null:
		return
	_sound_player.stream = sound
	_sound_player.pitch_scale = pitch
	_sound_player.play()
