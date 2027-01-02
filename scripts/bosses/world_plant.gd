class_name WorldPlant
extends Node3D
## Carnivorous plant from the third world that grows out of a patch of light on the floor of
## the Warden's hall: a bud comes up, spreads its leaves and opens, trembles and snaps shut
## (see SnappingPlant). Shut, it swells and spits a seed at the ball, and then it shrinks
## back into the light.
## What its bite does to the ball, the Level hears from the plant itself.

signal bitten
## It spits a seed, from where it is.
signal spat(plant: WorldPlant)

const PLANT: PackedScene = preload("res://scenes/stage_parts/snapping_plant.tscn")
const RADIUS: float = 1.9
const SPROUT_TIME: float = 0.7
const SINK_TIME: float = 0.55
## From its bite until it spits; it swells before.
const SPIT_TIME: float = 0.55
const GLOW: Color = Color(0.55, 1.0, 0.35, 0.55)

## From its first leaf until its jaws tremble, until they snap, and until it sinks.
@export_range(0.1, 5.0, 0.05, "suffix:s") var open_time: float = 0.75
@export_range(0.1, 5.0, 0.05, "suffix:s") var warning_time: float = 0.6
@export_range(0.1, 5.0, 0.05, "suffix:s") var shut_time: float = 1.0

var is_up: bool = false
## Off = it only bites.
var has_seed: bool = true

var _time: float = 0.0
var _has_spat: bool = false
var _plant: SnappingPlant = PLANT.instantiate()
var _light := MeshInstance3D.new()


func _ready() -> void:
	_plant.radius = RADIUS
	_plant.has_solid_jaws = false
	_plant.open_time = open_time
	_plant.warning_time = warning_time
	# It's gone before it would open again.
	_plant.shut_time = shut_time + SINK_TIME + 1.0
	_plant.spit_speed = 3.0
	_plant.spit_up_speed = 7.5
	_plant.bitten.connect(func(_ball: Ball) -> void: bitten.emit())
	# Clear of the light below it.
	_plant.position.y = 0.03
	add_child(_plant)
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS * 1.2
	disc.bottom_radius = disc.top_radius
	disc.height = 0.02
	disc.radial_segments = 40
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = GLOW
	disc.material = glow
	_light.mesh = disc
	_light.position.y = 0.015
	_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_light)
	stop()


## `place`: on the floor of the hall, whose middle is this node's parent's.
func sprout(place: Vector3) -> void:
	_time = 0.0
	is_up = true
	# It spits the ball out along the rail, never over it.
	var out: Vector3 = place.normalized() if place.length() > 0.1 else Vector3.RIGHT
	transform = Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), place)
	_plant.growth = 0.0
	_plant.swelling = 0.0
	_plant.start_over()
	_plant.set_physics_process(true)
	_has_spat = false
	_show_light()
	show()
	reset_physics_interpolation()


func stop() -> void:
	is_up = false
	position.y = -10.0
	_plant.set_physics_process(false)
	_plant.start_over()
	hide()


## How far a place in the hall is from being bitten `ahead` seconds from now; INF = no
## danger there.
func get_distance(place: Vector3, ahead: float = 0.0) -> float:
	var left: float = open_time + warning_time - _time - ahead
	if not is_up or left > 0.15 or left < -0.15:
		return INF
	return (place - position * Vector3(1.0, 0.0, 1.0)).length() - RADIUS + 0.25


## `can_hurt`: or else it snaps at nothing.
func advance(delta: float, can_hurt: bool) -> void:
	if not is_up:
		return
	_time += delta
	_plant.can_bite = can_hurt
	var shut: float = _time - open_time - warning_time
	var sinking: float = shut - shut_time
	_plant.growth = clampf(_time / SPROUT_TIME, 0.0, 1.0) if sinking < 0.0 else clampf(1.0 - sinking / SINK_TIME, 0.0, 1.0)
	_plant.swelling = 0.0
	if has_seed and shut > 0.0:
		# Slowly bigger, and back at once.
		_plant.swelling = smoothstep(SPIT_TIME - 0.4, SPIT_TIME, shut) * (1.0 - smoothstep(SPIT_TIME, SPIT_TIME + 0.12, shut))
		if shut >= SPIT_TIME and not _has_spat:
			_has_spat = true
			spat.emit(self)
	_show_light()
	if sinking >= SINK_TIME:
		stop()


## It spreads before the bud comes up, and closes behind it.
func _show_light() -> void:
	var left: float = open_time + warning_time + shut_time + SINK_TIME - _time
	var size: float = minf(smoothstep(0.0, 0.25, _time), smoothstep(0.0, 0.3, left))
	_light.scale = Vector3(maxf(size, 0.01), 1.0, maxf(size, 0.01))
