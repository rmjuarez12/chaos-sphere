extends SceneTree
## Headless check for how Worlds 1 to 4 end: at the goal of the last stage the sky tears
## open on the next world, after a few words the ball flies in, and the results come up.
## The words come once, and in Time Attack there's none of it.
## Run: godot --headless --path . --script res://tests/test_world_endings.gd -- 2
## (a world's number; none = all of them)

const VIEWS: Array[SkyRift.View] = [SkyRift.View.PEAKS, SkyRift.View.JUNGLE, SkyRift.View.VOLCANO, SkyRift.View.FORTRESS]

var _failures: int = 0
var _progress: PlayerProgress


func _initialize() -> void:
	await process_frame
	_progress = root.get_node("GameProgress")
	_progress.clear()
	_progress.selected_character = "pip"
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for number: int in range(1, VIEWS.size() + 1):
		if only.is_empty() or only.has(str(number)):
			for is_time_attack: bool in [false, true]:
				await _test(WorldCatalog.get_playable()[number - 1], is_time_attack)
	for _i in 10:
		await process_frame
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test(world: WorldData, is_time_attack: bool) -> void:
	print("  -- world %d%s" % [world.number, ", Time Attack" if is_time_attack else ""])
	_progress.is_time_attack = is_time_attack
	var level: Level = load(world.stages[-1].scene_path).instantiate()
	level.start_sequence = null
	level.intro_dialogue = null
	level.time_attack_dialogue = null
	root.add_child(level)
	for _i in 20:
		await physics_frame
	var sequence := level.goal_sequence as RiftGoalSequence
	sequence.orbit_duration = 0.2
	var rift: SkyRift = sequence.rift
	_check(rift.view == VIEWS[world.number - 1] and not rift.visible, "the next world behind the sky, which is still whole")
	_check(rift.is_in_group(&"hidden_in_menus"), "not in the menus")
	var goal: Node3D = level.get_node("Goal")
	for clear: int in 1 if is_time_attack else 2:
		level.ball.reset_to(Transform3D(goal.global_basis, goal.global_position + Vector3.UP * 0.76))
		await level.ball.teleported
		sequence.play(level.ball, level.camera_rig, level.tilt_controller)
		if is_time_attack:
			await _until(func() -> bool: return not sequence.is_playing)
			_check(not rift.visible and not sequence._has_spoken, "the ball just floats away")
			break
		_check(await _until(func() -> bool: return sequence._is_shot), "it begins")
		if clear == 0:
			_check(await _until(func() -> bool: return sequence.dialogue.is_open), "a few words")
			_check(rift.visible and rift._parts.scale.is_equal_approx(Vector3.ONE), "under the open sky")
			# Across the whole hole, except for its edges.
			var camera: Camera3D = root.get_camera_3d()
			var seen: int = 0
			for x: float in [-0.25, 0.0, 0.25]:
				var place: Vector3 = rift.to_global(Vector3(rift.size.x * x, 0.0, 0.0))
				var ray := PhysicsRayQueryParameters3D.create(camera.global_position, place)
				ray.exclude = [level.ball.get_rid()]
				seen += int(camera.is_position_in_frustum(place) and level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
			_check(seen == 3, "which is in full sight (%d of 3)" % seen)
			for page in sequence.dialogue.pages.size():
				await _until(func() -> bool: return not sequence.dialogue._button.disabled)
				sequence.dialogue.finish_typing()
				sequence.dialogue._on_button_pressed()
			await _until(func() -> bool: return sequence._is_shot and sequence._last_time > sequence.fly_duration * 0.9)
			_check(level.ball.global_position.distance_to(rift.global_position) < 110.0, "the ball is on its way in")
			var way := PhysicsRayQueryParameters3D.create(goal.global_position + Vector3.UP * (0.76 + sequence.hover_height), rift.global_position)
			way.exclude = [level.ball.get_rid()]
			_check(level.get_world_3d().direct_space_state.intersect_ray(way).is_empty(), "through nothing solid")
		else:
			sequence.skip()
			_check(await _until(func() -> bool: return sequence._is_shot) and not sequence.dialogue.is_open, "the next time without the words")
			sequence.skip()
		await _until(func() -> bool: return not sequence.is_playing)
		_check(not rift.visible and sequence.hud.visible, "and everything is back in place")
	level.free()
	await process_frame


func _until(condition: Callable) -> bool:
	var give_up_at: int = Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < give_up_at:
		if condition.call():
			return true
		await physics_frame
	return false


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
