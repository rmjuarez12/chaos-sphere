@tool
class_name FallingIcicle
extends Bumper
## Giant icicle that crashes down in front of the ball: a shadow grows where it
## will land, then it falls and stays stuck in the floor. Hitting it, or being
## hit by it, is like touching a bumper. After a respawn it's up there again.
## Origin: where it lands, on the floor.

const FALL_TIME: float = 0.22

@export_group("Fall")
## It comes loose when the ball gets this close.
@export_range(1.0, 80.0, 0.5, "suffix:m") var trigger_distance: float = 18.0
## How long the shadow warns before it falls.
@export_range(0.1, 5.0, 0.05, "suffix:s") var warning_time: float = 0.7
@export_range(1.0, 50.0, 0.5, "suffix:m") var fall_height: float = 14.0
## Empty = none.
@export var land_sound: AudioStream = preload("res://assets/audio/ice_break.wav")

var has_landed: bool = false

var _ball: Ball
## Since it came loose; below 0 = not yet.
var _time: float = -1.0
var _post_shape: CollisionShape3D

@onready var _shadow: MeshInstance3D = $Shadow
@onready var _chips: CPUParticles3D = $Chips


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	var level: Node = owner
	_ball = level.find_child("Ball", false) as Ball if level != null else null
	if _ball != null:
		_ball.teleported.connect(reset)
	reset()


## Back up where it can't be seen.
func reset() -> void:
	has_landed = false
	_time = -1.0
	_post_shape.set_deferred(&"disabled", true)
	_spikes.hide()
	_shadow.hide()


func come_loose() -> void:
	if _time < 0.0:
		_time = 0.0
		_shadow.show()


func _physics_process(delta: float) -> void:
	if has_landed:
		super(delta)
		return
	if _time < 0.0:
		if _ball != null and _ball.global_position.distance_to(global_position) < trigger_distance:
			come_loose()
		return
	_time += delta
	var fall: float = clampf((_time - warning_time) / FALL_TIME, 0.0, 1.0)
	_shadow.scale = Vector3.ONE * lerpf(0.3, 1.0, clampf(_time / warning_time, 0.0, 1.0))
	_spikes.visible = fall > 0.0
	_spikes.position = _middle() + Vector3.UP * fall_height * (1.0 - fall * fall)
	if fall >= 1.0:
		_land()


func _land() -> void:
	has_landed = true
	_post_shape.set_deferred(&"disabled", false)
	_shadow.hide()
	_chips.restart()
	if land_sound != null:
		_sound_player.stream = land_sound
		_sound_player.volume_db = -8.0
		_sound_player.pitch_scale = 0.8
		_sound_player.play()


func _build_iron_ball() -> void:
	_post_shape = _generated_nodes[0] as CollisionShape3D


## Three icicles grown together, points down.
func _build_spikes() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in [[Vector3.ZERO, 1.0, 1.0], [Vector3(0.5, 0.15, 0.2), 0.55, 0.7], [Vector3(-0.4, 0.2, -0.35), 0.6, 0.6]]:
		var cone := CylinderMesh.new()
		cone.top_radius = radius * part[1]
		cone.bottom_radius = radius * 0.3 * part[1]
		cone.height = height * part[2]
		cone.radial_segments = 7
		cone.rings = 1
		MeshBuilder.append(surface, cone, Transform3D(Basis.IDENTITY, Vector3(0.0, cone.height * 0.5, 0.0) + part[0] * radius - _middle()))
	_spikes = MeshInstance3D.new()
	_spikes.mesh = surface.commit()
	_spikes.mesh.surface_set_material(0, _material())
	_spikes.position = _middle()
	_add_generated(_spikes)


func _default_material() -> Material:
	return preload("res://materials/stages/icicle.tres")
