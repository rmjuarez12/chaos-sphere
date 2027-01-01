class_name GolemRocks
extends Node3D
## Burning rocks that the LavaGolem's rage shakes loose from the roof. A mark on the
## floor fills up where each one comes down, and there it breaks. Whom it hits is up
## to the golem. Origin: on the floor.

const MARK: Shader = preload("res://shaders/golem_mark.gdshader")
const ROCK: Material = preload("res://materials/bosses/golem_rock.tres")
const FALL_TIME: float = 0.3

@export_range(0.2, 5.0, 0.05, "suffix:m") var radius: float = 1.0
## From the first sign of the mark to the crash.
@export_range(0.3, 5.0, 0.05, "suffix:s") var warning_time: float = 1.5
@export_range(1.0, 50.0, 0.5, "suffix:m") var fall_height: float = 17.0
@export var crash_sound: AudioStream = preload("res://assets/audio/golem_slam.wav")


class Rock:
	var place: Vector3
	var age: float = 0.0
	var body: MeshInstance3D
	var mark: MeshInstance3D
	var has_crashed: bool = false


## It came down here.
signal crashed(place: Vector3)

var _rocks: Array[Rock] = []
var _mark_paint := ShaderMaterial.new()
var _chips: Array[CPUParticles3D] = []
var _next_chips: int = 0
var _crash := AudioStreamPlayer3D.new()


func _init() -> void:
	_mark_paint.shader = MARK


func _ready() -> void:
	_crash.bus = &"Sounds"
	_crash.unit_size = 14.0
	_crash.max_distance = 90.0
	_crash.volume_db = -7.0
	add_child(_crash)
	for _i in 3:
		var chips := CPUParticles3D.new()
		var chip := BoxMesh.new()
		chip.size = Vector3(0.34, 0.28, 0.3)
		chip.material = ROCK
		chips.mesh = chip
		chips.emitting = false
		chips.one_shot = true
		chips.explosiveness = 1.0
		chips.amount = 12
		chips.lifetime = 0.7
		chips.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		chips.emission_sphere_radius = 0.5
		chips.direction = Vector3.UP
		chips.spread = 70.0
		chips.initial_velocity_min = 4.0
		chips.initial_velocity_max = 8.0
		chips.gravity = Vector3.DOWN * 22.0
		chips.scale_amount_min = 0.5
		chips.scale_amount_max = 1.3
		add_child(chips)
		_chips.append(chips)


func drop(place: Vector3) -> void:
	var rock := Rock.new()
	rock.place = place * Vector3(1.0, 0.0, 1.0)
	rock.body = MeshInstance3D.new()
	var r: float = radius * 0.95
	rock.body.mesh = RockHull.create_mesh(RockHull.outline_corners([Vector4(r * 0.6, r * 0.6, 0.0, -r), Vector4(r, r, 0.0, -r * 0.35),
		Vector4(r * 0.95, r, 0.0, r * 0.4), Vector4(r * 0.5, r * 0.5, 0.0, r)] as Array[Vector4],
		Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), 0.2, _rocks.size() + 5), ROCK)
	rock.body.hide()
	add_child(rock.body)
	rock.body.set_instance_shader_parameter(&"heat", 1.0)
	rock.mark = MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * radius * 2.3
	disc.material = _mark_paint
	rock.mark.mesh = disc
	rock.mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rock.mark)
	# A bit higher each, or two that overlap would flicker.
	rock.mark.position = rock.place + Vector3.UP * (0.06 + 0.008 * (_rocks.size() % 5))
	_rocks.append(rock)


func clear() -> void:
	for rock: Rock in _rocks:
		rock.body.queue_free()
		rock.mark.queue_free()
	_rocks.clear()


## How far a place is from the edge of the closest mark; less than 0 = in it.
func get_distance(place: Vector3) -> float:
	var nearest: float = INF
	for rock: Rock in _rocks:
		if not rock.has_crashed:
			nearest = minf(nearest, (rock.place - place * Vector3(1.0, 0.0, 1.0)).length() - radius)
	return nearest


func advance(delta: float) -> void:
	for i: int in range(_rocks.size() - 1, -1, -1):
		var rock: Rock = _rocks[i]
		rock.age += delta
		var fall: float = clampf((rock.age - warning_time + FALL_TIME) / FALL_TIME, 0.0, 1.0)
		rock.body.visible = fall > 0.0
		rock.body.position = rock.place + Vector3.UP * (fall_height * (1.0 - fall * fall) + radius * 0.7)
		rock.body.rotation = Vector3(rock.age * 3.0, rock.age * 2.0, 0.0)
		rock.mark.set_instance_shader_parameter(&"filled", clampf(rock.age / warning_time, 0.0, 1.0))
		if fall >= 1.0:
			_break(rock)
			_rocks.remove_at(i)


func _break(rock: Rock) -> void:
	rock.has_crashed = true
	rock.body.queue_free()
	rock.mark.queue_free()
	var chips: CPUParticles3D = _chips[_next_chips]
	_next_chips = (_next_chips + 1) % _chips.size()
	chips.position = rock.place + Vector3.UP * 0.4
	chips.restart()
	_crash.position = rock.place
	if crash_sound != null:
		_crash.stream = crash_sound
		_crash.pitch_scale = 1.7
		_crash.play()
	crashed.emit(rock.place)
