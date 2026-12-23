extends RefCounted
## Small stages built in code for the automated tests, so the game itself only
## contains real stages. Not a test: used by the test_*.gd scripts, e.g.
##   const Stages := preload("res://tests/stage_fixtures.gd")
##   var level: Level = Stages.basic()

const STAGE_LAYER := 2
## Turned so that the piece's -Z runs toward -X.
const TO_LEFT := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0))


## One big floor with a ramp, crates and pillars. No coins or shard.
static func basic() -> Level:
	var level: Level = _level(Vector3(0, 0.75, 14), 30.0, Vector3(0, -15, 0))
	_add(level, "stage_parts/goal", "Goal", Vector3(0, 0, -18.5))
	_box(level, "Floor", Vector3(16, 1, 40), Vector3(0, -0.5, 0))
	_box(level, "Ramp", Vector3(4, 0.4, 8), Vector3(-4, 0.84, 0)).rotation_degrees.x = 15.0
	_box(level, "RaisedPlatform", Vector3(4, 2.1, 6), Vector3(-4, 1.05, -6.86))
	_box(level, "Crate1", Vector3.ONE, Vector3(3, 0.5, 4))
	_box(level, "Crate2", Vector3.ONE, Vector3(5, 0.5, -2))
	_box(level, "Crate3", Vector3.ONE, Vector3(2, 0.5, -10))
	_pillar(level, "Pillar1", Vector3(0, 1, -14))
	_pillar(level, "Pillar2", Vector3(-2, 1, -16))
	_pillar(level, "Pillar3", Vector3(4, 1, -15))
	return level


## Five coins on two paths, and a shard on a side bridge.
static func coins() -> Level:
	var level: Level = _level(Vector3(0, 0.75, 3), 60.0, Vector3(0, -15, -10))
	level.stage_id = "coin_fixture"
	_add(level, "stage_parts/goal", "Goal", Vector3(0, 0, -21))
	var holder := Node3D.new()
	holder.name = "Coins"
	level.add_child(holder)
	var spots: Array[Vector3] = [Vector3(-3, 0.8, 1), Vector3(3, 0.8, -2), Vector3(-2, 0.8, -11),
		Vector3(3.5, 2.3529, -14.2956), Vector3(0, 0.8, -24.5)]
	for i in spots.size():
		_add(holder, "items/coin", "Coin%d" % (i + 1), spots[i])
	_add(level, "items/star_shard", "StarShard", Vector3(-10.4, 1.05, -21))
	_box(level, "StartPad", Vector3(12, 1, 12), Vector3(0, -0.5, 0))
	_box(level, "RaisedPad", Vector3(3, 1, 4), Vector3(3.5, 1.0529, -13.7956))
	_box(level, "GoalPad", Vector3(10, 1, 10), Vector3(0, -0.5, -21))
	_part(level, "stage_parts/guard_rail", "StartRailLeft", Vector3(-6.1, 0, 6), {"length": 12.0})
	_part(level, "stage_parts/guard_rail", "StartRailRight", Vector3(6.1, 0, 6), {"length": 12.0})
	_part(level, "stage_parts/slope", "SideSlope", Vector3(3.5, 0, -6),
		{"length": 6.0, "width": 3.0, "angle_degrees": 15.0})
	_part(level, "stage_parts/narrow_bridge", "Bridge", Vector3(-2, 0, -6), {"length": 10.0, "width": 1.6})
	_part(level, "stage_parts/guard_rail", "GoalBackRail", Vector3(5, 0, -26.1), {"length": 10.0}, TO_LEFT)
	_part(level, "stage_parts/narrow_bridge", "ShardBridge", Vector3(-5, 0, -21),
		{"length": 6.0, "width": 1.0}, TO_LEFT)
	return level


## Every kind of moving platform in a row.
static func platforms() -> Level:
	var level: Level = _level(Vector3(0, 0.75, 2), 90.0, Vector3(0, -20, -24))
	_add(level, "stage_parts/goal", "Goal", Vector3(0, 2, -50))
	_box(level, "StartPad", Vector3(8, 1, 8), Vector3(0, -0.5, 0))
	_part(level, "platforms/oscillating_platform", "SideSlider", Vector3(-3, -0.25, -6),
		{"travel_offset": Vector3(6, 0, 0), "cycle_duration": 5.0, "pause_duration": 0.6})
	_part(level, "platforms/rotating_platform", "Turntable", Vector3(0, -0.25, -12), {"degrees_per_second": 30.0})
	_part(level, "platforms/tilting_platform", "RockingPlatform", Vector3(0, -0.25, -20))
	_part(level, "platforms/seesaw", "Seesaw", Vector3(0, -0.2, -29))
	_box(level, "LowPad", Vector3(8, 1, 6), Vector3(0, -1.5, -37))
	_part(level, "platforms/oscillating_platform", "Elevator", Vector3(0, -1.25, -42),
		{"travel_offset": Vector3(0, 3, 0), "cycle_duration": 6.0, "pause_duration": 1.5})
	_box(level, "GoalPad", Vector3(8, 1, 8), Vector3(0, 1.5, -48))
	return level


## Slope, rails, a tall wall behind the spawn, bumpers and both bridge kinds.
static func stage_parts() -> Level:
	var level: Level = _level(Vector3(0, 0.75, 2), 90.0, Vector3(0, -15, -20))
	var top: float = 2.0706  # height of the slope's far edge
	(_add(level, "stage_parts/goal", "Goal", Vector3(12.6394, top, -42.3668)) as Node3D).basis = TO_LEFT
	_box(level, "StartPad", Vector3(10, 1, 10), Vector3(0, -0.5, 0))
	_box(level, "BumperPad", Vector3(10, 1, 12), Vector3(0, top - 0.5, -18.7274))
	_box(level, "GoalPad", Vector3(8, 1, 8), Vector3(11.6394, top - 0.5, -42.3668))
	_part(level, "stage_parts/guard_rail", "BackWall", Vector3(5, 0, 5.2),
		{"length": 10.0, "height": 4.0, "thickness": 0.4}, TO_LEFT)
	_part(level, "stage_parts/guard_rail", "StartRailLeft", Vector3(-5.1, 0, 5), {"length": 10.0})
	_part(level, "stage_parts/guard_rail", "StartRailRight", Vector3(5.1, 0, 5), {"length": 10.0})
	_part(level, "stage_parts/slope", "Slope", Vector3(0, 0, -5), {"length": 8.0, "angle_degrees": 15.0})
	_part(level, "stage_parts/guard_rail", "BumperRailLeft", Vector3(-5.1, top, -12.7274), {"length": 12.0})
	_part(level, "stage_parts/guard_rail", "BumperRailRight", Vector3(5.1, top, -12.7274), {"length": 12.0})
	_part(level, "stage_parts/bumper", "Bumper1", Vector3(-2, top, -16.7274))
	_part(level, "stage_parts/bumper", "Bumper2", Vector3(2, top, -16.7274))
	_part(level, "stage_parts/bumper", "Bumper3", Vector3(0, top, -20.7274))
	_part(level, "stage_parts/narrow_bridge", "StraightBridge", Vector3(0, top, -24.7274), {"length": 10.0})
	_part(level, "stage_parts/narrow_bridge", "CurvedBridge", Vector3(0, top, -34.7274),
		{"length": 12.0, "width": 1.5, "turn_degrees": 90.0})
	return level


## One floor: two coins, a gate that needs them, then a checkpoint (respawn
## facing left) and a coin of the next section.
static func gated() -> Level:
	var level: Level = _level(Vector3(0, 0.75, 6), 90.0, Vector3(0, -15, 0))
	_add(level, "stage_parts/goal", "Goal", Vector3(0, 0, -30))
	_box(level, "Floor", Vector3(6, 1, 50), Vector3(0, -0.5, -10))
	var holder := Node3D.new()
	holder.name = "Coins"
	level.add_child(holder)
	var sections: Array[Node3D] = []
	for i in 2:
		var section := Node3D.new()
		section.name = "Section%d" % (i + 1)
		holder.add_child(section)
		sections.append(section)
	_add(sections[0], "items/coin", "Coin1", Vector3(-2, 0.8, 2))
	_add(sections[0], "items/coin", "Coin2", Vector3(2, 0.8, 2))
	_add(sections[1], "items/coin", "Coin3", Vector3(0, 0.8, -25))
	_part(level, "stage_parts/section_gate", "Gate", Vector3(0, 0, -5), {"width": 6.0, "section": sections[0]})
	var checkpoint: Checkpoint = _add(level, "stage_parts/checkpoint", "Checkpoint", Vector3(0, 0, -8))
	checkpoint.width = 6.0
	checkpoint.respawn_turn_degrees = 90.0
	level.checkpoint_dialogue = _add(level, "ui/dialogue_box", "CheckpointDialogue")
	level.checkpoint_dialogue.pages = PackedStringArray(["Checkpoint!"])
	return level


## The parts every stage has, wired the same way as in the real stage scenes.
static func _level(spawn: Vector3, time_limit: float, fall_zone_at: Vector3) -> Level:
	var level := Level.new()
	level.name = "FixtureStage"
	level.tilt_controller = _add(level, "systems/tilt_controller", "TiltController")
	level.ball = _add(level, "ball/ball", "Ball", spawn)
	level.camera_rig = _add(level, "camera/camera_rig", "CameraRig", spawn)
	level.camera_rig.target = level.ball
	level.camera_rig.tilt_controller = level.tilt_controller
	level.tilt_controller.reference_camera = level.camera_rig
	level.goal_sequence = _add(level, "systems/goal_sequence", "GoalSequence")
	level.level_timer = _add(level, "systems/level_timer", "LevelTimer")
	level.level_timer.time_limit = time_limit
	var hud: Hud = _add(level, "ui/hud", "Hud")
	hud.level = level
	hud.level_timer = level.level_timer
	var spawn_point := Marker3D.new()
	spawn_point.name = "SpawnPoint"
	spawn_point.position = spawn
	level.add_child(spawn_point)
	level.spawn_point = spawn_point
	_add(level, "stage_parts/fall_zone", "FallZone", fall_zone_at)
	var stage := Node3D.new()
	stage.name = "Stage"
	level.add_child(stage)
	return level


static func _add(parent: Node, scene: String, node_name: String, at := Vector3.ZERO) -> Node:
	var node: Node = (load("res://scenes/%s.tscn" % scene) as PackedScene).instantiate()
	node.name = node_name
	if node is Node3D:
		(node as Node3D).position = at
	parent.add_child(node)
	return node


static func _part(level: Level, scene: String, node_name: String, at: Vector3,
		properties := {}, basis := Basis.IDENTITY) -> void:
	var node := _add(level.get_node("Stage"), scene, node_name, at) as Node3D
	node.basis = basis
	for property: String in properties:
		node.set(property, properties[property])


static func _box(level: Level, node_name: String, size: Vector3, at: Vector3) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return _solid(level, node_name, shape, at)


static func _pillar(level: Level, node_name: String, at: Vector3) -> void:
	_solid(level, node_name, CylinderShape3D.new(), at)


static func _solid(level: Level, node_name: String, shape: Shape3D, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = at
	body.collision_layer = STAGE_LAYER
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	level.get_node("Stage").add_child(body)
	return body
