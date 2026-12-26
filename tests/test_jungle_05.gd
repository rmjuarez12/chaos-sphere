extends SceneTree
## Headless check for World 4's last stage, as far as it goes: the opening with the
## serpent, and the chase through the trees into the hollow one. A bot escapes it
## without falling or being caught, also in Time Attack. Also checks that dawdling
## gets the ball caught and that it starts all over then, that the serpent comes up
## behind the ball and climbs away at the end, and that nothing cuts into anything else.
## Run: godot --headless --path . --script res://tests/test_jungle_05.gd
## Add "-- run", "-- time", "-- opening", "-- chase", "-- clash" or "-- fly" to run
## just some of them, "log" for more details.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/jungle_05.tscn"

var _failures: int = 0
var _level: Level
var _bot: StageBot
var _serpent: SerpentChase
var _least_lead: float = INF
var _least_at: Vector3
## Logs the bot has decided to dash past.
var _committed: Array[SwingingLog] = []


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"run": _play.bind(false), "time": _play.bind(true), "opening": _test_opening,
		"chase": _test_chase, "clash": _test_clashes, "fly": _test_flying,
	}
	var chosen: Array = tests.keys().filter(func(n: String) -> bool: return only.has(n))
	for test: String in tests.keys() if chosen.is_empty() else chosen:
		await tests[test].call()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(is_time_attack: bool) -> void:
	print("  -- %s" % ["the escape", "Time Attack"][int(is_time_attack)])
	await _open(is_time_attack)
	_check(_level.get_coins_total() == 0, "no coins in the chase")
	_least_lead = INF
	_committed.clear()
	await _escape()
	_check(_bot.falls == 0 and _level.damage_taken == 0, "bot isn't caught and doesn't fall")
	_check(_serpent.has_escaped(), "it gets across to the hollow tree")
	await _bot.go((_level.get_node("Goal") as Node3D).global_position)
	_bot.release()
	_check(_bot.completed == 1, "and to the goal in there, at %.1f s" % _level.level_timer.elapsed_time)
	_check(_least_lead < 12.0, "the serpent keeps the pressure on (%.1f m behind at the least, at %s)" % [_least_lead, _least_at])
	await _close()


## The whole way, or until it falls.
func _escape() -> void:
	var way: Curve3D = _serpent.way
	var end: float = way.get_baked_length() - _serpent.plunge
	var swinging: Array[SwingingLog] = []
	for node: Node in _level.get_node("Stage").get_children():
		if node is SwingingLog:
			swinging.append(node)
	var last_note: Array[float] = [0.0]
	var target: Callable = func() -> Vector3:
		var lead: float = _serpent.get_lead()
		if lead < _least_lead and _serpent.is_moving:
			_least_lead = lead
			_least_at = _level.ball.global_position
		if OS.get_cmdline_user_args().has("log") and _level.level_timer.elapsed_time > last_note[0]:
			last_note[0] += 1.0
			print("       %.0f s: %.0f m, lead %.1f, %.1f m/s at %s" % [_level.level_timer.elapsed_time, _serpent._ball_at, lead, _level.ball.linear_velocity.length(), _level.ball.global_position])
		return _look_ahead(way, end, swinging)
	# In parts, as the bot gives up on a step that takes too long.
	while _bot.falls == 0 and not _serpent.has_escaped() and _level.level_timer.elapsed_time < 100.0:
		var until: float = _level.level_timer.elapsed_time + 5.0
		await _bot.follow(target, func() -> bool: return _bot.falls > 0 or _serpent.has_escaped() or _level.level_timer.elapsed_time > until)
	if _bot.falls == 0:
		var hollow: Node3D = _level.get_node("Stage/HollowFloor")
		await _bot.dash(hollow.global_position + Vector3(0.0, 0.0, 8.0), 9.0)


## Where to steer: further ahead the faster it is, waiting for a log if need be.
func _look_ahead(way: Curve3D, end: float, logs: Array[SwingingLog]) -> Vector3:
	var ball: Vector3 = _level.ball.global_position
	var at: float = way.get_closest_offset(ball)
	var pace: float = (_level.ball.linear_velocity * Vector3(1, 0, 1)).length()
	var next: float = minf(at + 2.5 + pace * 0.38, end)
	var place: Vector3 = way.sample_baked(next)
	_bot.speed = 12.0 if at > end - 14.0 else 8.6
	var ahead: Vector3 = (way.sample_baked(minf(at + 1.0, end)) - way.sample_baked(at)) * Vector3(1, 0, 1)
	var later: Vector3 = (way.sample_baked(minf(at + 9.0, end)) - way.sample_baked(minf(at + 8.0, end - 0.5))) * Vector3(1, 0, 1)
	if ahead.angle_to(later) > 0.2 and at < end - 14.0:
		_bot.speed = 7.8
	for swinging: SwingingLog in logs:
		var away: Vector3 = (swinging.global_position - ball) * Vector3(1, 0, 1)
		var along: float = away.dot(ahead.normalized())
		if along < 0.5 or along > 9.5 or away.length() > 10.0 or _committed.has(swinging):
			continue
		# When it gets there from now on, speeding up, and for as long as it takes to pass.
		var distance: float = maxf(along - 2.6, 0.0)
		var arrival: float = distance / 7.5 if pace > 6.0 else (sqrt(pace * pace + 16.0 * distance) - pace) / 8.0
		var is_clear: bool = true
		for i: int in 8:
			is_clear = is_clear and absf(swinging.get_offset(arrival + i * 0.1)) > 1.7
		if is_clear:
			_committed.append(swinging)
		else:
			_bot.speed = clampf((along - 3.6) * 1.4, 0.0, 8.6)
	var offset: Vector3 = (place - ball) * Vector3(1, 0, 1)
	return ball + offset.normalized() * maxf(offset.length(), 7.0)


func _test_opening() -> void:
	print("  -- the opening scene")
	var music: GameMusic = root.get_node("MusicAudio")
	await _open(false, true)
	var opening: SerpentIntro = _level.start_sequence
	var box: DialogueBox = opening.dialogue
	_check(await _wait_until(func() -> bool: return box.is_open, 300), "a message in the clearing")
	_check(not _serpent.is_moving and _serpent.front == opening.asleep_front and (_serpent.get_node("Body") as Node3D).visible, "the serpent sleeps around the tree")
	_check(music.current_track == GameMusic.Track.NONE and _level.ball.visible, "all quiet")
	box.close()
	_check(await _wait_until(func() -> bool: return _serpent.front > opening.asleep_front + 5.0, 200), "then it wakes up")
	_check(_level.state == Level.State.STARTING and music.current_track == GameMusic.Track.DANGER, "with the danger music")
	_check(await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 700), "and play begins")
	_check(_serpent.is_moving and _serpent.get_lead() > 11.0 and _serpent.get_lead() < 20.0 and _level.damage_taken == 0, "with the serpent %.0f m behind" % _serpent.get_lead())
	await _close()

	await _open(false, true)
	opening = _level.start_sequence
	await _wait_until(func() -> bool: return opening.dialogue.is_open, 300)
	opening.dialogue.close()
	await _wait(5)
	opening.skip()
	_check(await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 10), "it can be skipped")
	await _wait(5)
	_check(_serpent.is_moving and _serpent.get_lead() > 11.0 and is_nan(_serpent.rear_height), "and the chase is on")
	await _close()

	await _open(true, true)
	opening = _level.start_sequence
	_check(await _wait_until(func() -> bool: return opening.is_playing, 60) and not opening.dialogue.is_open, "no message in Time Attack")
	await _close()


func _test_chase() -> void:
	print("  -- the serpent")
	var music: GameMusic = root.get_node("MusicAudio")
	await _open(false)
	await _wait(10)
	_check(_serpent.is_moving and music.current_track == GameMusic.Track.DANGER, "it sets off with the danger music")
	_check(await _wait_until(func() -> bool: return _serpent.get_lead() < 3.0, 600) and _head_top() < 3.3, "close to the ball it keeps its head below the camera")
	_check(await _wait_until(func() -> bool: return _bot.falls == 1, 300) and _serpent.has_caught, "catches a ball that dawdles")
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_level.ball.global_position.distance_to(_level.spawn_point.global_position) < 2.0 and not _level.has_reached_checkpoint(), "it's back to the very start")
	_check(_serpent.is_moving and _serpent.get_lead() > 11.0, "and here it comes again")
	# Further on, too: falling anywhere starts it all over.
	await _put_ball(_at("Rest", 0.0, 4.0) + Vector3.UP * 0.8)
	_check(await _wait_until(func() -> bool: return _serpent.is_moving, 60), "it comes for a ball further on as well")
	await _put_ball(_at("Rest", 14.0, 4.0) + Vector3.DOWN * 12.0)
	_check(await _wait_until(func() -> bool: return _bot.falls == 2, 300), "falling")
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	_check(_level.ball.global_position.distance_to(_level.spawn_point.global_position) < 2.0, "starts all over as well")
	# Into the tree.
	await _put_ball(_at("HollowFloor", 6.0, -4.0) + Vector3.UP * 0.8)
	_check(await _wait_until(func() -> bool: return music.current_track == GameMusic.Track.STAGE, 120) or not _serpent.is_moving, "safe in the hollow tree")
	var top: float = _serpent.way.sample_baked(_serpent.way.get_baked_length()).y
	_serpent.pour_from(5.0)
	_check(await _wait_until(func() -> bool: return _serpent.get_head_position().y > top - 3.0, 1200), "the serpent climbs up around it")
	_check(await _wait_until(func() -> bool: return not _serpent.is_moving, 900) and _bot.falls == 2 and not (_serpent.get_node("Body") as Node3D).visible, "and disappears up there")
	await _close()


func _head_top() -> float:
	return _serpent.get_head_position().y + 1.0 - _level.ball.global_position.y + _level.ball.ball_radius


## Whatever holds something up may touch it. Apart from that no tree, log or
## branch cuts into another part, or into the serpent's way.
func _test_clashes() -> void:
	print("  -- clashes")
	await _open(true)
	for _i in 3:
		await physics_frame
	var found: PackedStringArray = []
	var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
	for piece: Node in _level.get_node("Stage").get_children():
		if piece is not JungleTree or piece.name.begins_with("Stump"):
			continue
		for shape: Node in piece.get_children():
			if shape is not CollisionShape3D:
				continue
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = (shape as CollisionShape3D).shape
			query.transform = (shape as CollisionShape3D).global_transform
			query.collision_mask = StagePiece.STAGE_LAYER
			query.exclude = [(piece as CollisionObject3D).get_rid()]
			for hit: Dictionary in space.intersect_shape(query):
				var other: Node = hit["collider"]
				var pair: String = "%s + %s" % [piece.name, other.name]
				if other is not JungleTree and other is not JungleBranch and other is not RoundFloor and other is not HollowTree and not found.has(pair):
					found.append(pair)
	_check(found.is_empty(), "no tree cuts into the way")
	for pair: String in found:
		print("       " + pair)
	# Its way: nothing but the floor below it.
	var blocked: PackedStringArray = []
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = SphereShape3D.new()
	(room.shape as SphereShape3D).radius = 0.9
	room.collision_mask = StagePiece.STAGE_LAYER
	var offset: float = _serpent.coiled_until + 3.0
	while offset < _serpent.way.get_baked_length():
		room.transform = Transform3D(Basis.IDENTITY, _serpent.way.sample_baked(offset) + Vector3.UP * (1.3 if offset < _serpent.way.get_baked_length() - _serpent.plunge + 3.0 else 0.0))
		for hit: Dictionary in space.intersect_shape(room):
			var other: Node = hit["collider"]
			if other.get_parent() is SwingingLog or other is SwingingLog or other is Mushroom or other.name == "HollowCrown":
				continue
			if not blocked.has(other.name):
				blocked.append(other.name)
		offset += 1.0
	_check(blocked.is_empty(), "nothing in the serpent's way %s" % [blocked])
	await _close()


## Pip at speed from each part with the wind at the best moment: never as far as the
## hollow tree, except from the last part.
func _test_flying() -> void:
	print("  -- Pip flying")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	_serpent.process_mode = Node.PROCESS_MODE_DISABLED
	var hollow: Vector3 = (_level.get_node("Stage/HollowFloor") as Node3D).global_position
	for piece: String in ["Clearing", "BendA", "StepA", "LogWalk", "Ring1", "Ring2", "Ring4", "Rest", "BendD", "TileStart", "TileEnd"]:
		var from: Vector3 = _at(piece, 0.0, 1.5)
		var nearest: float = INF
		for delay: float in [0.0, 0.4]:
			var landed: Vector3 = await _fly(from, hollow, delay)
			if landed != Vector3.INF:
				nearest = minf(nearest, ((landed - hollow) * Vector3(1, 0, 1)).length())
		_check(nearest > 17.0, "from %s he doesn't get there" % piece)
	progress.selected_character = chosen
	await _close()


func _fly(from: Vector3, to: Vector3, delay: float) -> Vector3:
	var ball: Ball = _level.ball
	var way: Vector3 = ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized()
	var power: CharacterPower = (ball.get_node("Handling") as CharacterHandling).power
	_level.tilt_controller.input_enabled = false
	ball.reset_to(Transform3D(Basis.IDENTITY, from + Vector3.UP * 0.7))
	await ball.teleported
	_press(false)
	power.reset()
	ball.linear_velocity = way * 14.0 + Vector3.UP
	for i in 400:
		if i == int(delay * 60.0) + 2:
			_press(true)
		ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.UP.cross(way).normalized(), -deg_to_rad(23.0)))
		await physics_frame
		if ball.global_position.y < from.y - 9.0:
			break
		if i > 60 + int(delay * 60.0) and ball.is_on_ground():
			_press(false)
			return ball.global_position
	_press(false)
	return Vector3.INF


func _press(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"power"
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _open(time_attack: bool, with_opening: bool = false) -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = time_attack
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	_level.results_screen = null
	if not with_opening:
		_level.start_sequence = null
	_serpent = _level.get_node("Serpent")
	root.add_child(_level)
	_bot = StageBot.new(_level, self)
	if not with_opening:
		await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 200)


func _close() -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


func _put_ball(at: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _level.ball.teleported


## A place on a piece: how far to the right of its start, and how far along it.
func _at(piece: String, right: float, along: float = 0.0) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_transform * Vector3(right, 0.0, -along)


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _wait_until(condition: Callable, max_frames: int) -> bool:
	for _i in max_frames:
		if condition.call():
			return true
		await physics_frame
	return condition.call()


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
