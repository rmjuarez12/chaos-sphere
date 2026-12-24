@tool
class_name LavaPool
extends Node3D
## Lava, from a small pool to a whole lake. The ball splashes into it and is
## lost, which the FallZone inside reports to the level.
## Origin: middle of the surface.

@export var size: Vector2 = Vector2(10.0, 10.0):
	set(value):
		size = value
		_apply_size()
## How far the ball dips in before it counts.
@export_range(0.0, 2.0, 0.05, "suffix:m") var burn_depth: float = 0.3

@export_group("Sound")
## As the ball falls in. Swap for any AudioStream, or clear it for none.
@export var splash_sound: AudioStream = preload("res://assets/audio/lava_splash.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var splash_volume_db: float = -6.0

@onready var _surface: MeshInstance3D = $Surface
@onready var _fall_zone: FallZone = $FallZone if not Engine.is_editor_hint() else null
@onready var _splash: GPUParticles3D = $Splash
@onready var _sound_player: AudioStreamPlayer3D = $Splash/Sound


func _ready() -> void:
	add_to_group(StageBackdrop.SCENERY_GROUP)
	_surface.mesh = _surface.mesh.duplicate()  # its own size
	_apply_size()
	if _fall_zone != null:
		_fall_zone.ball_fell.connect(_on_ball_fell)


func _apply_size() -> void:
	if _surface == null:
		return
	(_surface.mesh as PlaneMesh).size = size
	if _fall_zone != null:
		_fall_zone.size = Vector3(size.x, 4.0, size.y)
		_fall_zone.position = Vector3.DOWN * (burn_depth + 2.0)


func _on_ball_fell(ball: Ball) -> void:
	var at: Vector3 = to_local(ball.global_position)
	_splash.position = Vector3(at.x, 0.05, at.z)
	_splash.restart()
	if splash_sound != null:
		_sound_player.stream = splash_sound
		_sound_player.volume_db = splash_volume_db
		_sound_player.play()
