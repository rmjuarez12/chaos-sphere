extends SceneTree
## Headless check for impact feedback (Ball.impacted -> star burst + clank).
## Run: godot --headless --path . --script res://tests/test_impacts.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _impacts: Array[Dictionary] = []


func _initialize() -> void:
	var level: Level = Stages.basic()
	root.add_child(level)
	level.level_timer.time_limit = 999.0
	var ball: Ball = level.get_node("Ball")
	var feedback: ImpactFeedback = ball.get_node("ImpactFeedback")
	ball.impacted.connect(func(at: Vector3, normal: Vector3, strength: float) -> void:
		_impacts.append({"position": at, "normal": normal, "strength": strength}))
	await _wait_physics(60)

	# 1. Resting and gentle rolling never count as impacts.
	_impacts.clear()
	await _wait_physics(30)
	_check(_impacts.is_empty(), "no impacts while resting (%d)" % _impacts.size())
	Input.action_press("tilt_forward")
	await _wait_physics(60)
	Input.action_release("tilt_forward")
	await _wait_physics(30)
	_check(_impacts.is_empty(), "no impacts while rolling on flat ground (%d)" % _impacts.size())

	# 2. Landing after a drop is an impact, at the floor, pointing up, about the fall speed.
	_impacts.clear()
	var drop_height: float = 4.0
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, drop_height, 10.0)))
	await ball.teleported
	await _wait_physics(60)
	var fall_speed: float = sqrt(2.0 * ball.gravity_strength * (drop_height - ball.ball_radius))
	_check(not _impacts.is_empty(), "landing from a drop is an impact")
	if not _impacts.is_empty():
		var landing: Dictionary = _impacts[0]
		_check((landing.normal as Vector3).dot(Vector3.UP) > 0.95, "landing normal points up (%s)" % landing.normal)
		_check((landing.position as Vector3).distance_to(Vector3(0.0, 0.0, 10.0)) < 0.1,
			"landing contact is on the floor under the ball (%s)" % landing.position)
		_check(absf(landing.strength - fall_speed) < 2.0,
			"landing strength matches the fall speed (%.1f vs %.1f m/s)" % [landing.strength, fall_speed])
		_check(_impacts.size() <= 3, "one landing reports a few impacts at most, bounces included (%d)" % _impacts.size())

	# 3. The landing played the feedback: a star burst at the contact and the clank.
	var burst: GPUParticles3D = feedback.get_last_burst()
	var sound: AudioStreamPlayer3D = feedback.get_node("ImpactSound")
	_check(burst.top_level and burst.global_position.y < 0.3, "star burst spawned at the contact (y %.2f)"
		% burst.global_position.y)
	_check(burst.global_basis.y.dot(Vector3.UP) > 0.95, "stars fly away from the surface")
	_check(sound.stream != null and sound.top_level, "clank sound is set up (%s)" % sound.stream)

	# 4. Hitting a wall side-on is an impact with a sideways normal.
	_impacts.clear()
	var crate: Node3D = level.get_node("Stage/Crate1")
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(crate.global_position.x - 3.0, ball.ball_radius, crate.global_position.z)))
	await ball.teleported
	await _wait_physics(5)
	_impacts.clear()
	ball.linear_velocity = Vector3(8.0, 0.0, 0.0)
	await _wait_physics(40)
	var wall_hits: Array[Dictionary] = _impacts.filter(func(hit: Dictionary) -> bool:
		return (hit.normal as Vector3).x < -0.7)
	_check(not wall_hits.is_empty(), "hitting a crate side-on is an impact (%d impact(s))" % _impacts.size())
	if not wall_hits.is_empty():
		var crate_face_x: float = crate.global_position.x - 0.5
		var wall_contact: Vector3 = wall_hits[0].position
		_check(absf(wall_contact.x - crate_face_x) < 0.1 and absf(wall_contact.z - crate.global_position.z) < 0.2,
			"wall contact is on the crate face (%s, face at x %.2f)" % [wall_contact, crate_face_x])

	# 4b. Where the stars actually render: the burst's on-screen (interpolated)
	#     position, on the frames after a hit, must be the contact, not somewhere
	#     between this hit and the previous one.
	feedback.play_impact(Vector3(0.0, 0.0, 10.0), Vector3.UP, 10.0)
	await _wait_physics(3)
	var far_contact := Vector3(-5.0, 0.0, -8.0)
	feedback.play_impact(far_contact, Vector3.UP, 10.0)
	var worst_render_gap: float = 0.0
	for _i in 6:
		await process_frame
		var rendered: Vector3 = feedback.get_last_burst().get_global_transform_interpolated().origin
		worst_render_gap = maxf(worst_render_gap,
			rendered.distance_to(far_contact + Vector3.UP * feedback.surface_offset))
	_check(worst_render_gap < 0.01, "stars render at the contact point (off by %.3f m)" % worst_render_gap)

	# 5. Feedback scales with strength: weakest hit = fewest stars and quietest sound.
	feedback.play_impact(Vector3(0.0, 0.0, 10.0), Vector3.UP, ball.impact_min_speed)
	var weak_ratio: float = feedback.get_last_burst().amount_ratio
	var weak_volume: float = sound.volume_db
	feedback.play_impact(Vector3(0.0, 0.0, 10.0), Vector3.UP, feedback.full_strength * 2.0)
	var strong_ratio: float = feedback.get_last_burst().amount_ratio
	var strong_volume: float = sound.volume_db
	_check(is_equal_approx(weak_ratio, feedback.min_star_ratio) and is_equal_approx(strong_ratio, 1.0),
		"star count scales with strength (%.2f -> %.2f)" % [weak_ratio, strong_ratio])
	_check(is_equal_approx(weak_volume, feedback.min_volume_db) and is_equal_approx(strong_volume, feedback.max_volume_db),
		"volume scales with strength (%.1f -> %.1f dB)" % [weak_volume, strong_volume])

	# Let the audio server release the clank playbacks before quitting.
	sound.stop()
	for _i in 10:
		await process_frame

	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
