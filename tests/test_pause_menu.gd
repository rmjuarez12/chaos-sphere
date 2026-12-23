extends SceneTree
## Headless check for the pause menu: opens and closes with the real keys,
## freezes the game, only while the player is in control; retry goes back to the
## checkpoint for some HP; restart starts the stage over with the HP it
## was entered with; and it fits the screen.
## Run: godot --headless --path . --script res://tests/test_pause_menu.gd

const Stages := preload("res://tests/stage_fixtures.gd")
const PAUSE_MENU := preload("res://scenes/ui/pause_menu.tscn")
const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]

var _failures: int = 0
var _level: Level
var _menu: PauseMenu
var _respawns: int = 0


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_level = Stages.gated()
	_level.fall_respawn_delay = 0.2
	_level.checkpoint_dialogue = null
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	_menu = PAUSE_MENU.instantiate()
	_menu.level = _level
	_level.add_child(_menu)
	root.add_child(_level)
	await _wait_physics(10)
	var ball: Ball = _level.ball
	var resume: Button = _menu.get_node("%ResumeButton")
	var retry: Button = _menu.get_node("%RetryButton")
	var restart: Button = _menu.get_node("%RestartButton")
	var quit_button: Button = _menu.get_node("%QuitButton")

	# 1. Esc freezes everything.
	_check(not _menu.visible, "closed at the start")
	ball.linear_velocity = Vector3(0.0, 0.0, -2.0)
	await _press(KEY_ESCAPE)
	var held_at: Vector3 = ball.global_position
	var held_time: float = _level.level_timer.time_remaining
	await _wait_physics(30)
	_check(_menu.visible and paused, "Esc opens it")
	_check(ball.global_position == held_at and _level.level_timer.time_remaining == held_time, "ball and clock freeze")
	_check(resume.has_focus(), "Resume is selected")
	_check(_is_marked(resume), "and highlighted")

	# 2. Keyboard / gamepad moves through the buttons.
	await _press(KEY_DOWN)
	_check(retry.has_focus() and "start point" in (_menu.get_node("%HintLabel") as Label).text, "down selects Retry (no checkpoint yet)")
	await _press(KEY_DOWN)
	_check(restart.has_focus() and "(100)" in (_menu.get_node("%HintLabel") as Label).text, "then Restart, which tells the HP")
	for _i in 3:
		await _press(KEY_DOWN)
	_check(quit_button.has_focus() and _is_marked(quit_button), "then Options, Back to title and Quit, with the highlight")
	for _i in 5:
		await _press(KEY_UP)

	# 3. Every way out resumes play as it was.
	await _press(KEY_ENTER)
	_check(not _menu.visible and not paused, "Resume closes it")
	await _wait_physics(3)
	_check(ball.global_position != held_at, "and the ball rolls on")
	await _press(KEY_P)
	_check(paused, "P opens it")
	await _press(KEY_ESCAPE)
	_check(not paused and not _menu.visible, "Esc closes it")
	await _press_button(JOY_BUTTON_START)
	_check(paused, "gamepad Start opens it")
	await _press_button(JOY_BUTTON_B)
	_check(not paused, "gamepad B closes it")
	await _press_button(JOY_BUTTON_START)
	await _press_button(JOY_BUTTON_A)
	_check(not paused, "gamepad A presses the selected button")

	# 4. Not while falling, respawning or in a message.
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -14.0, 0.0)))
	await ball.teleported
	for _i in 200:
		if _level.state != Level.State.PLAYING:
			break
		await physics_frame
	await _press(KEY_ESCAPE)
	_check(not paused and not _menu.visible, "can't pause while falling out")
	await _until_respawn(1)
	_check(_level.health == 75, "the fall cost 25 HP")

	# 5. Restart: everything back, lost HP too.
	_collect(0)
	_collect(1)
	var gate: SectionGate = _level.get_node("Stage/Gate")
	var checkpoint: Checkpoint = _level.get_node("Checkpoint")
	_check(gate.is_open, "gate open before the restart")
	await _restart()
	_check(_level.coins_collected == 0 and not gate.is_open, "restart brings coins and gate back")
	_check(_level.health == 100 and _level.damage_taken == 0, "with the HP the stage was entered with (%d)" % _level.health)
	_check(absf(_level.level_timer.time_remaining - _level.level_timer.time_limit) < 0.2, "full clock")

	# 6. A checkpoint gives some HP back.
	_level._set_health(75)
	_collect(0)
	_collect(1)
	ball.reset_to(checkpoint.get_respawn_transform(ball.ball_radius))
	await ball.teleported
	await _wait_physics(5)
	_check(_level.health == 100 and checkpoint.is_reached, "checkpoint gives 25 HP")

	# 7. Retry: some HP for a trip back to the checkpoint; coins and gate stay.
	var time_at_checkpoint: float = _level.level_timer.time_remaining
	ball.reset_to(_level.spawn_point.global_transform)
	await ball.teleported
	await _wait_physics(60)
	await _retry()
	_check(_level.health == 75, "retry costs 25 HP (%d)" % _level.health)
	_check(ball.global_position.distance_to(checkpoint.get_respawn_transform(ball.ball_radius).origin) < 0.3, "ball at the checkpoint")
	_check(_level.coins_collected == 2 and gate.is_open and checkpoint.is_reached, "coins, gate and checkpoint stay")
	_check(_level.level_timer.time_remaining > time_at_checkpoint - 0.3, "clock as at the checkpoint")
	await _retry()
	_check(_level.health == 50, "and again (%d)" % _level.health)
	_level._set_health(25)

	# 8. Not without enough HP: it can be selected to see why, but does nothing.
	var respawns_before: int = _respawns
	await _press(KEY_ESCAPE)
	await _press(KEY_DOWN)
	_check(retry.disabled and retry.has_focus() and "enough left" in (_menu.get_node("%HintLabel") as Label).text, "no retry without enough HP, and it says why")
	_check((_menu.get_node("%Cursor") as MenuCursor).is_disabled and _is_marked(retry), "with a grey highlight")
	await _press(KEY_ENTER)
	_check(paused and _level.health == 25 and _respawns == respawns_before, "pressing it does nothing")
	await _press(KEY_ESCAPE)
	_level._set_health(90)
	await _press(KEY_ESCAPE)
	_check(not retry.disabled, "back once there's HP to spare")
	await _press(KEY_ESCAPE)

	# 9. Restart after a checkpoint. HP recovered in the stage don't add up.
	_level.entry_health = 80
	await _restart()
	_check(_level.health == 80 and not checkpoint.is_reached, "restart takes the recovered HP back (%d)" % _level.health)
	_check(ball.global_position.distance_to(_level.spawn_point.global_position) < 0.3, "ball at the start, not the checkpoint")
	_level.free()

	await _test_retry_shard()
	await _test_layout()
	_test_stages()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Retry before any checkpoint: from the start, coins kept, shard put back.
func _test_retry_shard() -> void:
	_level = Stages.coins()
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	_menu = PAUSE_MENU.instantiate()
	_menu.level = _level
	_level.add_child(_menu)
	root.add_child(_level)
	await _wait_physics(10)
	var shard: StarShard = _level.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is StarShard)[0]
	var coin: Coin = _level.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is Coin)[0]
	shard._on_body_entered(_level.ball)
	coin._on_body_entered(_level.ball)
	_check(_level.shard_held and _level.coins_collected == 1, "holding the shard and a coin")
	var health_before: int = _level.health
	await _retry()
	_check(not _level.shard_held and not shard.is_collected, "retry puts the shard back")
	_check(_level.coins_collected == 1 and _level.health == health_before - 25, "but keeps the coin, for 25 HP")
	_check(_level.ball.global_position.distance_to(_level.spawn_point.global_position) < 0.3, "ball at the start")
	_level.free()


func _test_layout() -> void:
	for size: Vector2i in SIZES:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var menu: PauseMenu = PAUSE_MENU.instantiate()
		viewport.add_child(menu)
		menu.show()
		(menu.get_node("%HintLabel") as Label).text = menu.restart_hint % 100  # longest hint
		await process_frame
		await process_frame
		var rect: Rect2 = (menu.get_node("%Panel") as Control).get_global_rect()
		_check(Rect2(Vector2.ZERO, Vector2(size)).encloses(rect), "fits at %s (%s)" % [size, rect])
		viewport.free()


func _test_stages() -> void:
	for number in range(1, 6):
		var level: Level = load("res://scenes/levels/stage_%02d.tscn" % number).instantiate()
		var menu := level.get_node_or_null("PauseMenu") as PauseMenu
		_check(menu != null and menu.level == level, "stage %d has it" % number)
		level.free()


## The highlight is behind this button.
func _is_marked(button: Button) -> bool:
	var cursor: MenuCursor = _menu.get_node("%Cursor")
	return is_equal_approx(cursor.global_position.y, button.global_position.y) and is_equal_approx(cursor.size.y, button.size.y)


func _retry() -> void:
	var before: int = _respawns
	await _press(KEY_ESCAPE)
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	await _until_respawn(before)


func _restart() -> void:
	var before: int = _respawns
	await _press(KEY_ESCAPE)
	await _press(KEY_DOWN)
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_check(not paused, "restart unpauses")
	await _until_respawn(before)


func _until_respawn(before: int) -> void:
	for _i in 200:
		if _respawns > before:
			break
		await physics_frame
	await _wait_physics(3)


func _collect(index: int) -> void:
	(_level.get_node("Coins/Section1").get_child(index) as Coin)._on_body_entered(_level.ball)


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		await _send(event)


func _press_button(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		await _send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
