extends SceneTree
## Headless check that nobody gets over a closed section gate, not even Pip, who
## can fly: every gate of every stage is tried from several places in front of it.
## He also tries to fly around both ends of it, steering back as soon as he can.
## Run: godot --headless --path . --script res://tests/test_gates.gd
## Or one stage only: add "-- volcano_heart".

const StageBot := preload("res://tests/stage_bot.gd")

## The highest the underside of Pip's ball gets over the floor he took off from.
const FLIGHT_HEIGHT := 4.9
const TAKEOFFS: Array[float] = [3.0, 5.0, 7.5, 10.0]
const SPEEDS: Array[float] = [4.0, 9.0, 14.0]

var _failures: int = 0


func _initialize() -> void:
	await process_frame
	(root.get_node(^"GameProgress") as PlayerProgress).selected_character = "pip"
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for stage: StageData in WorldCatalog.get_stages():
		if only.is_empty() or stage.id in only:
			await _test_stage(stage)
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_stage(stage: StageData) -> void:
	var level: Level = load(stage.scene_path).instantiate()
	level.start_sequence = null
	level.intro_dialogue = null
	level.results_screen = null
	root.add_child(level)
	for _i in 10:
		await physics_frame
	for node: Node in level.find_children("*", "Node3D", true, false):
		if node is BoulderRun:
			node.queue_free()  # being hit by one can throw the ball over anything
	await process_frame
	var bot := StageBot.new(level, self)
	for node: Node in level.find_children("*", "StaticBody3D", true, false):
		var gate := node as SectionGate
		if gate == null:
			continue
		print("  -- %s: %s" % [stage.id, gate.name])
		var behind: Array[Node] = level.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool:
			return n is Checkpoint and (n as Node3D).global_position.distance_to(gate.global_position) < 8.0)
		# Some have it further on, after a drop.
		_check(behind.is_empty() or gate.to_local((behind[0] as Node3D).global_position).z < 0.0, "read from the side the ball comes from")
		_check(_has_no_gap(gate, level.ball.ball_radius), "too high to fly over")
		var tries: int = 0
		var passed: Array[String] = []
		for distance: float in TAKEOFFS:
			var start: Vector3 = _find_floor(gate, distance)
			if start == Vector3.INF:
				continue
			for speed: float in SPEEDS:
				tries += 1
				if await _fly_at(level, bot, gate, start, speed):
					passed.append("%.1f m, %.0f m/s at %s" % [distance, speed, gate.to_local(level.ball.global_position).snappedf(0.1)])
		_check(tries > 0 and passed.is_empty(), "%d flights at it, none over it %s" % [tries, passed])
		passed.clear()
		for side: float in [-1.0, 1.0]:
			for distance: float in [1.5, 3.0, 6.0]:
				for speed: float in [3.0, 6.0, 9.0]:
					if await _fly_around(level, bot, gate, side, distance, speed):
						passed.append("%s, %.1f m, %.0f m/s" % ["left" if side < 0.0 else "right", distance, speed])
		_check(passed.is_empty(), "nor around it %s" % [passed])
	level.free()
	await process_frame


## Either higher than the flight, or with something right above it.
func _has_no_gap(gate: SectionGate, radius: float) -> bool:
	var top: float = gate.height + SectionGate.TIP_HEIGHT
	if top > FLIGHT_HEIGHT + 0.3:
		return true
	for share: float in [-0.4, -0.2, 0.0, 0.2, 0.4]:
		var from: Vector3 = gate.to_global(Vector3(gate.width * share, top + 0.02, 0.0))
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * radius * 1.8, StagePiece.STAGE_LAYER, [gate.get_rid()])
		query.hit_from_inside = true
		if root.world_3d.direct_space_state.intersect_ray(query).is_empty():
			return false
	return true


func _find_floor(gate: SectionGate, distance: float) -> Vector3:
	var from: Vector3 = gate.to_global(Vector3(0.0, 2.5, distance))
	var hit: Dictionary = root.world_3d.direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, StagePiece.STAGE_LAYER))
	if hit.is_empty() or hit["collider"] is AnimatableBody3D:  # nothing to stand on
		return Vector3.INF
	return hit["position"]


## Hops off and lets the wind carry the ball straight at the gate.
func _fly_at(level: Level, bot: StageBot, gate: SectionGate, start: Vector3, speed: float) -> bool:
	var ball: Ball = level.ball
	level.tilt_controller.input_enabled = false
	ball.reset_to(Transform3D(Basis.IDENTITY, start + Vector3.UP * (ball.ball_radius + 0.05)))
	await ball.teleported
	bot._press_power(false)
	(ball.get_node(^"Handling") as CharacterHandling).power.reset()
	var way: Vector3 = -gate.global_basis.z
	ball.linear_velocity = way * speed + Vector3.UP * 3.0
	ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.UP.cross(way).normalized(), -deg_to_rad(23.0)))
	var is_past: bool = false
	for i in 110:
		if i == 2:
			bot._press_power(true)
		await physics_frame
		if level.state != Level.State.PLAYING:
			break
		var place: Vector3 = gate.to_local(ball.global_position)
		if place.z < -0.6:
			is_past = absf(place.x) < gate.width * 0.5 + ball.ball_radius
			break
	bot._press_power(false)
	ball.set_gravity_direction(Vector3.DOWN)
	return is_past


## Takes off next to the rail, at this speed to the side, and steers around the end
## of the gate and back. True if he lands behind it.
func _fly_around(level: Level, bot: StageBot, gate: SectionGate, side: float, distance: float, speed: float) -> bool:
	var ball: Ball = level.ball
	var end: float = gate.width * 0.5 + (gate.left_wing if side < 0.0 else gate.right_wing) + ball.ball_radius + 0.4
	var start := gate.to_global(Vector3(side * (gate.width * 0.5 - 1.0), ball.ball_radius + 0.05, distance))
	level.tilt_controller.input_enabled = false
	ball.reset_to(Transform3D(Basis.IDENTITY, start))
	await ball.teleported
	bot._press_power(false)
	(ball.get_node(^"Handling") as CharacterHandling).power.reset()
	ball.linear_velocity = gate.global_basis * Vector3(side * speed, 3.0, 0.0)
	var has_landed: bool = false
	for i in 150:
		if i == 2:
			bot._press_power(true)
		var place: Vector3 = gate.to_local(ball.global_position)
		var velocity: Vector3 = gate.global_basis.inverse() * ball.linear_velocity
		var is_out: bool = absf(place.x) > end - 0.3
		var goal := Vector3(side * end, 0.0, 1.2)
		if place.z < -0.7:
			goal = Vector3(side * (gate.width * 0.5 - 1.5), 0.0, -3.0)
		elif is_out:
			goal = Vector3(side * end, 0.0, -1.5)
		var wanted: Vector3 = (goal - place) * Vector3(3.0, 0.0, 3.0)
		var push: Vector3 = gate.global_basis * ((wanted - velocity * Vector3(1.0, 0.0, 1.0)) * 0.3).limit_length(1.0)
		ball.set_gravity_direction((Vector3.DOWN + push * tan(deg_to_rad(23.0))).normalized())
		await physics_frame
		if level.state != Level.State.PLAYING:
			break
		place = gate.to_local(ball.global_position)
		if place.z < -0.6 and absf(place.x) < gate.width * 0.5 and place.y > -1.5 and ball.is_on_ground():
			has_landed = true
			break
	bot._press_power(false)
	ball.set_gravity_direction(Vector3.DOWN)
	return has_landed


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
