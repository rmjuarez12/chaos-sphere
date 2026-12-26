class_name TopplingTrunk
extends Node3D
## Hollow trunk that stands on the far side of an abyss and topples over as the ball
## comes near, so that it becomes a bridge to roll through. A TreeCollapse makes it fall.
## Origin: the middle of the far end of the bridge, on its floor; it comes down
## toward local +Z, where the ball comes from. The trunk is the child "Trunk", which
## runs from its near end to the origin.

signal landed

## It begins to fall when the ball is this far from its near end, along the way.
@export_range(1.0, 100.0, 0.5, "suffix:m") var trigger_distance: float = 26.0
## How steeply it stands at first.
@export_range(10.0, 90.0, 1.0, "suffix:°") var standing_degrees: float = 80.0
@export_range(0.1, 5.0, 0.05, "suffix:s") var fall_time: float = 1.3
## Swap for any AudioStream, or clear it for none.
@export var land_sound: AudioStream = preload("res://assets/audio/golem_slam.wav")

var has_fallen: bool = false
var is_falling: bool = false

var _time: float = 0.0

@onready var trunk: StagePiece = $Trunk
@onready var lying: Transform3D = trunk.transform
@onready var _dust: GPUParticles3D = $Dust
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_dust.position = lying.origin
	restore()


func drop() -> void:
	if has_fallen or is_falling:
		return
	is_falling = true
	_time = 0.0
	# It doesn't push the ball around on its way down.
	trunk.collision_layer = 0
	set_physics_process(true)


func restore() -> void:
	set_physics_process(false)
	is_falling = false
	has_fallen = false
	trunk.collision_layer = StagePiece.STAGE_LAYER
	pose(1.0)
	trunk.reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_time += delta
	var share: float = clampf(_time / fall_time, 0.0, 1.0)
	pose(1.0 - share * share * share)
	if share >= 1.0:
		set_physics_process(false)
		is_falling = false
		has_fallen = true
		trunk.collision_layer = StagePiece.STAGE_LAYER
		_dust.restart()
		if land_sound != null:
			_sound_player.stream = land_sound
			_sound_player.play()
		landed.emit()


## 1 = it stands, 0 = it lies there.
func pose(standing: float) -> void:
	trunk.transform = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(standing_degrees) * standing), Vector3.ZERO) * lying
