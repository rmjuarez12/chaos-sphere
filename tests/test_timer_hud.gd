extends SceneTree
## Headless check for step 4a (level timer states, time over, HUD readout and messages).
## Run: godot --headless --path . --script res://tests/test_timer_hud.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _states_seen: Array[LevelTimer.State] = []
var _respawn_count: int = 0
var _fell_count: int = 0


func _initialize() -> void:
	# Pure formatting checks.
	_check(Hud.format_time(59.876) == "59.87", "format 59.876 -> 59.87")
	_check(Hud.format_time(9.5) == "09.50", "format 9.5 -> 09.50")
	_check(Hud.format_time(-1.0) == "00.00", "format never goes negative")

	var level: Level = Stages.basic()
	var timer: LevelTimer = level.get_node("LevelTimer")
	timer.time_limit = 4.0
	timer.warning_threshold = 2.0
	level.fall_respawn_delay = 0.2
	level.time_over_delay = 0.3
	timer.state_changed.connect(func(s: LevelTimer.State) -> void: _states_seen.append(s))
	level.ball_respawned.connect(func() -> void: _respawn_count += 1)
	level.ball_fell_out.connect(func() -> void: _fell_count += 1)
	root.add_child(level)
	var ball: Ball = level.get_node("Ball")
	var hud: Hud = level.get_node("Hud")
	var timer_label: Label = hud.get_node("%TimerLabel")
	var message_label: Label = hud.get_node("%MessageLabel")

	# 1. Start: timer running, NORMAL, white readout, no message.
	await _wait_until(func() -> bool: return _respawn_count == 1, 30)
	await _wait_physics(1)
	_check(timer.is_running and timer.state == LevelTimer.State.NORMAL, "timer starts running in NORMAL")
	_check(timer_label.get_theme_color("font_color") == hud.normal_color, "readout uses normal colour")
	_check(not message_label.visible, "no message at start")

	# 2. Falling out pauses the timer and shows FALL OUT.
	Input.action_press("tilt_left")
	await _wait_until(func() -> bool: return _fell_count > 0, 400)
	Input.action_release("tilt_left")
	var paused_at: float = timer.time_remaining
	await _wait_physics(6)
	_check(_fell_count == 1 and is_equal_approx(timer.time_remaining, paused_at),
		"fall out pauses the timer (%.2f s left)" % paused_at)
	_check(message_label.visible and message_label.text == hud.fall_out_text, "FALL OUT message shown")

	# 3. Respawn refills the timer and clears the message.
	await _wait_until(func() -> bool: return _respawn_count == 2, 60)
	await _wait_physics(1)
	_check(timer.time_remaining > 3.9 and timer.is_running, "respawn refills and restarts the timer")
	_check(not message_label.visible, "message hidden after respawn")

	# 4. Crossing the threshold enters WARNING and recolours the readout.
	_states_seen.clear()
	await _wait_until(func() -> bool: return timer.state == LevelTimer.State.WARNING, 180)
	_check(_states_seen == [LevelTimer.State.WARNING],
		"WARNING state entered once at threshold (%.2f s left)" % timer.time_remaining)
	_check(timer.time_remaining <= 2.0 and timer.time_remaining > 1.9, "WARNING starts at the threshold")
	_check(timer_label.get_theme_color("font_color") == hud.warning_color, "readout turns warning colour")

	# 5. Reaching zero: TIME OVER, ball frozen, input off.
	await _wait_until(func() -> bool: return timer.state == LevelTimer.State.EXPIRED, 180)
	await _wait_physics(2)
	_check(timer_label.text == "00.00", "readout shows 00.00")
	_check(message_label.visible and message_label.text == hud.time_over_text, "TIME OVER message shown")
	_check(ball.freeze and not level.tilt_controller.input_enabled, "ball held and input off on time over")

	# 6. After time over the attempt restarts in NORMAL.
	await _wait_until(func() -> bool: return _respawn_count == 3, 60)
	await _wait_physics(1)
	_check(timer.state == LevelTimer.State.NORMAL and timer.is_running, "time over restarts the attempt")
	_check(timer_label.get_theme_color("font_color") == hud.normal_color, "readout back to normal colour")

	# 7. Reaching the goal stops the timer and shows GOAL!.
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, -16.0)))
	await _wait_physics(5)
	Input.action_press("tilt_forward")
	await _wait_until(func() -> bool: return level.state == Level.State.GOAL_REACHED, 200)
	Input.action_release("tilt_forward")
	var stopped_at: float = timer.time_remaining
	await _wait_physics(10)
	_check(level.state == Level.State.GOAL_REACHED, "goal reached")
	_check(is_equal_approx(timer.time_remaining, stopped_at), "goal stops the timer")
	_check(message_label.visible and message_label.text == hud.goal_text, "GOAL! message shown")

	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _wait_until(condition: Callable, max_frames: int) -> bool:
	for _i in max_frames:
		if condition.call():
			return true
		await physics_frame
	return condition.call()


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
