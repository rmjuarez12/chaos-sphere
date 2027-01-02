class_name LightningTrail
extends MeshInstance3D
## Lightning that follows something: a jagged bolt along its way, which flickers and dies away
## once it's over, and small arcs around the thing itself. Also bursts of bolts.
## Drawn in world space, so it can be a child of anything.

const SHADER: Shader = preload("res://shaders/lightning.gdshader")
## A new shape this often.
const FLICKER_TIME: float = 0.045
## Between two corners of a bolt.
const STEP: float = 0.75

@export_range(0.05, 2.0, 0.05, "suffix:m") var width: float = 0.34
## How far its corners are off the straight line.
@export_range(0.0, 3.0, 0.05, "suffix:m") var jaggedness: float = 0.42
@export_range(0.05, 3.0, 0.05, "suffix:s") var fade_time: float = 0.3
## Of the arcs around it.
@export_range(0.1, 10.0, 0.05, "suffix:m") var arc_radius: float = 0.68

static var _paint: ShaderMaterial

var _path := PackedVector3Array()
var _is_running: bool = false
var _left: float = 0.0
var _arcs_at := Vector3.ZERO
var _arcs_left: float = 0.0
## Each one: where, how big, time left.
var _bursts: Array[Vector3] = []
var _burst_sizes: Array[Vector2] = []
var _flicker: float = 0.0
var _seed: int = 0
var _random := RandomNumberGenerator.new()
var _drawn := ImmediateMesh.new()


func _ready() -> void:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = SHADER
		_paint.render_priority = 2
	mesh = _drawn
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY


func start(at: Vector3) -> void:
	_path = PackedVector3Array([at])
	_is_running = true
	_left = 1.0


## It has come this far. Each frame, as long as it runs.
func reach(at: Vector3) -> void:
	if not _is_running:
		return
	if _path.size() < 2 or _path[-1].distance_to(_path[-2]) >= STEP:
		_path.append(at)
	else:
		_path[-1] = at


func finish() -> void:
	_is_running = false


## Nothing is left of it.
func clear() -> void:
	_is_running = false
	_left = 0.0
	_arcs_left = 0.0
	_bursts.clear()
	_burst_sizes.clear()


## Small arcs around a place. Each frame, as long as they should be there.
func crackle(at: Vector3) -> void:
	_arcs_at = at
	_arcs_left = 1.0


## Bolts to all sides.
func burst(at: Vector3, size: float) -> void:
	_bursts.append(at)
	_burst_sizes.append(Vector2(size, 1.0))


func _process(delta: float) -> void:
	if not _is_running:
		_left = maxf(_left - delta / fade_time, 0.0)
	for i: int in range(_bursts.size() - 1, -1, -1):
		_burst_sizes[i].y -= delta / fade_time
		if _burst_sizes[i].y <= 0.0:
			_bursts.remove_at(i)
			_burst_sizes.remove_at(i)
	_flicker += delta
	if _flicker >= FLICKER_TIME:
		_flicker = 0.0
		_seed += 1
	_drawn.clear_surfaces()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		_draw(camera.global_position)
	_arcs_left = maxf(_arcs_left - delta / 0.1, 0.0)


func _draw(eye: Vector3) -> void:
	_random.seed = _seed
	if _left > 0.0 and _path.size() > 1:
		_draw_bolt(_path, width, jaggedness, _left, eye)
		_draw_bolt(_path, width * 0.5, jaggedness * 2.0, _left, eye)
		# Forks.
		for i: int in range(1, _path.size() - 1, 2):
			var way: Vector3 = (_path[i + 1] - _path[i - 1]).normalized()
			_draw_line(_path[i], _path[i] + (_scatter() + way * 0.4 + Vector3.UP * 0.3) * 1.3, width * 0.45, _left, eye)
	if _arcs_left > 0.0:
		for _i: int in 4:
			var from: Vector3 = _scatter().normalized()
			var to: Vector3 = (from + _scatter() * 1.4).normalized()
			var points := PackedVector3Array()
			for step: int in 5:
				points.append(_arcs_at + from.slerp(to, step / 4.0).normalized() * arc_radius * _random.randf_range(0.95, 1.2))
			_draw_bolt(points, width * 0.4 * maxf(arc_radius, 0.7), 0.0, _arcs_left, eye)
	for i: int in _bursts.size():
		var size: Vector2 = _burst_sizes[i]
		for k: int in 9:
			var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * (k + _random.randf() * 0.6) / 9.0) + Vector3.UP * _random.randf_range(-0.1, 0.9)
			_draw_line(_bursts[i], _bursts[i] + out.normalized() * size.x * _random.randf_range(0.6, 1.1), width * minf(size.x * 0.35, 1.3), size.y, eye)


func _draw_line(from: Vector3, to: Vector3, thickness: float, strength: float, eye: Vector3) -> void:
	var points := PackedVector3Array()
	var count: int = maxi(ceili(from.distance_to(to) / STEP), 3)
	for i: int in count + 1:
		points.append(from.lerp(to, float(i) / count))
	_draw_bolt(points, thickness, minf(jaggedness, from.distance_to(to) * 0.2), strength, eye)


## Sharp at both ends, and always seen from its flat side.
func _draw_bolt(points: PackedVector3Array, thickness: float, off: float, strength: float, eye: Vector3) -> void:
	var last: int = points.size() - 1
	if last < 1 or points[0].distance_to(points[last]) < 0.05:
		return
	var corners: PackedVector3Array = points.duplicate()
	for i: int in range(1, last):
		corners[i] += _scatter() * off
	_drawn.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in last + 1:
		var along: Vector3 = corners[mini(i + 1, last)] - corners[maxi(i - 1, 0)]
		var side: Vector3 = along.cross(eye - corners[i]).normalized()
		var half: float = thickness * 0.5 * (minf(minf(i, last - i) * 0.6 + 0.12, 1.0))
		for edge: int in 2:
			_drawn.surface_set_color(Color(1.0, 1.0, 1.0, strength))
			_drawn.surface_set_uv(Vector2(edge, float(i) / last))
			_drawn.surface_add_vertex(corners[i] + side * half * (edge * 2.0 - 1.0))
	_drawn.surface_end()


func _scatter() -> Vector3:
	return Vector3(_random.randf_range(-1.0, 1.0), _random.randf_range(-1.0, 1.0), _random.randf_range(-1.0, 1.0))
