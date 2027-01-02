@tool
class_name WardenCape
extends MeshInstance3D
## The Warden's cape: a piece of cloth that hangs from its shoulders, trails behind when it
## moves, and is pushed aside by its legs, its arms and the plates around its waist.
## WardenBody moves it, in its own space.

const MATERIAL: Material = preload("res://materials/bosses/warden_cape.tres")
const COLUMNS: int = 9
const ROWS: int = 10
const LENGTH: float = 6.1
## Half its width, at its shoulders and at its hem.
const HALF_WIDTHS := Vector2(1.8, 3.1)
## Where it hangs, seen from its torso.
const HEIGHT: float = 2.86
const BEHIND: float = 1.5
const PULL: float = 20.0
const ROUNDS: int = 5
## Farther than this in one frame, and it has been put somewhere else.
const JUMP: float = 2.5

## What's left of it: 1 = all of it.
var rest: float = 1.0:
	set(value):
		rest = value
		set_instance_shader_parameter(&"rest", rest)

## What it can't go through: capsules, from one place to another, with their radius.
var _from := PackedVector3Array()
var _to := PackedVector3Array()
var _radii := PackedFloat32Array()

var _points := PackedVector3Array()
var _before := PackedVector3Array()
var _last := Transform3D.IDENTITY
var _time: float = 0.0
var _uvs := PackedVector2Array()
var _indices := PackedInt32Array()


func _init() -> void:
	mesh = ArrayMesh.new()
	material_override = MATERIAL
	for row: int in ROWS:
		for column: int in COLUMNS:
			_uvs.append(Vector2(column / (COLUMNS - 1.0), row / (ROWS - 1.0)))
			if row > 0 and column > 0:
				var i: int = row * COLUMNS + column
				_indices.append_array([i - COLUMNS - 1, i - COLUMNS, i, i - COLUMNS - 1, i, i - 1])


func clear_solids() -> void:
	_from.clear()
	_to.clear()
	_radii.clear()


func add_solid(from: Vector3, to: Vector3, radius: float) -> void:
	_from.append(from)
	_to.append(to)
	_radii.append(radius)


## `torso`: seen from the body. `body`: seen from something that doesn't move with it, with
## its floor at 0. `delta`: 0 = it hangs still at once.
func swing(torso: Transform3D, body: Transform3D, delta: float) -> void:
	var back: Vector3 = (-torso.basis.z * Vector3(1.0, 0.0, 1.0)).normalized()
	var moved: Transform3D = body.affine_inverse() * _last
	_last = body
	if _points.is_empty() or delta <= 0.0 or moved.origin.length() > JUMP:
		_hang(torso, back)
		moved = Transform3D.IDENTITY
		if _points.is_empty():
			return
		for _step: int in 12:
			_move(torso, back, 1.0 / 60.0, body, Transform3D.IDENTITY)
	else:
		_time += delta
		_move(torso, back, delta, body, moved)
	_draw()


func _get_hook(column: int) -> Vector3:
	var across: float = column / (COLUMNS - 1.0) * 2.0 - 1.0
	return Vector3(-across * HALF_WIDTHS.x, HEIGHT - 0.12 * across * across, -BEHIND + 0.45 * across * across)


func _hang(torso: Transform3D, back: Vector3) -> void:
	_points.resize(ROWS * COLUMNS)
	for column: int in COLUMNS:
		var hook: Vector3 = torso * _get_hook(column)
		var aside: Vector3 = torso.basis.x * -(column / (COLUMNS - 1.0) * 2.0 - 1.0)
		for row: int in ROWS:
			var share: float = row / (ROWS - 1.0)
			_points[row * COLUMNS + column] = hook + Vector3.DOWN * LENGTH * share + (back * 0.9 + aside * (HALF_WIDTHS.y - HALF_WIDTHS.x)) * share
	_before = _points.duplicate()


func _move(torso: Transform3D, back: Vector3, delta: float, body: Transform3D, moved: Transform3D) -> void:
	var count: int = _points.size()
	var size: float = body.basis.y.length()
	var pull: Vector3 = Vector3.DOWN * PULL * delta * delta
	for i: int in count:
		# Where it was stays where it was, outside of the body.
		var now: Vector3 = moved * _points[i]
		var step: Vector3 = (now - moved * _before[i]).limit_length(0.5)
		var flutter: float = sin(_time * 2.3 + _uvs[i].x * 5.0 - _uvs[i].y * 4.0) * 1.6 * delta * delta * _uvs[i].y
		_before[i] = now
		_points[i] = now + step * 0.965 + pull + back * flutter
	for column: int in COLUMNS:
		_points[column] = torso * _get_hook(column)
	var tall: float = LENGTH / (ROWS - 1.0)
	for round: int in ROUNDS:
		for row: int in ROWS:
			var wide: float = 2.0 * lerpf(HALF_WIDTHS.x, HALF_WIDTHS.y, row / (ROWS - 1.0)) / (COLUMNS - 1.0)
			for column: int in COLUMNS:
				var i: int = row * COLUMNS + column
				if row > 0:
					_hold(i - COLUMNS, i, tall, row == 1)
				if column > 0 and row > 0:
					_hold(i - 1, i, wide, false)
		if round == ROUNDS - 2 or round == ROUNDS - 1:
			_push_out(back, body.origin.y / size)


func _hold(a: int, b: int, length: float, is_fixed: bool) -> void:
	var line: Vector3 = _points[b] - _points[a]
	var much: float = line.length()
	if much < 0.001:
		return
	line *= (much - length) / much
	if is_fixed:
		_points[b] -= line
	else:
		_points[a] += line * 0.5
		_points[b] -= line * 0.5


func _push_out(back: Vector3, height: float) -> void:
	for i: int in range(COLUMNS, _points.size()):
		var at: Vector3 = _points[i]
		for k: int in _radii.size():
			var line: Vector3 = _to[k] - _from[k]
			var share: float = clampf((at - _from[k]).dot(line) / maxf(line.length_squared(), 0.001), 0.0, 1.0)
			var out: Vector3 = at - _from[k] - line * share
			var away: float = out.length()
			if away >= _radii[k]:
				continue
			out = out / away if away > 0.001 else back
			# Never to the front.
			var ahead: float = -out.dot(back)
			if ahead > 0.0:
				out = (out + back * ahead * 2.0).normalized()
			at = _from[k] + line * share + out * _radii[k]
		at.y = maxf(at.y, 0.08 - height)
		_points[i] = at


func _draw() -> void:
	var normals := PackedVector3Array()
	normals.resize(_points.size())
	for row: int in ROWS:
		for column: int in COLUMNS:
			var i: int = row * COLUMNS + column
			var across: Vector3 = _points[i + 1 if column < COLUMNS - 1 else i] - _points[i - 1 if column > 0 else i]
			var down: Vector3 = _points[i + COLUMNS if row < ROWS - 1 else i] - _points[i - COLUMNS if row > 0 else i]
			normals[i] = down.cross(across).normalized()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_INDEX] = _indices
	var cloth := mesh as ArrayMesh
	cloth.clear_surfaces()
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
