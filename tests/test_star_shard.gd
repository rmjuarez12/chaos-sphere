extends SceneTree
## Headless check for the Star Shard: optional, one per stage, secured in
## GameProgress only by clearing the stage while holding it, then a ghost.
## Run: godot --headless --path . --script res://tests/test_star_shard.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _ball: Ball
var _level: Level
var _secured_count: int = 0
var _respawns: int = 0


func _initialize() -> void:
	var progress := root.get_node_or_null(^"GameProgress") as PlayerProgress
	_check(progress != null, "GameProgress autoload is running")
	if progress == null:
		quit(1)
		return
	progress.clear()
	_level = Stages.coins()
	_level.fall_respawn_delay = 0.2
	_level.game_over_delay = 0.3
	_level.shard_secured.connect(func() -> void: _secured_count += 1)
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	(_level.get_node("GoalSequence") as GoalSequence).orbit_duration = 0.3
	(_level.get_node("GoalSequence") as GoalSequence).float_duration = 0.2
	root.add_child(_level)
	_level.level_timer.time_limit = 999.0
	_ball = _level.get_node("Ball")
	var shard: StarShard = _level.get_node("StarShard")
	var label: Label = _level.get_node("Hud").get_node("%ShardLabel")
	var stage_id: String = _level.get_stage_id()
	await _wait_physics(10)

	# 1. Start: one shard, not obtained, solid, HUD line shown as missing.
	_check(_level.has_shard() and not _level.is_shard_obtained(), "stage has its shard, not obtained yet")
	_check(not shard.is_ghost and label.visible and label.text.ends_with("?"), "HUD shows it as missing (%s)" % label.text)

	# 2. Clearing the stage without it is fine (optional) and secures nothing.
	await _collect_all_coins()
	await _clear_stage()
	_check(_respawns >= 2 and not progress.has_shard(stage_id) and _secured_count == 0,
		"clearing without the shard secures nothing")

	# 3. Picking it up only holds it; falling out puts it back (no cheesing it).
	await _place_ball(shard.global_position)
	_check(_level.shard_held and shard.is_collected and label.text.ends_with("GOT!"),
		"picking it up holds it for this attempt (%s)" % label.text)
	_check(not progress.has_shard(stage_id), "holding it is not obtaining it")
	await _place_ball((_level.get_node("Coins").get_child(0) as Node3D).global_position)
	var coins_before: int = _level.coins_collected
	await _fall_out()
	_check(not _level.shard_held and not shard.is_collected and not progress.has_shard(stage_id),
		"falling out puts the shard back")
	_check(label.text.ends_with("?"), "HUD shows it as missing again (%s)" % label.text)
	_check(coins_before == 1 and _level.coins_collected == 1, "while coins stay collected (%d)" % _level.coins_collected)

	# 4. Holding it at a locked goal does not secure it either.
	await _place_ball(shard.global_position)
	await _place_ball(_level.get_node("Goal").global_position + Vector3(0.0, _ball.ball_radius, 0.0))
	_check(not progress.has_shard(stage_id) and _level.shard_held, "a locked goal does not secure it")

	# 5. Clearing the stage while holding it secures it, once.
	await _collect_all_coins()
	await _clear_stage()
	_check(progress.has_shard(stage_id) and _secured_count == 1, "clearing while holding it secures it")
	_check(label.text.ends_with("OBTAINED"), "HUD shows it as obtained (%s)" % label.text)

	# 6. Next attempt: it's back as a ghost; grabbing it again changes nothing.
	_check(shard.is_ghost and not shard.is_collected, "it comes back as a ghost")
	var ghost_mesh: GeometryInstance3D = shard.get_node("Visual/Top")
	_check(ghost_mesh.transparency > 0.5, "ghost is see-through (%.2f)" % ghost_mesh.transparency)
	await _place_ball(shard.global_position)
	_check(_secured_count == 1 and progress.get_shard_count() == 1, "grabbing the ghost secures nothing new")

	# 7. A second shard in a stage is ignored (only one per stage counts).
	_level.queue_free()
	await process_frame
	var doubled: Level = Stages.coins()
	var extra: StarShard = (load("res://scenes/items/star_shard.tscn") as PackedScene).instantiate()
	extra.position = Vector3(3.0, 1.0, 3.0)
	doubled.add_child(extra)
	root.add_child(doubled)
	await _wait_physics(5)
	_ball = doubled.get_node("Ball")
	await _place_ball(extra.global_position)
	_check(doubled.has_shard() and not doubled.shard_held, "a second shard in the stage doesn't count")
	doubled.queue_free()

	# 8. A stage without a shard hides the HUD line.
	var plain: Level = Stages.basic()
	root.add_child(plain)
	await _wait_physics(5)
	_check(not plain.has_shard() and not (plain.get_node("Hud").get_node("%ShardLabel") as Label).visible,
		"no shard: HUD line hidden")

	progress.clear()
	for _i in 10:
		await process_frame  # let pickup sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _collect_all_coins() -> void:
	for coin: Node in _level.get_node("Coins").get_children():
		await _place_ball((coin as Node3D).global_position)


## Rolls into the (unlocked) goal and waits for the stage to restart.
func _clear_stage() -> void:
	var before: int = _respawns
	await _place_ball(_level.get_node("Goal").global_position + Vector3(0.0, _ball.ball_radius, 0.0))
	for _i in 300:
		if _respawns > before:
			break
		await physics_frame
	await _wait_physics(3)


func _fall_out() -> void:
	var before: int = _respawns
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -14.0, -10.0)))
	await _ball.teleported
	for _i in 120:
		if _respawns > before:
			break
		await physics_frame
	await _wait_physics(3)


func _place_ball(at: Vector3) -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _ball.teleported
	await _wait_physics(3)


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
