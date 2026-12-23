extends SceneTree
## Headless check for health items: the rules (once per stage start, not at full health),
## the HUD, and that a bot can fetch every hidden one and get back.
## (HP from checkpoints are checked in test_checkpoints.gd.)
## Run: godot --headless --path . --script res://tests/test_health_items.gd

const Stages := preload("res://tests/stage_fixtures.gd")
const StageBot := preload("res://tests/stage_bot.gd")
const HEALTH_ITEM := preload("res://scenes/items/health_item.tscn")

var _failures: int = 0
var _respawns: int = 0


func _initialize() -> void:
	await _test_rules()
	await _test_stage_3()
	await _test_stage_4()
	await _test_stage_5()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_rules() -> void:
	var level: Level = Stages.basic()
	level.fall_respawn_delay = 0.2
	level.game_over_delay = 0.3
	level.ball_respawned.connect(func() -> void: _respawns += 1)
	var item: HealthItem = HEALTH_ITEM.instantiate()
	item.position = Vector3(-6.0, 0.8, 14.0)
	level.add_child(item)
	root.add_child(level)
	await _ticks(10)
	var label: Label = level.get_node("Hud").get_node("%HealthLabel")
	var notice: Label = level.get_node("Hud").get_node("%NoticeLabel")
	_check(level.get_coins_total() == 0, "a health item doesn't count as a coin")
	await _place(level, item.global_position)
	_check(not item.is_collected and notice.visible and notice.text == "HP FULL", "at full health it stays there")
	await _place(level, Vector3(6.0, 0.8, 14.0))
	level._set_health(20)
	await _place(level, item.global_position)
	_check(item.is_collected and level.health == 70 and label.text == "70", "it gives 50 HP (%s)" % label.text)
	_check(notice.visible and notice.text == "+50 HP", "HUD says so")
	await _fall_out(level)
	await _place(level, item.global_position)
	_check(level.health == 45 and item.is_collected, "it doesn't come back after a fall")
	for _i in 2:
		await _fall_out(level)
	_check(level.health == 100 and not item.is_collected, "game over brings it back, with full health")
	level.free()


func _test_stage_3() -> void:
	var level: Level = await _load_stage(3)
	var item: HealthItem = level.get_node("HealthItem")
	var bot := StageBot.new(level, self)
	bot.speed = 3.0
	var pad: Vector3 = (level.get_node("Stage/ExitPad") as Node3D).global_position + Vector3(0.0, 0.0, -1.5)
	await _place(level, pad + Vector3.UP * 0.8)
	var corner := Vector3(item.global_position.x, 0.0, pad.z)
	await bot.go(corner)
	await bot.go(item.global_position)
	_check(item.is_collected and level.health == 70, "stage 3: path beside the seesaw")
	await bot.go(corner)
	await bot.go(pad)
	_finish(level, bot)


func _test_stage_4() -> void:
	var level: Level = await _load_stage(4)
	var item: HealthItem = level.get_node("HealthItem")
	var lift: OscillatingPlatform = level.get_node("Stage/Elevator2")
	var bot := StageBot.new(level, self)
	var low: Vector3 = lift.rest_transform.origin
	await _place(level, Vector3(low.x, -3.4, -65.5))
	await bot.wait_for(lift, low, Vector3(low.x, 0.0, -63.9))
	await bot.go(Vector3(low.x, 0.0, -57.0))
	bot.speed = 3.0
	await bot.go(item.global_position)
	_check(item.is_collected and level.health == 70, "stage 4: under the top platform")
	await bot.wait_for(lift, low, Vector3(low.x, 0.0, -57.0))
	bot.speed = 5.0
	await bot.ride(lift, func() -> bool: return lift.global_position.y > low.y + 4.95)
	_check(level.ball.global_position.y > low.y + 5.0, "and back onto the lift")
	_finish(level, bot)


func _test_stage_5() -> void:
	var level: Level = await _load_stage(5)
	var bot := StageBot.new(level, self)
	var under: HealthItem = level.get_node("HealthItem1")
	var perch: HealthItem = level.get_node("HealthItem2")
	var tiles: Array[Vector3] = []
	for i in range(1, 4):
		tiles.append((level.get_node("Stage/SecretTile%d" % i) as Node3D).global_position)
	var ledge: Vector3 = tiles[0] + Vector3(0.0, 0.0, 2.6)
	await _place(level, ledge + Vector3.UP * 0.8)
	for point: Vector3 in tiles:
		await bot.dash(point, 3.5)
	await bot.go(under.global_position)
	_check(under.is_collected and level.health == 70, "stage 5: tiles under the top platform")
	var grown_back: Array[int] = [0]
	await bot.wait_at(under.global_position, func() -> bool:
		grown_back[0] += 1
		return grown_back[0] > 240)
	tiles.reverse()
	for point: Vector3 in tiles:
		await bot.dash(point, 3.5)
	await bot.go(ledge)
	var plaza: Vector3 = (level.get_node("Stage/Plaza") as Node3D).global_position + Vector3(0.0, 0.0, -4.0)
	_check(bot.falls == 0, "and back once they've regrown")
	await _place(level, plaza + Vector3.UP * 0.8)
	bot.speed = 3.0
	await bot.go(perch.global_position)
	_check(perch.is_collected and level.health > 70, "stage 5: perch behind the plaza")
	await bot.go(plaza)
	_finish(level, bot)


func _load_stage(number: int) -> Level:
	var level: Level = load("res://scenes/levels/stage_%02d.tscn" % number).instantiate()
	level.start_sequence = null  # no opening shot (see test_start_sequence.gd)
	if level.intro_dialogue != null:
		level.intro_dialogue.queue_free()
		level.intro_dialogue = null
	root.add_child(level)
	await _ticks(10)
	level._set_health(20)
	return level


func _finish(level: Level, bot: StageBot) -> void:
	bot.release()
	_check(bot.falls == 0 and not bot._stuck, "there and back without falling")
	level.free()


func _fall_out(level: Level) -> void:
	var before: int = _respawns
	await _place(level, Vector3(0.0, -14.0, 0.0))
	for _i in 200:
		if _respawns > before:
			break
		await physics_frame
	await _ticks(3)


func _place(level: Level, at: Vector3) -> void:
	level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await level.ball.teleported
	level.camera_rig.snap_to_target(0.0)
	await _ticks(3)


func _ticks(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
