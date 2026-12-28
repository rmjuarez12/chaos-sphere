@tool
class_name ForgeSkyline
extends Node3D
## Far around a stage in the volcano: what's left of the smiths' city, towers and
## chimneys that stand in the lava with fire behind their windows. Only scenery.
## Origin: middle of the stage, at the height of the lava.

@export_range(10.0, 800.0, 1.0, "suffix:m") var inner_radius: float = 170.0:
	set(value):
		inner_radius = value
		_queue_rebuild()
@export_range(10.0, 1000.0, 1.0, "suffix:m") var outer_radius: float = 285.0:
	set(value):
		outer_radius = value
		_queue_rebuild()
@export_range(0, 200, 1) var ruin_count: int = 26:
	set(value):
		ruin_count = value
		_queue_rebuild()
## Another number is another city.
@export var ruin_seed: int = 1:
	set(value):
		ruin_seed = value
		_queue_rebuild()

@export_group("Colors")
## What they fade into: the sky behind them.
@export var haze_color := Color(0.72, 0.27, 0.17):
	set(value):
		haze_color = value
		_queue_rebuild()
@export var stone_color := Color(0.36, 0.2, 0.27):
	set(value):
		stone_color = value
		_queue_rebuild()
@export var roof_color := Color(0.22, 0.12, 0.2):
	set(value):
		roof_color = value
		_queue_rebuild()

const FAR_SHADER: Shader = preload("res://materials/clock_far.gdshader")
const LIGHT: Material = preload("res://materials/stages/forge_glow.tres")

var _rebuild_queued: bool = false
var _generated_nodes: Array[Node] = []
var _poses: Dictionary[Mesh, Array] = {}


func _ready() -> void:
	add_to_group(StageBackdrop.SCENERY_GROUP)
	_rebuild()


## Makes room for a camera that looks at the stage from this far away.
func surround(distance: float) -> void:
	var thickness: float = outer_radius - inner_radius
	inner_radius = maxf(inner_radius, distance + 20.0)
	outer_radius = inner_radius + thickness


func _queue_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for node: Node in _generated_nodes:
		remove_child(node)
		node.queue_free()
	_generated_nodes.clear()
	_poses.clear()

	var random := RandomNumberGenerator.new()
	random.seed = ruin_seed
	var stone: Material = _create_material(stone_color)
	var roof: Material = _create_material(roof_color)
	var rock: Mesh = _create_cone(0.8, 1.0, 7, roof)
	var tower: Mesh = _create_cone(0.62, 0.72, 4, stone)
	var crown: Mesh = _create_cone(0.78, 0.7, 4, roof)
	var cap: Mesh = _create_cone(0.0, 0.8, 4, roof)
	var chimney: Mesh = _create_cone(0.6, 1.0, 9, stone)
	var ember: Mesh = _create_cone(0.62, 0.62, 9, LIGHT)
	var window := BoxMesh.new()
	window.material = LIGHT

	for i: int in ruin_count:
		var turn: float = TAU * (i + random.randf() * 0.7) / ruin_count
		var share: float = fmod(i * 0.618, 1.0)
		var out: float = lerpf(inner_radius, outer_radius, share)
		var size: float = random.randf_range(7.0, 11.0) * lerpf(1.0, 1.5, share)
		# Turned so that its front looks at the stage.
		var ruin := Transform3D(Basis(Vector3.UP, turn + PI), Vector3(sin(turn) * out, 0.0, cos(turn) * out))
		_put(rock, ruin, Vector3.UP * size * 0.1, Vector3(size * 1.5, size * 0.5, size * 1.2))
		for k: int in 2 + i % 2:
			var tall: float = size * random.randf_range(1.3, 3.0) * (1.0 - 0.2 * k)
			var wide: float = size * 0.42
			var at := Vector3(size * [0.1, -0.75, 0.85][k], 0.0, size * [0.0, 0.15, 0.1][k])
			if (i + k) % 3 == 1:
				_put(chimney, ruin, at + Vector3.UP * tall * 0.6, Vector3(wide * 0.6, tall * 1.2, wide * 0.6))
				_put(ember, ruin, at + Vector3.UP * tall * 1.2, Vector3(wide * 0.5, 0.6, wide * 0.5))
				continue
			# Cones with four sides stand on a corner.
			var straight := Transform3D(ruin.basis * Basis(Vector3.UP, PI * 0.25), ruin * at)
			_put(tower, straight, Vector3.UP * tall * 0.5, Vector3(wide, tall, wide))
			_put(crown, straight, Vector3.UP * tall, Vector3(wide, size * 0.12, wide))
			if i % 4 != 0:
				_put(cap, straight, Vector3.UP * (tall + size * 0.3), Vector3(wide, size * 0.5, wide))
			for row: int in 2:
				_put(window, ruin, at + Vector3(0.0, tall * (0.55 + 0.25 * row), wide * 0.48), Vector3(wide * 0.22, tall * 0.1, wide * 0.1))

	for mesh: Mesh in _poses:
		var poses: Array = _poses[mesh]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = poses.size()
		for i: int in poses.size():
			multimesh.set_instance_transform(i, poses[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		_generated_nodes.append(instance)


func _put(mesh: Mesh, ruin: Transform3D, at: Vector3, size: Vector3) -> void:
	var poses: Array = _poses.get_or_add(mesh, [])
	poses.append(ruin * Transform3D(Basis.from_scale(size), at))


func _create_material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FAR_SHADER
	material.set_shader_parameter(&"color", color)
	material.set_shader_parameter(&"mist_color", haze_color)
	material.set_shader_parameter(&"mist_from", 90.0)
	material.set_shader_parameter(&"mist_to", 360.0)
	material.set_shader_parameter(&"mist_strength", 0.7)
	return material


## One metre tall; the radius at the top and at the bottom.
func _create_cone(top: float, bottom: float, sides: int, material: Material) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = 1.0
	mesh.radial_segments = sides
	mesh.rings = 0
	mesh.material = material
	return mesh
