class_name StageBackdrop
extends RefCounted
## Turns a real stage into scenery to show behind a menu.


## The stage without its rules, player and menus. Its secrets (health items and
## the shard) are left out too, so the menu doesn't give them away.
static func create(stage_scene: PackedScene) -> Node3D:
	var stage: Node = stage_scene.instantiate()
	stage.set_script(null)  # before it enters the tree, so the level never starts
	for node: Node in stage.find_children("*", "", true, false):
		if node is CanvasLayer or node is Ball or node is CameraRig or node is TiltController \
				or node is LevelTimer or node is StageSounds or node is HealthItem or node is StarShard \
				or node is Avalanche:
			node.get_parent().remove_child(node)
			node.queue_free()
	return stage as Node3D


## The space the stage takes up. It has to be in the tree.
static func get_bounds(stage: Node3D) -> AABB:
	var bounds := AABB()
	for node: Node in stage.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	return bounds
