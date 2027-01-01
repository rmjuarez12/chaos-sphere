extends SceneTree
## Headless check that whatever looks solid in a stage is solid: from all around,
## something has to be in the way of every part you can see. What is meant to be
## rolled through (coins, marks on the floor, lava, ...) is listed in PASSABLE.
## Run: godot --headless --path . --script res://tests/test_solid.gd
## Add "-- volcano_01" to check only the stages you name.

const LEVELS := "res://scenes/levels/"
## Scenes, or parts of them ("scene.tscn:Node"), that the ball may roll through.
const PASSABLE: PackedStringArray = [
	# The ball itself, and whoever is in it.
	"ball.tscn:", "ball_character.tscn:", "ink_outline.tscn:",
	# To be picked up.
	"coin.tscn:", "health_item.tscn:", "star_shard.tscn:",
	# Too thin and too high up to matter.
	"camp_flag.tscn:Cloth", "castle_banner.tscn:Cloth", "windsock.tscn:Sock", "cable_car.tscn:Cable",
	"swinging_log.tscn:Log/Ropes",
	# Turns with every shot, on a tower out of reach. What it fires has its own test.
	"fortress_cannon.tscn:Barrel", "fortress_cannon.tscn:Shots",
	# Trim on top of a railing, which is solid itself (see RailPosts).
	"guard_rail.tscn:RailPostCaps",
	# Lines to cross, and light.
	"goal.tscn:Ribbon", "checkpoint.tscn:Line",
	# Flat on the floor, loose, or just thin leaves.
	"jungle_fern.tscn:", "jungle_flower.tscn:", "jungle_vine.tscn:", "lantern_line.tscn:", "river.tscn:", "waterfall.tscn:", "river_rock.tscn:Foam",
	"snapping_plant.tscn:Leaves",
	"clock_dial.tscn:", "pressure_plate.tscn:", "snow_patch.tscn:", "gust.tscn:Vent", "fire_jet.tscn:Nozzle", "lava_leak.tscn:", "geyser.tscn:Spring", "boost_pad.tscn:Panel",
	# They cut, instead of being in the way.
	"sweeper.tscn:Blades",
	# It swallows the ball as soon as it touches it.
	"serpent_chase.tscn:",
	# The head while it moves: swallows, too, or strikes. Stuck in the floor it is solid (see test_jungle_05).
	"serpent_head.tscn:", "serpent_head.glb:",
	# Arms, chest and head, more than 1.9 m up, and the sword, which strikes. The statue's plinth
	# and legs, and the Warden's legs and its stuck blade, are solid (see test_fortress_05).
	"blade_statue.tscn:Body", "warden.tscn:Body",
	# Far away.
	"sky_crack.tscn:", "crater_wall.tscn:", "jungle_forest.tscn:", "lost_temple.tscn:", "clockwork_isles.tscn:", "snowy_isles.tscn:", "forge_skyline.tscn:",
]
const DIRECTIONS: int = 12
## Machines may let the ball through for a moment while they move.
const LOOKS: int = 6
const FRAMES_BETWEEN: int = 25
## Smaller things don't look like they could stop a ball.
const SMALLEST: float = 0.5
const THINNEST_VOLUME: float = 0.02

var _failures: int = 0


func _initialize() -> void:
	await process_frame
	var stages: PackedStringArray = OS.get_cmdline_user_args()
	if stages.is_empty():
		for file: String in ResourceLoader.list_directory(LEVELS):
			stages.append(file.get_basename())
	for stage: String in stages:
		await _test_stage(stage)
		if stage == "ice_05":
			await _test_stage(stage, true)
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## `is_wrecked`: after the chase, with what it leaves behind.
func _test_stage(stage: String, is_wrecked: bool = false) -> void:
	var level: Level = load(LEVELS + stage + ".tscn").instantiate()
	level.start_sequence = null
	level.intro_dialogue = null
	root.add_child(level)
	for _i in 20:
		await physics_frame
	if is_wrecked:
		level.ball.reset_to(level.get_node("Stage/Haven").global_transform.translated_local(Vector3(0.0, 0.6, -6.0)))
		await level.ball.teleported
		for _i in 5:
			await physics_frame
	var parts: Array[MeshInstance3D] = []
	var hollow: Dictionary[String, int] = {}
	for part: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or not part.is_visible_in_tree():
			continue
		var box: AABB = part.global_transform * part.get_aabb()
		if box.get_volume() < THINNEST_VOLUME or box.get_longest_axis_size() < SMALLEST:
			continue
		var part_name: String = _name_of(part, level)
		if _is_passable(part_name):
			continue
		parts.append(part)
	var checked: int = parts.size()
	for _look in LOOKS:
		parts = parts.filter(func(part: MeshInstance3D) -> bool:
			return not _is_swept(part, level) and not _is_solid(part.global_transform * part.get_aabb(), level.get_world_3d().direct_space_state))
		for _i in FRAMES_BETWEEN if not parts.is_empty() else 0:
			await physics_frame
	for part: MeshInstance3D in parts:
		var part_name: String = _name_of(part, level)
		hollow[part_name] = hollow.get(part_name, 0) + 1
	_check(checked > 0 and hollow.is_empty(), "%s%s: %d parts are solid" % [stage, ", wrecked" if is_wrecked else "", checked])
	for part_name: String in hollow:
		print("       %dx %s" % [hollow[part_name], part_name])
	level.free()
	await process_frame


## "scene.tscn:path/of/the/part" of the innermost scene it belongs to.
func _name_of(part: Node, level: Level) -> String:
	var scene: Node = part
	while scene != level and scene.scene_file_path.is_empty():
		scene = scene.get_parent()
	return "%s:%s" % [scene.scene_file_path.get_file(), scene.get_path_to(part)]


## Part of an avalanche, or being swept away by it: it catches the ball before that gets there.
func _is_swept(part: Node, level: Level) -> bool:
	var avalanche := level.get_node_or_null("Avalanche") as Avalanche
	if avalanche == null:
		return false
	var camp: Node = level.get_node("LastCamp")
	if avalanche.is_ancestor_of(part) or camp.is_ancestor_of(part) and avalanche.front > avalanche.start_front:
		return true
	return (level.get_node("Wreckage") as Wreckage)._wrecks.any(func(wreck: Wreckage.Wreck) -> bool:
		var passed: float = avalanche.get_passed() - wreck.place
		return passed > 0.0 and passed < Wreckage.FALL_WAY and wreck.thing.is_ancestor_of(part))


func _is_passable(part_name: String) -> bool:
	for passable: String in PASSABLE:
		if part_name.begins_with(passable):
			return true
	return false


func _is_solid(box: AABB, space: PhysicsDirectSpaceState3D) -> bool:
	var center: Vector3 = box.get_center()
	for i: int in DIRECTIONS:
		# From just outside of it, so that nothing else is in between.
		var way := Vector3(cos(i * TAU / DIRECTIONS), 0.15, sin(i * TAU / DIRECTIONS))
		var query := PhysicsRayQueryParameters3D.create(center + way * (_distance_to_side(box, way) + 0.2),
			center - way * 0.01, StagePiece.STAGE_LAYER)  # a line along a floor's edge ends exactly at the top of it
		query.hit_from_inside = true
		var found: Dictionary = space.intersect_ray(query)
		if not found.is_empty() and box.grow(0.3).has_point(found["position"]):
			return true
	return false


## From the middle of the box to where it ends in this direction.
func _distance_to_side(box: AABB, way: Vector3) -> float:
	var distance: float = INF
	for axis: int in 3:
		if absf(way[axis]) > 0.001:
			distance = minf(distance, box.size[axis] * 0.5 / absf(way[axis]))
	return distance


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
