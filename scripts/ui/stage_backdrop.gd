class_name StageBackdrop
extends RefCounted
## Turns a real stage into scenery to show behind a menu.

## Scenery far around a stage, which doesn't count as part of its size.
const SCENERY_GROUP: StringName = &"scenery"
## Parts of a stage that menus don't show, e.g. what comes after a boss.
const HIDDEN_GROUP: StringName = &"hidden_in_menus"


## The stage without its rules, player and menus. Its secrets (health items and
## the shard) are left out too, so the menu doesn't give them away.
static func create(stage_scene: PackedScene) -> Node3D:
	var stage: Node = stage_scene.instantiate()
	stage.set_script(null)  # before it enters the tree, so the level never starts
	for node: Node in stage.get_children():
		# What isn't a thing in the stage runs it: intros, sequences, the timer.
		if not node is Node3D and not node is WorldEnvironment:
			stage.remove_child(node)
			node.queue_free()
		elif node is SweptAway:
			node.set_script(null)  # nothing comes to sweep it away
	for node: Node in stage.find_children("*", "", true, false):
		if node is CanvasLayer or node is Ball or node is CameraRig or node is TiltController \
				or node is LevelTimer or node is StageSounds or node is HealthItem or node is StarShard \
				or node is Chase or node is Wreckage or node is LavaGolem or node is GolemIntro \
				or node is TreeSerpent or node is TreeSerpentIntro \
				or node is Warden or node is WardenIntro or node is WardenRebirth or node is WardenRim \
				or node.is_in_group(HIDDEN_GROUP):
			node.get_parent().remove_child(node)
			node.queue_free()
		elif node is FallingVillage:
			node.set_script(null)  # its houses just stand there, without the tree that falls
	return stage as Node3D


## Makes the scenery around the stage wide enough for a camera going around
## `center` at this distance: it should never see a crater from the
## outside, or have trees in the way.
static func surround(stage: Node3D, center: Vector3, distance: float) -> void:
	for node: Node in stage.find_children("*", "MeshInstance3D", true, false):
		var wall := node as CraterWall
		if wall == null or not wall.is_around(center):  # a mountain next to the stage stays as it is
			continue
		var old_radius: float = wall.radius
		wall.surround(((center - wall.global_position) * Vector3(1.0, 0.0, 1.0)).length() + distance)
		for other: Node in stage.find_children("*", "Node3D", true, false):
			# The lake that fills the crater, not the pools in the stage.
			if other is LavaPool and (other as LavaPool).size.x >= old_radius * 2.0:
				(other as LavaPool).size = Vector2.ONE * (wall.radius + CraterWall.BULGE) * 2.0
				var lake := other as LavaPool
				lake.global_position = Vector3(wall.global_position.x, lake.global_position.y, wall.global_position.z)
	for node: Node in stage.find_children("*", "Node3D", true, false):
		if node is JungleForest:
			var forest := node as JungleForest
			forest.surround(((center - forest.global_position) * Vector3(1.0, 0.0, 1.0)).length() + distance)
		elif node is ClockworkIsles:
			var isles := node as ClockworkIsles
			isles.surround(((center - isles.global_position) * Vector3(1.0, 0.0, 1.0)).length() + distance)


## The space the stage takes up. It has to be in the tree.
static func get_bounds(stage: Node3D) -> AABB:
	var bounds := AABB()
	for node: Node in stage.find_children("*", "MeshInstance3D", true, false):
		if node.is_in_group(SCENERY_GROUP) or node.get_parent().is_in_group(SCENERY_GROUP):
			continue
		var mesh := node as MeshInstance3D
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	return bounds
