@tool
class_name LavaPool
extends Node3D
## Lava, from a small pool to a whole lake. The ball splashes into it, bobs up
## once and slowly sinks, while the camera watches from above. It is lost, which
## the FallZone inside reports to the level. icy_lake.tscn is the same with cold
## water.
## Origin: middle of the surface.

@export var size: Vector2 = Vector2(10.0, 10.0):
	set(value):
		size = value
		_apply_size()
## Which way the lava moves, along world X and Z: slowly on a lake, faster in a
## river. Only what it looks like.
@export var flow := Vector2(-0.25, -0.1):
	set(value):
		flow = value
		_apply_size()
## How far the ball dips in before it counts.
@export_range(0.0, 2.0, 0.05, "suffix:m") var burn_depth: float = 0.3
## How far down the lava goes. Where there's a room below, end it above its ceiling.
@export_range(0.5, 20.0, 0.1, "suffix:m") var depth: float = 4.3:
	set(value):
		depth = value
		_apply_size()

@export_group("Sinking")
## How long the ball takes to go under. Shorter than Level.fall_respawn_delay, or
## it isn't seen to the end.
@export_range(0.1, 5.0, 0.05, "suffix:s") var sink_time: float = 0.95
## How far down the middle of the ball goes in the first plunge.
@export_range(0.0, 2.0, 0.05, "suffix:m") var plunge_depth: float = 0.3
## How wide the ring on the surface gets.
@export_range(0.5, 10.0, 0.1, "suffix:m") var ripple_radius: float = 2.4

## How far above the surface the camera looks meanwhile, so that the ball shows
## below the message in the middle of the screen.
@export_range(0.0, 5.0, 0.1, "suffix:m") var view_height: float = 1.5

@export_group("Sound")
## As the ball falls in. Swap for any AudioStream, or clear it for none.
@export var splash_sound: AudioStream = preload("res://assets/audio/lava_splash.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var splash_volume_db: float = -6.0

## The ball while it goes under, for how long already, and the height it came in at.
var _sinking_ball: Ball
var _sink_elapsed: float = 0.0
var _caught_height: float = 0.0
var _ripple_tween: Tween

@onready var _surface: MeshInstance3D = $Surface
@onready var _fall_zone: FallZone = $FallZone if not Engine.is_editor_hint() else null
@onready var _ripple: MeshInstance3D = $Ripple
@onready var _splash: GPUParticles3D = $Splash
@onready var _sound_player: AudioStreamPlayer3D = $Splash/Sound


func _ready() -> void:
	add_to_group(StageBackdrop.SCENERY_GROUP)
	_surface.mesh = _surface.mesh.duplicate()  # its own size
	_apply_size()
	set_physics_process(false)
	if _fall_zone != null:
		_fall_zone.ball_fell.connect(_on_ball_fell)


func _physics_process(delta: float) -> void:
	_sink_elapsed += delta
	_sinking_ball.global_position.y = global_position.y + _get_sink_height(_sink_elapsed / sink_time)
	if _sink_elapsed >= sink_time:
		_let_go()


## Height of the ball's middle above the surface: 0 to 1 = from the splash to gone.
func _get_sink_height(progress: float) -> float:
	var under: float = -_sinking_ball.ball_radius - 0.15
	if progress < 0.2:
		return lerpf(_caught_height, -plunge_depth, ease(progress / 0.2, 0.4))
	if progress < 0.45:
		return lerpf(-plunge_depth, 0.0, smoothstep(0.2, 0.45, progress))
	return lerpf(0.0, under, smoothstep(0.45, 1.0, progress))


func _apply_size() -> void:
	if _surface == null:
		return
	(_surface.mesh as PlaneMesh).size = size
	_surface.set_instance_shader_parameter(&"flow", flow)
	if _fall_zone != null:
		_fall_zone.size = Vector3(size.x, depth - burn_depth, size.y)
		_fall_zone.position = Vector3.DOWN * (depth + burn_depth) * 0.5


func _on_ball_fell(ball: Ball) -> void:
	_catch(ball)
	var at: Vector3 = to_local(ball.global_position)
	_splash.position = Vector3(at.x, 0.05, at.z)
	_splash.restart()
	if splash_sound != null:
		_sound_player.stream = splash_sound
		_sound_player.volume_db = splash_volume_db
		_sound_player.play()


## Stops the ball at the surface, to sink from there.
func _catch(ball: Ball) -> void:
	if ball.freeze:
		return  # something else already moves it
	_sinking_ball = ball
	_sink_elapsed = 0.0
	_caught_height = ball.global_position.y - global_position.y
	ball.hold_still()
	ball.teleported.connect(_let_go, CONNECT_ONE_SHOT)
	set_physics_process(true)
	_show_ripple(ball.global_position)
	var level: Level = Level.find_around(self)
	if level != null and level.camera_rig != null:
		level.camera_rig.lowest_height = global_position.y + view_height


## It's gone, or already back on the stage.
func _let_go() -> void:
	if _sinking_ball != null and _sinking_ball.teleported.is_connected(_let_go):
		_sinking_ball.teleported.disconnect(_let_go)
	_sinking_ball = null
	set_physics_process(false)


func _show_ripple(at: Vector3) -> void:
	_ripple.position = to_local(at) * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.08
	_ripple.scale = Vector3(0.6, 1.0, 0.6)
	_ripple.show()
	if _ripple_tween != null:
		_ripple_tween.kill()
	_ripple_tween = create_tween().set_parallel()
	_ripple_tween.tween_property(_ripple, "scale", Vector3(ripple_radius, 0.2, ripple_radius), sink_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_ripple_tween.chain().tween_callback(_ripple.hide)
