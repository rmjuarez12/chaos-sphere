@tool
class_name SnowyIsles
extends Node3D
## Far around a stage in the Frozen Peaks: floating islands with snowy peaks,
## pines and cabins with light in the windows. Only scenery.
## Origin: middle of the stage.

@export_range(10.0, 800.0, 1.0, "suffix:m") var inner_radius: float = 85.0:
	set(value):
		inner_radius = value
		_queue_rebuild()
@export_range(10.0, 1000.0, 1.0, "suffix:m") var outer_radius: float = 210.0:
	set(value):
		outer_radius = value
		_queue_rebuild()
@export_range(0, 200, 1) var isle_count: int = 22:
	set(value):
		isle_count = value
		_queue_rebuild()
## How far below and above the origin they float.
@export var height_range := Vector2(-22.0, 12.0):
	set(value):
		height_range = value
		_queue_rebuild()
## Another number is another sky.
@export var isle_seed: int = 1:
	set(value):
		isle_seed = value
		_queue_rebuild()

@export_group("Colors")
## What they fade into: the sky behind them.
@export var haze_color := Color(0.6, 0.78, 0.95):
	set(value):
		haze_color = value
		_queue_rebuild()
@export var snow_color := Color(0.95, 0.98, 1.0):
	set(value):
		snow_color = value
		_queue_rebuild()
@export var rock_color := Color(0.4, 0.5, 0.75):
	set(value):
		rock_color = value
		_queue_rebuild()
@export var pine_color := Color(0.2, 0.45, 0.5):
	set(value):
		pine_color = value
		_queue_rebuild()
@export var wood_color := Color(0.5, 0.34, 0.28):
	set(value):
		wood_color = value
		_queue_rebuild()

const FAR_SHADER: Shader = preload("res://materials/clock_far.gdshader")
const LIGHT: Material = preload("res://materials/stages/camp_light.tres")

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
	random.seed = isle_seed
	var snow: Material = _create_material(snow_color)
	var rock: Material = _create_material(rock_color)
	var ground: Mesh = _create_cone(0.9, 1.0, 14, snow)
	var underside: Mesh = _create_cone(0.95, 0.1, 7, rock)
	var peak: Mesh = _create_cone(0.0, 1.0, 6, rock)
	var peak_snow: Mesh = _create_cone(0.0, 1.0, 6, snow)
	var pine: Mesh = _create_cone(0.0, 1.0, 8, _create_material(pine_color))
	var pine_snow: Mesh = _create_cone(0.0, 1.0, 8, snow)
	var wall := BoxMesh.new()
	wall.material = _create_material(wood_color)
	var roof := PrismMesh.new()
	roof.material = snow
	var window := BoxMesh.new()
	window.material = LIGHT

	for i: int in isle_count:
		var turn: float = TAU * (i + random.randf() * 0.7) / isle_count
		var share: float = fmod(i * 0.618, 1.0)
		var out: float = lerpf(inner_radius, outer_radius, share)
		var size: float = random.randf_range(7.0, 13.0) * lerpf(1.0, 1.6, share)
		# Turned so that its front looks at the stage.
		var isle := Transform3D(Basis(Vector3.UP, turn + PI), Vector3(sin(turn) * out, random.randf_range(height_range.x, height_range.y), cos(turn) * out))
		_put(ground, isle, Vector3.DOWN * size * 0.06, Vector3(size, size * 0.12, size))
		_put(underside, isle, Vector3.DOWN * size * 0.62, Vector3(size, size, size))
		if i % 3 != 1:
			for k: int in 2 if i % 3 == 0 else 1:
				var tall: float = size * random.randf_range(1.3, 2.1) * (1.0 - 0.4 * k)
				var wide: float = tall * 0.42
				var at := Vector3(size * (0.05 - 0.5 * k), 0.0, -size * 0.25)
				_put(peak, isle, at + Vector3.UP * tall * 0.5, Vector3(wide, tall, wide))
				_put(peak_snow, isle, at + Vector3.UP * tall * 0.79, Vector3(wide * 0.47, tall * 0.44, wide * 0.47))
		else:
			var house := Vector3(size * 0.55, size * 0.3, size * 0.42)
			_put(wall, isle, Vector3.UP * house.y * 0.5, house)
			_put(roof, isle, Vector3.UP * house.y * 1.45, Vector3(house.x * 1.25, house.y * 0.95, house.z * 1.2))
			for side: float in [-0.25, 0.25]:
				_put(window, isle, Vector3(house.x * side, house.y * 0.5, house.z * 0.5), Vector3(house.x * 0.2, house.y * 0.36, 0.2))
		for k: int in 4:
			var tall: float = size * random.randf_range(0.35, 0.6)
			var at: Vector3 = Vector3(sin(k * 1.1 - 1.7), 0.0, cos(k * 1.1 - 1.7)) * size * 0.72
			_put(pine, isle, at + Vector3.UP * tall * 0.5, Vector3(tall * 0.27, tall, tall * 0.27))
			_put(pine_snow, isle, at + Vector3.UP * tall * 0.78, Vector3(tall * 0.15, tall * 0.5, tall * 0.15))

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


func _put(mesh: Mesh, isle: Transform3D, at: Vector3, size: Vector3) -> void:
	var poses: Array = _poses.get_or_add(mesh, [])
	poses.append(isle * Transform3D(Basis.from_scale(size), at))


func _create_material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FAR_SHADER
	material.set_shader_parameter(&"color", color)
	material.set_shader_parameter(&"mist_color", haze_color)
	material.set_shader_parameter(&"mist_from", 60.0)
	material.set_shader_parameter(&"mist_to", 280.0)
	material.set_shader_parameter(&"mist_strength", 0.75)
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
