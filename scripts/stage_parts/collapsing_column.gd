class_name CollapsingColumn
extends Node3D
## Column at the wall of a tunnel that topples over in front of the ball. It shakes
## first, then its top crashes into the opposite wall and stays there: the way is
## blocked at its foot, and free under its other end. After a respawn it stands again.
## Origin: its foot. It falls toward local +X.

signal landed

## From its foot to its top: enough to reach the opposite wall.
@export_range(1.0, 40.0, 0.1, "suffix:m") var height: float = 7.4
## It begins to shake when the ball is this close.
@export_range(1.0, 80.0, 0.5, "suffix:m") var trigger_distance: float = 25.0
@export_range(0.0, 5.0, 0.05, "suffix:s") var warning_time: float = 0.5
@export_range(0.1, 5.0, 0.05, "suffix:s") var fall_time: float = 0.75
## How far it leans in the end.
@export_range(10.0, 90.0, 0.5, "suffix:°") var lean_degrees: float = 57.0
## How far across the way it's too low to roll under, from its foot.
@export_range(0.1, 10.0, 0.1, "suffix:m") var blocked_width: float = 2.2
@export_range(0.0, 1.0, 0.01, "suffix:m") var landing_shake: float = 0.12
## Swap for any AudioStream, or clear it for none.
@export var crack_sound: AudioStream = preload("res://assets/audio/tile_crumble.wav")
@export var land_sound: AudioStream = preload("res://assets/audio/golem_slam.wav")

var has_fallen: bool = false
var is_falling: bool = false

var _time: float = 0.0
var _ball: Ball
var _level: Level

@onready var column: ForgeColumn = $Column
@onready var _dust: GPUParticles3D = $Dust
@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_level = Level.find_around(self)
	_ball = _level.ball if _level != null else null
	if _ball != null:
		_ball.teleported.connect(restore)
	column.height = height
	_dust.position = Basis(Vector3.BACK, -deg_to_rad(lean_degrees)) * Vector3.UP * height * 0.9
	restore()


func drop() -> void:
	if has_fallen or is_falling:
		return
	is_falling = true
	_time = 0.0
	# It doesn't push the ball around on its way down.
	column.collision_layer = 0
	_play(crack_sound)


func restore() -> void:
	is_falling = false
	has_fallen = false
	column.collision_layer = StagePiece.STAGE_LAYER
	column.transform = Transform3D.IDENTITY


func _physics_process(delta: float) -> void:
	if not is_falling:
		if not has_fallen and _ball != null and _ball.global_position.distance_to(global_position) < trigger_distance:
			drop()
		return
	_time += delta
	if _time < warning_time:
		column.position = Vector3(randf_range(-0.06, 0.06), 0.0, randf_range(-0.06, 0.06))
		return
	var share: float = clampf((_time - warning_time) / fall_time, 0.0, 1.0)
	column.transform = Transform3D(Basis(Vector3.BACK, -deg_to_rad(lean_degrees) * share * share * share), Vector3.ZERO)
	if share >= 1.0:
		_land()


func _land() -> void:
	is_falling = false
	has_fallen = true
	column.collision_layer = StagePiece.STAGE_LAYER
	_dust.restart()
	_play(land_sound)
	if _level != null and _level.camera_rig != null:
		_level.camera_rig.shake(landing_shake, 0.3)
	landed.emit()


func _play(sound: AudioStream) -> void:
	if sound == null:
		return
	_sound_player.stream = sound
	_sound_player.play()
