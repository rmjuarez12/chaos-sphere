class_name BladeTrail
extends MeshInstance3D
## The mark a blade leaves in the air while it cuts: a crescent that follows it and is gone
## a moment later. Remembers where the blade has been, so it fits any movement.

const MATERIAL: Material = preload("res://materials/stages/blade_trail.tres")
## Between two places it remembers, so that a quick cut is still round.
const PIECES: int = 5
## Goes on for this long after the cut: the blade is drawn a bit later than it moves.
const RUN_OUT: float = 0.03

## Runs along its local +Z, from `inner` to `tip`.
var blade: Node3D
var inner: float = 1.0
var tip: float = 2.0
## How long a piece of it stays, in seconds.
var lifetime: float = 0.11
var is_cutting: bool = false:
	set(value):
		if is_cutting and not value:
			_run_out = RUN_OUT
		is_cutting = value

var _run_out: float = 0.0
## Newest first. How long ago, and where both ends of it were.
var _ages: Array[float] = []
var _inner_ends: Array[Vector3] = []
var _tips: Array[Vector3] = []
var _ribbon := ImmediateMesh.new()


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _ribbon


func clear() -> void:
	is_cutting = false
	_run_out = 0.0
	_ages.clear()
	_inner_ends.clear()
	_tips.clear()
	_ribbon.clear_surfaces()


func _process(delta: float) -> void:
	if not is_cutting and _ages.is_empty():
		return
	for i: int in _ages.size():
		_ages[i] += delta
	# One that is too old stays as the end of the last piece.
	while _ages.size() > 1 and _ages[-2] >= lifetime or _ages.size() == 1 and _ages[0] >= lifetime:
		_ages.pop_back()
		_inner_ends.pop_back()
		_tips.pop_back()
	if is_cutting or _run_out > 0.0:
		_run_out -= delta
		var place: Transform3D = blade.get_global_transform_interpolated()
		_ages.push_front(0.0)
		_inner_ends.push_front(place * Vector3(0.0, 0.0, inner))
		_tips.push_front(place * Vector3(0.0, 0.0, tip))
	_draw_ribbon()


func _draw_ribbon() -> void:
	_ribbon.clear_surfaces()
	if _ages.size() < 2:
		return
	global_transform = Transform3D.IDENTITY
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, MATERIAL)
	for i: int in _ages.size() - 1:
		for piece: int in PIECES + (1 if i == _ages.size() - 2 else 0):
			var share: float = float(piece) / PIECES
			var age: float = minf(lerpf(_ages[i], _ages[i + 1], share) / lifetime, 1.0)
			_ribbon.surface_set_uv(Vector2(0.0, age))
			_ribbon.surface_add_vertex(_get_between(_inner_ends, i, share))
			_ribbon.surface_set_uv(Vector2(1.0, age))
			_ribbon.surface_add_vertex(_get_between(_tips, i, share))
	_ribbon.surface_end()


func _get_between(places: Array[Vector3], i: int, share: float) -> Vector3:
	var before: Vector3 = places[i - 1] if i > 0 else places[0] * 2.0 - places[1]
	var after: Vector3 = places[i + 2] if i + 2 < places.size() else places[-1] * 2.0 - places[-2]
	return places[i].cubic_interpolate(places[i + 1], before, after, share)
