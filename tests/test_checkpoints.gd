extends SceneTree
## Headless check for section gates and checkpoints: a gate blocks until its own
## section's coins are collected, a checkpoint becomes the respawn point (with
## its time, and coins kept), and a game over resets both.
## Run: godot --headless --path . --script res://tests/test_checkpoints.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _level: Level
var _ball: Ball
var _respawns: int = 0


func _initialize() -> void:
	_level = Stages.gated()
	_level.fall_respawn_delay = 0.2
	_level.game_over_delay = 0.3
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	root.add_child(_level)
	_ball = _level.ball
	var gate: SectionGate = _level.get_node("Stage/Gate")
	var gate_sign: Label3D = gate.get_node("Sign")
	var checkpoint: Checkpoint = _level.get_node("Checkpoint")
	var coins: Array[Node] = _level.get_node("Coins/Section1").get_children()
	var dialogue: DialogueBox = _level.checkpoint_dialogue
	var timer: LevelTimer = _level.level_timer
	await _wait_physics(10)

	# 1. Closed gate: says what's missing and stops the ball.
	_check(not gate.is_open and gate_sign.visible and gate_sign.text == "2 COINS LEFT",
		"gate starts closed, counting only its own section (%s)" % gate_sign.text)
	await _roll_at_gate()
	_check(_ball.global_position.z > gate.global_position.z, "closed gate stops the ball")

	# 2. The last coin of the section opens it.
	await _place_ball((coins[0] as Node3D).global_position)
	_check(not gate.is_open and gate_sign.text == "1 COIN LEFT", "one coin is not enough (%s)" % gate_sign.text)
	await _place_ball((coins[1] as Node3D).global_position)
	_check(gate.is_open and not gate_sign.visible, "every coin of the section opens the gate")
	_check(_level.get_coins_left() == 1, "while the next section's coin is still out there")

	# 3. Rolling through reaches the checkpoint; its message pauses the game once.
	_level._set_health(50)
	await _roll_at_gate()
	_check(_ball.global_position.z < gate.global_position.z, "open gate lets the ball through")
	for _i in 90:
		if paused:
			break
		await physics_frame
	_check(checkpoint.is_reached and dialogue.visible and paused, "checkpoint shows its message, game paused")
	var held_time: float = timer.time_remaining
	var held_at: Vector3 = _ball.global_position
	await _wait_physics(40)
	_check(timer.time_remaining == held_time and _ball.global_position == held_at, "clock and ball wait")
	dialogue.close()
	await _wait_physics(2)
	_check(not paused and _ball.linear_velocity.length() > 1.0, "the ball rolls on afterwards")

	var notice: Label = _level.get_node("Hud").get_node("%NoticeLabel")
	_check(notice.visible and notice.text == "CHECKPOINT!  +25 HP", "HUD shows a checkpoint notice")

	_check(_level.health == 75, "reaching it gives 25 HP back (%d)" % _level.health)

	# 4. A fall respawns at the checkpoint, with coins, open gate and its time.
	await _fall_out()
	_check(_ball.global_position.distance_to(checkpoint.global_position) < 1.0, "fall respawns at the checkpoint")
	_check(_level.health == 50 and _level.coins_collected == 2 and gate.is_open, "costs HP, keeps coins and gate")
	_check(absf(timer.time_remaining - held_time) < 0.3,
		"clock continues from the checkpoint (%.1f s of %.1f s)" % [timer.time_remaining, held_time])
	var facing: Vector3 = -_level.camera_rig.global_basis.z
	_check(facing.dot(Vector3.LEFT) > 0.99, "camera faces the checkpoint's respawn direction")
	_check(not dialogue.visible, "no second message")

	# 5. Arriving late still leaves the checkpoint's minimum time.
	checkpoint.min_time = 50.0
	_level._checkpoint_time = 3.0
	await _fall_out()
	_check(absf(timer.time_remaining - 50.0) < 0.3, "late arrival gets the minimum time (%.1f s)" % timer.time_remaining)

	# 6. Game over starts from scratch.
	_check(_level.health == 25, "a checkpoint only gives its HP once (%d)" % _level.health)
	await _fall_out()
	_check(_level.health == 100 and _level.coins_collected == 0, "falling with 25 HP is game over")
	_check(_ball.global_position.distance_to(_level.spawn_point.global_position) < 0.5
		and not gate.is_open and gate_sign.visible and not checkpoint.is_reached,
		"back at the start, gate closed, checkpoint cleared")
	_check(absf(timer.time_remaining - timer.time_limit) < 0.3, "with the full clock")
	await _roll_at_gate()
	_check(_ball.global_position.z > gate.global_position.z, "closed gate blocks again")

	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Rolls the ball from in front of the gate straight at it.
func _roll_at_gate() -> void:
	await _place_ball(Vector3(0.0, _ball.ball_radius, -1.0))
	_ball.linear_velocity = Vector3(0.0, 0.0, -12.0)
	await _wait_physics(45)


func _fall_out() -> void:
	var before: int = _respawns
	await _place_ball(Vector3(0.0, -14.0, 0.0))
	for _i in 200:
		if _respawns > before:
			break
		await physics_frame
	await _wait_physics(3)


func _place_ball(at: Vector3) -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _ball.teleported
	await _wait_physics(2)


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
