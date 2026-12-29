@tool
class_name FallingTimber
extends StagePiece
## Broken piece of a giant tree that crashes down on the way ahead of the ball, and
## stays there as an obstacle to get around. A TreeCollapse makes it fall, early
## enough to have landed long before the ball gets there.
## Origin: where the middle of it ends up, on the floor. It lies along local X.

signal landed

const FALL_SPEED_UP: float = 15.0
## Deeper than this it's out of sight.
const DEEPEST: float = 70.0

@export_range(0.5, 20.0, 0.05, "suffix:m") var length: float = 3.0:
	set(value):
		length = value
		queue_rebuild()
@export_range(0.2, 5.0, 0.05, "suffix:m") var radius: float = 0.9:
	set(value):
		radius = value
		queue_rebuild()

@export_group("Fall")
## It begins to fall when the ball is this far away, along the way.
@export_range(1.0, 60.0, 0.5, "suffix:m") var trigger_distance: float = 19.0
@export_range(1.0, 60.0, 0.5, "suffix:m") var drop_height: float = 16.0
@export_range(0.1, 5.0, 0.05, "suffix:s") var drop_time: float = 0.7

@export_group("Look")
@export var end_material: Material = preload("res://materials/stages/log_wood.tres"):
	set(value):
		end_material = value
		queue_rebuild()
## Swap for any AudioStream, or clear it for none.
@export var land_sound: AudioStream = preload("res://assets/audio/golem_slam.wav")

var has_fallen: bool = false
var is_falling: bool = false
## The floor below it is gone.
var is_sinking: bool = false

var _time: float = 0.0
## Where it began to sink.
var _rest_sinking: Transform3D

@onready var _rest: Transform3D = transform
@onready var _dust: GPUParticles3D = $Dust
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	super()
	set_physics_process(false)
	if not Engine.is_editor_hint():
		restore()


func drop() -> void:
	if has_fallen or is_falling:
		return
	is_falling = true
	_time = 0.0
	_place()
	show()
	reset_physics_interpolation()
	set_physics_process(true)


## Down into the depths, with the floor it lies on.
func fall_away() -> void:
	if is_sinking or not visible:
		return
	is_falling = false
	is_sinking = true
	_time = 0.0
	_rest_sinking = transform
	collision_layer = 0
	set_physics_process(true)


## Gone again, up in the tree.
func restore() -> void:
	set_physics_process(false)
	is_falling = false
	is_sinking = false
	has_fallen = false
	transform = _rest
	collision_layer = 0
	hide()


func _physics_process(delta: float) -> void:
	_time += delta
	if is_sinking:
		var depth: float = FALL_SPEED_UP * 0.5 * _time * _time
		transform = Transform3D(_rest_sinking.basis, _rest_sinking.origin + Vector3.DOWN * depth)
		if depth > DEEPEST:
			set_physics_process(false)
			hide()
		return
	_place()
	if _time >= drop_time:
		_land()


func _place() -> void:
	var share: float = clampf(_time / drop_time, 0.0, 1.0)
	var up: float = drop_height * (1.0 - share * share)
	transform = Transform3D(_rest.basis * Basis(Vector3.BACK, (1.0 - share) * 1.1), _rest.origin + Vector3.UP * up)


func _land() -> void:
	set_physics_process(false)
	is_falling = false
	has_fallen = true
	transform = _rest
	collision_layer = STAGE_LAYER
	_dust.restart()
	if land_sound != null:
		_sound_player.stream = land_sound
		_sound_player.play()
	landed.emit()


func _build() -> void:
	var across := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.UP * radius)
	_add_cylinder(radius, length, across)
	# The broken wood at both ends, with some splinters.
	for side: float in [-1.0, 1.0]:
		var cut := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = radius * 0.86
		disc.bottom_radius = radius * 0.86
		disc.height = 0.06
		disc.material = end_material
		cut.mesh = disc
		cut.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * length * 0.5, radius, 0.0))
		_add_generated(cut)


func _default_material() -> Material:
	return preload("res://materials/stages/log_bark.tres")
