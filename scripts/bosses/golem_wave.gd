class_name GolemWave
extends MeshInstance3D
## Shockwave of a boss: a ring that runs outward from where the fist of the LavaGolem or
## the sword of the Warden came down, with three gaps to roll through. Whom it hits is up
## to the boss. It's made of magma unless it gets other colors.
## Origin: where it starts, on the floor.

const SHADER: Shader = preload("res://shaders/golem_wave.gdshader")
const STEPS_AROUND: int = 144
const STEPS_ACROSS: int = 8
## Until the player knows where to go.
const REACTION_TIME: float = 0.45

## How fast it runs.
@export_range(1.0, 30.0, 0.1, "suffix:m/s") var speed: float = 5.5
## It wells up before it sets off.
@export_range(0.0, 3.0, 0.05, "suffix:s") var swell_time: float = 0.6
@export_range(0.1, 10.0, 0.1, "suffix:m") var start_radius: float = 2.6
@export_range(0.1, 5.0, 0.05, "suffix:m") var width: float = 1.6
@export_range(0.1, 5.0, 0.05, "suffix:m") var height: float = 1.25
## Of a gap, where the wave meets the ball.
@export_range(0.5, 10.0, 0.1, "suffix:m") var gap_width: float = 3.6
## How fast a ball has to go to make it to the gap in time. It lies further to the side
## the later the wave gets there; right next to the fist, the ball is almost in it.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var demanded_speed: float = 2.6

## Nothing left of it.
var is_over: bool = true
## The ball has been hit by this one.
var has_hit: bool = false

var _time: float = 0.0
var _gaps := Vector3.ZERO
var _gap_half: float = 0.4
var _floor_middle := Vector2.ZERO
var _floor_radius: float = 9.0
var _paint := ShaderMaterial.new()


func _init() -> void:
	_paint.shader = SHADER
	mesh = _create_mesh()
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


## From its foot to its crest.
func set_colors(foot: Color, low: Color, high: Color, crest: Color) -> void:
	var colors: Dictionary[StringName, Color] = {&"color_foot": foot, &"color_low": low, &"color_high": high, &"color_crest": crest}
	for key: StringName in colors:
		_paint.set_shader_parameter(key, Vector3(colors[key].r, colors[key].g, colors[key].b))


## `target`: the ball; `side`: which way around the nearest gap is, 1 or -1.
## Both it and `floor_middle` are seen from where the wave starts.
func start(target: Vector3, side: float, floor_middle: Vector3, floor_radius: float, side_radius: float) -> void:
	var gap: float = get_gap(target, side)
	_gaps = Vector3(gap, gap + TAU * 0.36, gap - TAU * 0.36)
	_gap_half = clampf(gap_width * 0.5 / _distance(target), deg_to_rad(13.0), deg_to_rad(42.0))
	_floor_middle = Vector2(floor_middle.x, floor_middle.z)
	_floor_radius = floor_radius
	_time = 0.0
	is_over = false
	has_hit = false
	show()
	_paint.set_shader_parameter(&"gaps", _gaps)
	_paint.set_shader_parameter(&"gap_half", _gap_half)
	_paint.set_shader_parameter(&"floor_middle", _floor_middle)
	_paint.set_shader_parameter(&"floor_radius", floor_radius)
	_paint.set_shader_parameter(&"side_radius", side_radius)
	_paint.set_shader_parameter(&"width", width)
	_paint.set_shader_parameter(&"height", height)
	_show()


## Which way the gap would lie (radians, 0 = +Z).
func get_gap(target: Vector3, side: float) -> float:
	var distance: float = _distance(target)
	var aside: float = gap_width * 0.5 - 0.6 + demanded_speed * maxf(get_arrival(distance) - REACTION_TIME, 0.0)
	return atan2(target.x, target.z) + side * minf(aside / distance, 1.5)


## Seconds from its start until it is this far out.
func get_arrival(distance: float) -> float:
	return swell_time + maxf(distance - start_radius, 0.0) / speed


func stop() -> void:
	is_over = true
	hide()


func advance(delta: float) -> void:
	if is_over:
		return
	_time += delta
	if get_radius() > _floor_middle.length() + _floor_radius + width:
		stop()
		return
	_show()


func get_radius() -> float:
	return start_radius + maxf(_time - swell_time, 0.0) * speed


## Over this place on the floor right now, and high enough to matter.
func is_over_place(place: Vector3, margin: float) -> bool:
	if is_over or _time < swell_time:
		return false
	return absf(_distance(place) - get_radius()) < width * 0.3 + margin and not is_in_gap(place, 0.0)


## `margin`: that far from both ends of the wave next to it (metres).
func is_in_gap(place: Vector3, margin: float) -> bool:
	var at: float = atan2(place.x, place.z)
	for gap: float in [_gaps.x, _gaps.y, _gaps.z]:
		if absf(angle_difference(at, gap)) < _gap_half - margin / _distance(place):
			return true
	return false


## How far a place is from being hit `ahead` seconds from now: INF = not by this one. In
## the way of the wave it counts how far it is into the gap.
func get_distance_ahead(place: Vector3, ahead: float, margin: float) -> float:
	var time: float = _time + ahead
	if is_over or time < swell_time:
		return INF
	var off: float = absf(_distance(place) - start_radius - (time - swell_time) * speed) - width * 0.3 - margin
	if off > 0.5:
		return off
	var at: float = atan2(place.x, place.z)
	for gap: float in [_gaps.x, _gaps.y, _gaps.z]:
		off = maxf(off, (_gap_half - absf(angle_difference(at, gap))) * _distance(place))
	return off


## It has run past this place.
func has_passed(place: Vector3) -> bool:
	return is_over or get_radius() > _distance(place) + width * 0.5 + 0.4


func _show() -> void:
	_paint.set_shader_parameter(&"radius", get_radius())
	_paint.set_shader_parameter(&"strength", smoothstep(0.0, maxf(swell_time, 0.01), _time))


func _distance(place: Vector3) -> float:
	return maxf(Vector2(place.x, place.z).length(), 1.0)


func _create_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for across in STEPS_ACROSS + 1:
		for around in STEPS_AROUND + 1:
			vertices.append(Vector3.ZERO)
			uvs.append(Vector2(float(around) / STEPS_AROUND, float(across) / STEPS_ACROSS))
	for across in STEPS_ACROSS:
		for around in STEPS_AROUND:
			var at: int = across * (STEPS_AROUND + 1) + around
			indices.append_array([at, at + 1, at + STEPS_AROUND + 1, at + 1, at + STEPS_AROUND + 2, at + STEPS_AROUND + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# The shader moves it out there.
	made.custom_aabb = AABB(Vector3(-26.0, -1.0, -26.0), Vector3(52.0, 5.0, 52.0))
	return made
