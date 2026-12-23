extends SceneTree
## Headless check for the character inside the ball (follows without spinning,
## faces travel, picks animations, reacts to the level).
## Run: godot --headless --path . --script res://tests/test_ball_character.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0


func _initialize() -> void:
	var level: Level = Stages.basic()
	root.add_child(level)
	var ball: Ball = level.get_node("Ball")
	var character: BallCharacter = ball.get_node("Character")
	level.level_timer.time_limit = 999.0

	# 1. At rest: centred in the ball, upright, idling, and on the ground.
	await _wait_physics(60)
	await process_frame
	_check(character.top_level, "character ignores the ball's transform (top_level)")
	_check(character.global_position.distance_to(ball.global_position) < 0.02,
		"character sits at the ball's centre")
	_check(_tilt_from_upright(character) < 1.0, "character stands upright at rest")
	_check(ball.is_on_ground(), "ball reports it is on the ground")
	_check(character.get_current_animation() == BallCharacter.ANIM_IDLE, "idle at rest")

	# 2. Rolling: the ball spins a lot, the character stays upright (within its lean)
	#    and faces the way the ball is going.
	var ball_turned: float = 0.0
	var worst_tilt: float = 0.0
	Input.action_press("tilt_forward")
	for _i in 90:
		await physics_frame
		ball_turned += rad_to_deg(ball.angular_velocity.length() / 60.0)
		worst_tilt = maxf(worst_tilt, _tilt_from_upright(character))
	await process_frame
	_check(ball_turned > 90.0, "ball spins while rolling (%.0f°)" % ball_turned)
	_check(worst_tilt <= character.max_lean_degrees + 1.0,
		"character never tips past its lean (max %.1f° of %.0f°)" % [worst_tilt, character.max_lean_degrees])
	var flat_velocity := Vector3(ball.linear_velocity.x, 0.0, ball.linear_velocity.z).normalized()
	var facing := Vector3(-character.global_basis.z.x, 0.0, -character.global_basis.z.z).normalized()
	_check(facing.dot(flat_velocity) > 0.95, "character faces the direction of travel (dot %.2f)"
		% facing.dot(flat_velocity))
	_check(character.get_current_animation() == BallCharacter.ANIM_RUN, "runs while rolling")
	var playback: float = character.get_node("AnimationPlayer").speed_scale
	_check(playback > 1.0, "run plays faster at speed (%.2fx at %.1f m/s)"
		% [playback, ball.linear_velocity.length()])
	# process_frame fires before nodes update, so allow one frame of travel.
	var one_frame: float = ball.linear_velocity.length() / 60.0
	var gap: float = character.global_position.distance_to(ball.get_global_transform_interpolated().origin)
	_check(gap < one_frame + 0.02, "character keeps up with the ball (%.3f m, one frame = %.3f m)"
		% [gap, one_frame])
	Input.action_release("tilt_forward")

	# 3. Airborne: dropped from a height it plays the air clip, then lands out of it.
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.0, 10.0)))
	await ball.teleported
	await _wait_physics(20)
	await process_frame
	_check(not ball.is_on_ground(), "ball is off the ground mid-drop")
	_check(character.get_current_animation() == BallCharacter.ANIM_AIR, "air clip while falling")
	await _wait_physics(60)
	await process_frame
	_check(ball.is_on_ground() and character.get_current_animation() != BallCharacter.ANIM_AIR,
		"leaves the air clip after landing (%s)" % character.get_current_animation())

	# 4. Lost control: fast enough, the character tumbles head over heels with
	#    the roll clip, then rights itself once the ball slows down.
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 14.0)))
	await ball.teleported
	await _wait_physics(2)
	ball.linear_velocity = Vector3(0.0, 0.0, -(character.roll_min_speed + 4.0))
	var most_tumbled: float = 0.0
	var saw_roll_clip: bool = false
	for _i in 30:
		await physics_frame
		most_tumbled = maxf(most_tumbled, _tilt_from_upright(character))
		saw_roll_clip = saw_roll_clip or character.get_current_animation() == BallCharacter.ANIM_ROLL
	_check(character.is_rolling() and saw_roll_clip, "loses control at speed (roll clip)")
	_check(most_tumbled > 150.0, "character tumbles head over heels (%.0f° from upright)" % most_tumbled)
	var stopped_rolling: bool = false
	for _i in 300:
		await physics_frame
		if not character.is_rolling():
			stopped_rolling = true
			break
	var exit_speed: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	_check(stopped_rolling and exit_speed <= character.roll_exit_speed + 0.2,
		"regains control below roll_exit_speed (%.1f m/s)" % exit_speed)
	await _wait_physics(60)
	await process_frame
	_check(_tilt_from_upright(character) <= character.max_lean_degrees + 1.0,
		"character is upright again (%.1f°)" % _tilt_from_upright(character))
	_check(character.get_current_animation() == BallCharacter.ANIM_RUN
		or character.get_current_animation() == BallCharacter.ANIM_IDLE,
		"back to run/idle after the roll (%s)" % character.get_current_animation())

	# 5. Level reactions: celebrate on goal, panic on falling out, normal after respawn.
	level.level_completed.emit()
	await process_frame
	_check(character.get_current_animation() == BallCharacter.ANIM_CELEBRATE, "celebrates on goal")
	level.ball_fell_out.emit()
	await process_frame
	_check(character.get_current_animation() == BallCharacter.ANIM_PANIC, "panics when falling out")
	level.respawn_started.emit()
	await _wait_physics(5)
	await process_frame
	var after_respawn: StringName = character.get_current_animation()
	_check(after_respawn == BallCharacter.ANIM_IDLE or after_respawn == BallCharacter.ANIM_RUN,
		"back to normal after respawn (%s)" % after_respawn)

	# 6. At its model_scale, the capsule's ends stay inside the shell through every clip.
	var player: AnimationPlayer = character.get_node("AnimationPlayer")
	var model: Node3D = character.get_node("Model")
	var capsule: CapsuleMesh = (character.get_node("Model/Body") as MeshInstance3D).mesh
	var shell_radius: float = ball.ball_radius
	var furthest: float = 0.0
	var furthest_clip: StringName = &""
	for clip: StringName in player.get_animation_list():
		var length: float = player.get_animation(clip).length
		player.play(clip)
		var time: float = 0.0
		while time <= length:
			player.seek(time, true)
			var to_model: Transform3D = character.global_transform * model.transform
			for end_y: float in [capsule.height * 0.5, -capsule.height * 0.5]:
				var reach: float = (to_model * Vector3(0.0, end_y, 0.0)).distance_to(character.global_position)
				if reach > furthest:
					furthest = reach
					furthest_clip = clip
			time += 0.02
	_check(furthest < shell_radius - 0.01,
		"character fits inside the ball in every clip (furthest %.3f m, in '%s', shell %.2f m)"
		% [furthest, furthest_clip, shell_radius])

	# 7. ball_radius resizes collision, shell and shadow together, at runtime too.
	var saved_radius: float = ball.ball_radius
	var new_radius: float = saved_radius + 0.3
	ball.ball_radius = new_radius
	var collision_radius: float = ((ball.get_node("CollisionShape3D") as CollisionShape3D).shape as SphereShape3D).radius
	var shell_mesh: SphereMesh = (ball.get_node("Shell") as MeshInstance3D).mesh
	var shadow_mesh: SphereMesh = (ball.get_node("ShadowCaster") as MeshInstance3D).mesh
	_check(is_equal_approx(collision_radius, new_radius) and is_equal_approx(shell_mesh.radius, new_radius)
		and is_equal_approx(shell_mesh.height, new_radius * 2.0) and is_equal_approx(shadow_mesh.radius, new_radius),
		"ball_radius resizes collision, shell and shadow (%.2f m)" % new_radius)
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, new_radius + 0.2, 10.0)))
	await ball.teleported
	await _wait_physics(60)
	_check(absf(ball.global_position.y - new_radius) < 0.03,
		"resized ball rests on the floor at its new radius (y %.3f)" % ball.global_position.y)
	var fresh: Ball = (load("res://scenes/ball/ball.tscn") as PackedScene).instantiate()
	root.add_child(fresh)
	var fresh_radius: float = ((fresh.get_node("CollisionShape3D") as CollisionShape3D).shape as SphereShape3D).radius
	_check(is_equal_approx(fresh_radius, saved_radius),
		"resizing one ball leaves other balls alone (%.2f m, saved size %.2f m)" % [fresh_radius, saved_radius])
	fresh.queue_free()

	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _tilt_from_upright(node: Node3D) -> float:
	return rad_to_deg(node.global_basis.y.angle_to(Vector3.UP))


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
