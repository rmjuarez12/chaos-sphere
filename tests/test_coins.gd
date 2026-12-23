extends SceneTree
## Headless check for coins: the goal stays locked until every coin is
## collected; collected coins survive falls and only come back on game over.
## Run: godot --headless --path . --script res://tests/test_coins.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _ball: Ball
var _completed: int = 0
var _locked_reports: Array[int] = []
var _last_count: Vector2i = Vector2i(-1, -1)


func _initialize() -> void:
	var level: Level = Stages.coins()
	level.fall_respawn_delay = 0.2
	level.game_over_delay = 0.3
	level.level_completed.connect(func() -> void: _completed += 1)
	level.goal_locked.connect(func(left: int) -> void: _locked_reports.append(left))
	level.coins_changed.connect(func(got: int, total: int) -> void: _last_count = Vector2i(got, total))
	root.add_child(level)
	level.level_timer.time_limit = 999.0
	_ball = level.get_node("Ball")
	var goal: Goal = level.get_node("Goal")
	var coins: Array[Node] = level.get_node("Coins").get_children()
	var coin_label: Label = level.get_node("Hud").get_node("%CoinLabel")
	var goal_sign: Label3D = goal.get_node("Label3D")
	await _wait_physics(10)

	# 1. Start: every coin counted, goal locked and saying so, HUD counter shown.
	_check(level.get_coins_total() == 5 and level.coins_collected == 0, "level finds its 5 coins")
	_check(goal.is_locked and goal_sign.text == "5 COINS LEFT", "goal starts locked (%s)" % goal_sign.text)
	_check(coin_label.visible and coin_label.text == "COINS 0/5", "HUD shows the coin count (%s)" % coin_label.text)

	# 2. Reaching the goal with coins missing: no goal, a warning, play goes on.
	await _put_ball_in_goal(goal)
	_check(_completed == 0 and level.state == Level.State.PLAYING, "locked goal does not complete the level")
	_check(_locked_reports == [5], "locked goal reports the coins left (%s)" % [_locked_reports])

	# 3. Collecting: each coin counts once; the goal stays locked until the last.
	for i in 4:
		await _place_ball((coins[i] as Node3D).global_position)
	_check(level.coins_collected == 4 and _last_count == Vector2i(4, 5), "4 pickups counted (%s)" % _last_count)
	await _place_ball((coins[0] as Node3D).global_position + Vector3(0.0, 0.0, 4.0))
	await _place_ball((coins[0] as Node3D).global_position)
	_check(level.coins_collected == 4, "a collected coin cannot be collected again")
	_check(goal.is_locked and goal_sign.text == "1 COIN LEFT", "one missing coin keeps the goal locked (%s)"
		% goal_sign.text)
	_check(coin_label.text == "COINS 4/5", "HUD follows the count (%s)" % coin_label.text)

	# 4. Falling out keeps the coins collected so far.
	await _fall_out()
	var kept: bool = coins.slice(0, 4).all(func(coin: Node) -> bool: return (coin as Coin).is_collected)
	_check(level.health == 75 and kept and level.coins_collected == 4 and goal.is_locked,
		"falling out keeps collected coins (%d)" % level.coins_collected)
	_check(coin_label.text == "COINS 4/5", "HUD keeps the count (%s)" % coin_label.text)

	# 4b. Game over is the only thing that brings every coin back.
	level.health = 1
	await _fall_out()  # game over, then the stage restarts
	var all_back: bool = coins.all(func(coin: Node) -> bool: return not (coin as Coin).is_collected)
	_check(level.health == 100 and all_back and level.coins_collected == 0 and goal.is_locked,
		"game over brings every coin back")
	_check(coin_label.text == "COINS 0/5", "HUD resets with the coins (%s)" % coin_label.text)

	# 5. Collect all of them, then the goal works.
	for coin: Node in coins:
		await _place_ball((coin as Node3D).global_position)
	_check(level.coins_collected == 5 and not goal.is_locked and goal_sign.text == "GOAL",
		"all coins unlock the goal (%s)" % goal_sign.text)
	await _put_ball_in_goal(goal)
	_check(_completed == 1, "unlocked goal completes the level")

	# 6. A level without coins: goal open from the start, no coin counter.
	level.queue_free()
	await process_frame
	var plain: Level = Stages.basic()
	root.add_child(plain)
	await _wait_physics(5)
	_check(not (plain.get_node("Goal") as Goal).is_locked, "goal is open in a level without coins")
	_check(not (plain.get_node("Hud").get_node("%CoinLabel") as Label).visible, "coin counter hidden without coins")

	# Let the audio server release pickup and impact sounds before quitting.
	for _i in 10:
		await process_frame
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Drops the ball into the goal gate, then moves it back out in front.
func _put_ball_in_goal(goal: Goal) -> void:
	await _place_ball(goal.global_position + Vector3(0.0, _ball.ball_radius, 0.0))
	await _wait_physics(3)
	await _place_ball(goal.global_position + Vector3(0.0, _ball.ball_radius, 3.0))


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


## Drops the ball out of the stage and waits until it is back at the spawn
## (after a plain respawn, or after the game over screen).
func _fall_out() -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -14.0, -10.0)))
	await _ball.teleported
	var level: Level = _ball.get_parent() as Level
	for _i in 300:
		await physics_frame
		if level.state == Level.State.PLAYING and _ball.global_position.y > -1.0:
			break
	await _wait_physics(3)
