class_name LeafStorm
extends MultiMeshInstance3D
## Leaves and grass torn off the ground, spiralling into one place. Only a picture.
## Everything follows from the time, so a scene can jump ahead.

const COLORS: Array[Color] = [Color(0.36, 0.68, 0.27), Color(0.55, 0.82, 0.35), Color(0.24, 0.5, 0.28), Color(0.95, 0.8, 0.4), Color(1.0, 0.6, 0.68)]

@export_range(1, 500, 1) var count: int = 170
## Where they lie, around this node.
@export_range(1.0, 60.0, 0.5, "suffix:m") var area_radius: float = 17.0
@export_range(0.05, 2.0, 0.01, "suffix:m") var leaf_size: float = 0.13
## How far they circle around their way.
@export_range(0.0, 10.0, 0.1, "suffix:m") var swirl: float = 2.6

var _places: Array[Vector3] = []
var _delays: Array[float] = []
var _lengths: Array[float] = []
var _sizes: Array[float] = []


func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = _create_leaf()
	many.instance_count = count
	multimesh = many
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -80.0, Vector3.ONE * 160.0)
	for i: int in count:
		var out: float = area_radius * sqrt(random.randf())
		_places.append(Vector3(out, 0.05, 0.0).rotated(Vector3.UP, random.randf() * TAU))
		_delays.append(random.randf_range(0.0, 2.2))
		_lengths.append(random.randf_range(1.3, 2.3))
		_sizes.append(leaf_size * random.randf_range(0.6, 1.4))
		many.set_instance_color(i, COLORS[random.randi() % COLORS.size()])
	show_at(-1.0, Vector3.ZERO)


## `time`: since the wind began; less than 0 = not yet. `target`: where they go, in this
## node's space. There are always more of them: each starts over once it's there.
func show_at(time: float, target: Vector3) -> void:
	visible = time >= 0.0
	if not visible:
		return
	for i: int in count:
		var since: float = time - _delays[i]
		var share: float = fmod(maxf(since, 0.0), _lengths[i]) / _lengths[i]
		var way: Vector3 = target - _places[i]
		var aside: Vector3 = way.cross(Vector3.UP).normalized()
		var above: Vector3 = aside.cross(way).normalized()
		var turn: float = i * 2.4 + 7.0 * share
		var at: Vector3 = _places[i] + way * pow(share, 1.8) + (aside * cos(turn) + above * sin(turn)) * swirl * sin(PI * share)
		at.y = maxf(at.y, 0.05)
		var size: float = _sizes[i] * float(since > 0.0) * smoothstep(0.0, 0.08, share) * (1.0 - smoothstep(0.9, 1.0, share))
		var spun := Basis(Vector3(sin(i * 1.3), 1.0, cos(i * 2.1)).normalized(), 9.0 * share + i)
		multimesh.set_instance_transform(i, Transform3D(spun.scaled(Vector3.ONE * maxf(size, 0.0001)), at))


func _create_leaf() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Folded a little along its middle, so it never vanishes edge-on.
	var tip := Vector3(0.0, 0.0, -1.0)
	var stem := Vector3(0.0, 0.0, 0.8)
	for side: float in [-1.0, 1.0]:
		for corner: Vector3 in [tip, stem, Vector3(0.42 * side, 0.2, 0.0)]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(corner)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(material)
	return surface.commit()
