extends SceneTree
## Headless check that the characters' stats change how the ball plays, and that
## an average character plays exactly like the plain ball.
## Run: godot --headless --path . --script res://tests/test_character_handling.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	var plain: Dictionary = await _measure(null)
	_check(_same(plain, await _measure(CharacterData.new())), "3 in everything plays like the plain ball")

	var strong := CharacterData.new()
	strong.speed = 5
	strong.brake = 5
	strong.weight = 5
	strong.air = 5
	var best: Dictionary = await _measure(strong)
	var weak := CharacterData.new()
	weak.speed = 1
	weak.brake = 1
	weak.weight = 1
	weak.air = 1
	var worst: Dictionary = await _measure(weak)
	_check(worst.speed < plain.speed and plain.speed < best.speed, "speed: gets going faster")
	_check(worst.brake > plain.brake and plain.brake > best.brake, "brake: stops sooner by tilting back")
	_check(worst.coast > plain.coast and plain.coast > best.coast, "brake: and by letting go")
	_check(worst.air < plain.air and plain.air < best.air, "air: steers further in the air")
	_check(is_equal_approx(worst.fall, plain.fall) and is_equal_approx(best.fall, plain.fall), "but falls just as fast")
	_check(worst.bumper > plain.bumper and plain.bumper > best.bumper, "weight: thrown less by bumpers")
	_check(worst.crash > plain.crash and plain.crash > best.crash, "weight: and by crashes")

	# The chosen character's stats reach the ball in a stage.
	var progress: PlayerProgress = root.get_node("GameProgress")
	for character: CharacterData in CharacterCatalog.get_all():
		await _measure(character)
		progress.selected_character = character.id
		var level: Level = Stages.basic()
		root.add_child(level)
		var handling: CharacterHandling = level.ball.get_node("Handling")
		_check(is_equal_approx(level.ball.ground_control, 1.0 + (character.speed - 3) * handling.speed_step)
			and is_equal_approx(level.ball.knockback, 1.0 - (character.weight - 3) * handling.weight_step), "%s handles by their stats" % character.id)
		level.free()
	progress.clear()

	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Puts a ball through the same short tests every time.
func _measure(character: CharacterData) -> Dictionary:
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Stages.STAGE_LAYER
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	floor_shape.shape = box
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	var ball: Ball = load("res://scenes/ball/ball.tscn").instantiate()
	world.add_child(ball)
	if character != null:
		(ball.get_node("Handling") as CharacterHandling).apply(character)
	var tilted: Vector3 = Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(23.0))  # pulls toward -Z
	var tilted_back: Vector3 = Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(-23.0))
	var results: Dictionary = {}

	await _place(ball, Vector3(0.0, 0.75, 50.0))
	ball.set_gravity_direction(tilted)
	await _steps(60)
	results.speed = absf(ball.linear_velocity.z)

	await _place(ball, Vector3(0.0, 0.75, 50.0))
	await _roll(ball, 12.0)
	ball.set_gravity_direction(tilted_back)
	await _steps(30)
	results.brake = -ball.linear_velocity.z

	await _place(ball, Vector3(0.0, 0.75, 50.0))
	await _roll(ball, 12.0)
	await _steps(60)
	results.coast = -ball.linear_velocity.z

	await _place(ball, Vector3(0.0, 30.0, 50.0))
	ball.set_gravity_direction(tilted)
	await _steps(60)
	results.air = 50.0 - ball.global_position.z
	results.fall = ball.global_position.y

	var bumper: Bumper = load("res://scenes/stage_parts/bumper.tscn").instantiate()
	world.add_child(bumper)
	await _place(ball, Vector3(0.0, 0.75, 4.0))
	await _roll(ball, 6.0)
	results.bumper = 0.0
	for _i in 60:
		await physics_frame
		results.bumper = maxf(results.bumper, ball.linear_velocity.z)
	bumper.free()

	var wall := floor_body.duplicate() as StaticBody3D
	wall.rotation.x = PI * 0.5
	world.add_child(wall)
	await _place(ball, Vector3(0.0, 0.75, 6.0))
	await _roll(ball, 14.0)
	results.crash = 0.0
	for _i in 60:
		await physics_frame
		results.crash = maxf(results.crash, ball.linear_velocity.y)
	world.free()
	print("       %s" % results)
	return results


func _place(ball: Ball, at: Vector3) -> void:
	ball.set_gravity_direction(Vector3.DOWN)
	ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await ball.teleported
	await _steps(5)


## Already rolling toward -Z, spin included.
func _roll(ball: Ball, speed: float) -> void:
	ball.linear_velocity = Vector3(0.0, 0.0, -speed)
	ball.angular_velocity = Vector3(-speed / ball.ball_radius, 0.0, 0.0)
	await physics_frame


func _steps(count: int) -> void:
	for _i in count:
		await physics_frame


func _same(a: Dictionary, b: Dictionary) -> bool:
	return a.keys().all(func(key: String) -> bool: return absf(a[key] - b[key]) < 0.01)


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
