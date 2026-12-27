@tool
class_name JungleForest
extends Node3D
## Forest around a stage: trees that fade into the mist, and a sea of treetops
## below. Only scenery, so keep it well away from where the ball goes.
## Origin: middle of the stage, at the height of the treetops below.

const GROUND_SIZE: float = 1200.0

## The trees stand between these distances from the middle.
@export_range(10.0, 500.0, 1.0, "suffix:m") var inner_radius: float = 95.0:
	set(value):
		inner_radius = value
		_queue_rebuild()
@export_range(10.0, 800.0, 1.0, "suffix:m") var outer_radius: float = 220.0:
	set(value):
		outer_radius = value
		_queue_rebuild()
@export_range(0, 1000, 1) var tree_count: int = 130:
	set(value):
		tree_count = value
		_queue_rebuild()
## How high above the treetops below their crowns are.
@export var height_range := Vector2(45.0, 95.0):
	set(value):
		height_range = value
		_queue_rebuild()
## Leaves the view open toward -Z, this far to each side.
@export_range(0.0, 180.0, 1.0, "suffix:°") var view_degrees: float = 0.0:
	set(value):
		view_degrees = value
		_queue_rebuild()
@export var bark_material: Material = preload("res://materials/stages/jungle_bark.tres")
@export var crown_material: Material = preload("res://materials/stages/jungle_crown.tres")
@export var ground_material: Material = preload("res://materials/stages/jungle_ground.tres")

var _rebuild_queued: bool = false
var _generated_nodes: Array[Node] = []


func _ready() -> void:
	add_to_group(StageBackdrop.SCENERY_GROUP)
	_rebuild()


## Makes room for a camera that looks at the stage from this far away.
func surround(distance: float) -> void:
	var thickness: float = outer_radius - inner_radius
	inner_radius = maxf(inner_radius, distance + 14.0)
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

	var random := RandomNumberGenerator.new()
	random.seed = 4
	var trunks: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	for i: int in tree_count:
		var turn: float = TAU * (i + random.randf()) / tree_count
		var out: float = lerpf(inner_radius, outer_radius, fmod(i * 0.618, 1.0))
		var tall: float = random.randf_range(height_range.x, height_range.y)
		var thick: float = random.randf_range(1.6, 4.0)
		if rad_to_deg(absf(angle_difference(turn, PI))) < view_degrees:
			continue
		var at := Vector3(sin(turn) * out, 0.0, cos(turn) * out)
		trunks.append(Transform3D(Basis.from_scale(Vector3(thick, tall, thick)), at + Vector3.UP * tall * 0.5))
		var crown: float = thick * random.randf_range(3.2, 4.2)
		crowns.append(Transform3D(Basis.from_scale(Vector3(crown, crown * 0.7, crown)), at + Vector3.UP * tall))
		for lump: int in 3:
			var aside: float = turn + TAU * lump / 3.0
			crowns.append(Transform3D(Basis.from_scale(Vector3.ONE * crown * 0.6),
				at + Vector3(sin(aside) * crown * 0.7, tall - crown * random.randf_range(0.0, 0.4), cos(aside) * crown * 0.7)))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 1.0
	trunk.bottom_radius = 1.0
	trunk.height = 1.0
	trunk.radial_segments = 12
	trunk.material = bark_material
	_add_many(trunk, trunks)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 10
	ball.material = crown_material
	_add_many(ball, crowns)

	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * GROUND_SIZE
	ground.material = ground_material
	var ground_mesh := MeshInstance3D.new()
	ground_mesh.mesh = ground
	ground_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_generated(ground_mesh)


func _add_many(mesh: Mesh, poses: Array[Transform3D]) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = poses.size()
	for i: int in poses.size():
		multimesh.set_instance_transform(i, poses[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_generated(instance)


func _add_generated(node: Node) -> void:
	add_child(node)
	_generated_nodes.append(node)
