class_name ShardBurst
extends MultiMeshInstance3D
## A ball of glass that breaks: its pieces fly out, fall, and stay where they land.
## Only a picture. Everything follows from its age, so a scene can jump ahead.
## Origin: the middle of the ball.

const COLORS: Array[Color] = [Color(0.86, 0.72, 1.0), Color(0.62, 0.4, 0.98), Color(1.0, 0.97, 1.0), Color(0.45, 0.72, 1.0)]

var _places: Array[Vector3] = []
var _speeds: Array[Vector3] = []
var _sizes: Array[float] = []
var _axes: Array[Vector3] = []
## When each reaches the ground.
var _landings: Array[float] = []
var _gravity: float = 9.8
var _floor: float = 0.0


## `floor_y`: how high the ground is, seen from here. `reach`: none lands further away.
func setup(radius: float, count: int, speed: float, gravity: float, floor_y: float, reach: float, shard_seed: int = 1) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = shard_seed
	_gravity = gravity
	_floor = floor_y + 0.03 * radius
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = _create_shard()
	many.instance_count = count
	multimesh = many
	custom_aabb = AABB(Vector3.ONE * radius * -20.0, Vector3.ONE * radius * 40.0)
	for i: int in count:
		# Spread evenly over the ball.
		var up: float = 1.0 - 2.0 * (i + 0.5) / count
		var out := Vector3(sqrt(1.0 - up * up), 0.0, 0.0).rotated(Vector3.UP, i * 2.39996) + Vector3.UP * up
		_places.append(out * radius)
		_speeds.append(out * speed * random.randf_range(0.5, 1.25) + Vector3.UP * speed * random.randf_range(0.1, 0.6))
		_sizes.append(radius * random.randf_range(1.5, 3.2) / sqrt(count))
		_axes.append(Vector3(random.randf_range(-1.0, 1.0), random.randf_range(-1.0, 1.0), random.randf_range(-1.0, 1.0)).normalized())
		var above: float = maxf(_places[i].y - _floor, 0.0)
		_landings.append((_speeds[i].y + sqrt(_speeds[i].y * _speeds[i].y + 2.0 * gravity * above)) / gravity)
		var flat: Vector3 = (_places[i] + _speeds[i] * _landings[i]) * Vector3(1.0, 0.0, 1.0)
		var held: Vector3 = flat.limit_length(reach * random.randf_range(0.6, 1.0)) - flat
		_speeds[i] += held / maxf(_landings[i], 0.1)
		many.set_instance_color(i, COLORS[random.randi() % COLORS.size()])
	set_age(-1.0)


## In seconds since it broke. Less than 0 = it's still whole, and not this one's to show.
func set_age(age: float) -> void:
	visible = age >= 0.0
	if not visible:
		return
	for i: int in _places.size():
		var time: float = minf(age, _landings[i])
		var at: Vector3 = _places[i] + _speeds[i] * time + Vector3.DOWN * 0.5 * _gravity * time * time
		at.y = maxf(at.y, _floor)
		var turn := Basis(Quaternion(Vector3.UP, _places[i].normalized())) * Basis(_axes[i], 6.0 * time)
		# Down flat on the ground, once it's there.
		var flat := Basis(Vector3.UP, i * 1.7) * Basis(_axes[i].slide(Vector3.UP).normalized(), 0.22)
		var down: float = smoothstep(_landings[i] - 0.12, _landings[i], age)
		var basis_now := Basis(turn.get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), down))
		multimesh.set_instance_transform(i, Transform3D(basis_now.scaled(Vector3.ONE * _sizes[i]), at))


## Three corners and some thickness, so that it never vanishes edge-on.
func _create_shard() -> ArrayMesh:
	var corners: Array[Vector3] = [Vector3(-0.55, 0.0, 0.4), Vector3(0.6, 0.0, 0.3), Vector3(0.05, 0.0, -0.65)]
	var thick: Vector3 = Vector3.UP * 0.05
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var normal: Vector3 = (c - a).cross(b - a).normalized()
		for corner: Vector3 in [a, b, c]:
			surface.set_normal(normal)
			surface.add_vertex(corner)
	add.call(corners[0] + thick, corners[2] + thick, corners[1] + thick)
	add.call(corners[0] - thick, corners[1] - thick, corners[2] - thick)
	for i: int in 3:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 3]
		add.call(a + thick, b + thick, a - thick)
		add.call(b + thick, b - thick, a - thick)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(material)
	return surface.commit()
