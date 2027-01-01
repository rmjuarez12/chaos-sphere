extends SceneTree
## Headless check for World 3's last stage: the opening with the
## serpent, and the chase through the trees into the hollow one. A bot escapes it
## without falling or being caught, also in Time Attack. Also checks that dawdling
## gets the ball caught and that it starts all over then, that the serpent comes up
## behind the ball and climbs away at the end, and that nothing cuts into anything else.
## Then the fight inside the tree: the bot wins it, also in Time Attack, every attack can
## be dodged, and its rules, curse and opening scene work.
## Then the way out of the falling tree: the bot escapes, seeing what gives way or comes
## down only once it does; the pieces fall behind the ball, and come back for another try.
## Last the calm way up to the goal: with every coin, by way of the shard, and in Time
## Attack. Nobody flies up there, and a missed coin can be fetched from the top.
## Run: godot --headless --path . --script res://tests/test_jungle_05.gd
## Add "-- run", "-- time", "-- opening", "-- chase", "-- clash", "-- fly",
## "-- fight", "-- fighttime", "-- rules", "-- walls", "-- smooth", "-- lost", "-- curse",
## "-- scene", "-- escape", "-- escapetime", "-- collapse", "-- shortcut", "-- finale",
## "-- sun", "-- sunshard", "-- suntime", "-- sunback" or "-- sunfly" to
## run just some of them, "log" for more details.

const StageBot := preload("res://tests/stage_bot.gd")
## Frames until the bot reacts to what it sees.
const REACTION: int = 15
const STAGE_PATH := "res://scenes/levels/jungle_05.tscn"

var _failures: int = 0
var _level: Level
var _bot: StageBot
var _serpent: SerpentChase
var _boss: TreeSerpent
var _collapse: TreeCollapse
var _village: FallingVillage
var _strikes: int = 0
## Frames since the bot could see where the attack goes.
var _seen_for: int = 0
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
		"fight": _test_fight.bind(false), "fighttime": _test_fight.bind(true), "rules": _test_rules, "walls": _test_walls,
		"smooth": _test_smooth_floor, "lost": _test_lost_fight, "curse": _test_curse, "scene": _test_scene,
		"escape": _test_escape.bind(false), "escapetime": _test_escape.bind(true), "collapse": _test_collapse,
		"shortcut": _test_shortcuts, "finale": _test_finale,
		"sun": _test_sunrise.bind(false, false), "sunshard": _test_sunrise.bind(false, true), "suntime": _test_sunrise.bind(true, false),
		"sunback": _test_way_back, "sunfly": _test_flying_up,
	}
	var chosen: Array = tests.keys().filter(func(n: String) -> bool: return only.has(n))
	for test: String in tests.keys() if chosen.is_empty() else chosen:
		await tests[test].call()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(is_time_attack: bool) -> void:
	print("  -- %s" % ["the escape", "Time Attack"][int(is_time_attack)])
	await _open(is_time_attack)
	_check(_level.get_coins_total() == (0 if is_time_attack else 5) and _level.find_children("*", "Coin", true, false).all(func(coin: Node3D) -> bool: return coin.global_position.z < -330.0),
		"no coins before the last section")
	_least_lead = INF
	_committed.clear()
	await _escape()
	_check(_bot.falls == 0 and _level.damage_taken == 0, "bot isn't caught and doesn't fall")
	_check(_serpent.has_escaped(), "it gets across to the hollow tree")
	_check(_least_lead < 7.0 and _least_lead > 1.5, "the serpent keeps the pressure on (%.1f m behind at the least, at %s)" % [_least_lead, _least_at])
	await _fight()
	_check(_boss.state == TreeSerpent.State.DEFEATED, "beats the serpent in there with %d HP left, at %.1f s" % [_level.health, _level.level_timer.elapsed_time])
	await _leave()
	_check(_bot.completed == 1, "and out at the back to the goal, at %.1f s" % _level.level_timer.elapsed_time)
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
	_check(_level.state == Level.State.STARTING and music.current_track == GameMusic.Track.CHASE, "with the chase music")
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
	_check(_serpent.is_moving and music.current_track == GameMusic.Track.CHASE, "it sets off with the chase music")
	_check(await _wait_until(func() -> bool: return _serpent.get_lead() < 3.0, 600) and _head_top() < 3.3, "close to the ball it keeps its head below the camera")
	_check(await _wait_until(func() -> bool: return _bot.falls == 1, 300) and _serpent.has_caught, "catches a ball that dawdles")
	await process_frame
	_check(_serpent._head.mood == SerpentHead.Mood.GLAD, "and is glad about it")
	_check(_get_message() == "CAUGHT!", "the message says so")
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


## The ball stays on a floor that is even, also across the joints in it.
func _test_smooth_floor() -> void:
	print("  -- rolling")
	await _open(true)
	_serpent.process_mode = Node.PROCESS_MODE_DISABLED
	for piece: String in ["BendA", "BendB", "Ring1", "BendD"]:
		await _put_ball(_at(piece, 0.0, 0.3) + Vector3.UP * 0.76)
		await _wait(20)
		var start: float = _serpent.way.get_closest_offset(_level.ball.global_position)
		# Frames in a row off the floor: now, and at most.
		var in_air: Array[int] = [0, 0]
		_bot.speed = 7.0
		await _bot.follow(func() -> Vector3:
				in_air[0] = 0 if _level.ball.is_on_ground() else in_air[0] + 1
				in_air[1] = maxi(in_air[1], in_air[0])
				return _serpent.way.sample_baked(_serpent.way.get_closest_offset(_level.ball.global_position) + 4.0),
			func() -> bool: return _bot.falls > 0 or _serpent.way.get_closest_offset(_level.ball.global_position) > start + 10.0)
		_bot.release()
		_check(in_air[1] <= 2 and _bot.falls == 0, "no hops in %s (at most %d frame(s) off the floor)" % [piece, in_air[1]])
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
				if other is not JungleTree and other is not JungleBranch and other is not RoundFloor and other is not HollowTree and other is not TreeHouse and not found.has(pair):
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
	# The torches along the way are fixed to its side.
	var loose: PackedStringArray = []
	(room.shape as SphereShape3D).radius = 0.5
	for piece: Node in _level.get_node("Tribe").get_children():
		if piece is not TribeTorch:
			continue
		room.transform = Transform3D(Basis.IDENTITY, (piece as Node3D).global_position + Vector3.DOWN * 0.3)
		room.exclude = [(piece as CollisionObject3D).get_rid()]
		if space.intersect_shape(room).is_empty():
			loose.append(piece.name)
	_check(loose.is_empty(), "no torch floats beside it %s" % [loose])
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


## From the entrance of the hollow tree.
func _test_fight(is_time_attack: bool) -> void:
	print("  -- the fight%s" % [", in Time Attack" if is_time_attack else ""])
	for seed_value: int in 4:
		await _open(is_time_attack)
		_boss._random.seed = seed_value
		await _put_ball(_in_tree(0.0, 11.6))
		await _fight()
		_check(_boss.state == TreeSerpent.State.DEFEATED and _bot.falls == 0, "bot wins (%d) in %.0f s, struck %d time(s)" % [seed_value, _level.level_timer.elapsed_time, _strikes])
		_check(_strikes == 0, "dodging everything")
		await _wait(90)
		_bot.speed = 6.0
		await _bot.go(_in_tree(0.0, -6.0))
		await _bot.go(_in_tree(0.0, -15.0))
		_check(_bot.falls == 0 and _flat(_level.ball.global_position - _in_tree(0.0, -15.0)) < 1.0, "then out at the back")
		await _close()


func _fight() -> void:
	for _i in 250:
		if _boss.state == TreeSerpent.State.DEFEATED or _bot.completed > 0 or _level.state != Level.State.PLAYING:
			break
		var state: TreeSerpent.State = _boss.state
		if _boss.is_open_to_attack():
			await _ram()
		else:
			await _bot.follow(_get_safe_place, func() -> bool: return _boss.state != state)
	_bot.release()


## A few metres back from its head, then straight at it.
func _ram() -> void:
	var hits: int = _boss.hits
	var is_over := func() -> bool: return not _boss.is_open_to_attack()
	while not is_over.call():
		var head: Vector3 = _boss.get_head_position()
		var from: Vector3 = _run_up_place(head)
		await _bot.follow(func() -> Vector3: return from, func() -> bool: return is_over.call() or _level.ball.global_position.distance_to(from) < 0.7)
		var time_left: Array[float] = [_boss.get_time_left()]
		var frames: Array[int] = [0]
		_bot.speed = 12.0
		await _bot.follow(func() -> Vector3:
				time_left[0] = _boss.get_time_left()
				return _level.ball.global_position + ((head - _level.ball.global_position) * Vector3(1, 0, 1)).normalized() * 8.0,
			func() -> bool:
				frames[0] += 1
				return is_over.call() or frames[0] > 130)
		_bot.speed = 8.0
		if _boss.hits > hits and OS.get_cmdline_user_args().has("log"):
			print("       rammed with %.1f s to spare" % time_left[0])


## On the side of its head that has room, on the ball's own side if possible.
func _run_up_place(head: Vector3) -> Vector3:
	var line: PackedVector3Array = _boss.get_strike_line()
	var way: Vector3 = (line[1] - line[0]).normalized()
	var across: Vector3 = way.cross(Vector3.UP)
	var best := Vector3.ZERO
	var best_distance: float = INF
	for side: float in [-1.0, 1.0]:
		for forward: float in [-3.0, -1.5, 0.0, 2.0, 3.5]:
			var place: Vector3 = head + (across * side * 5.2 + way * forward).limit_length(5.4)
			place.y = _level.ball.global_position.y
			if _flat(_boss.to_local(place)) > _boss.arena_radius - 1.2:
				continue
			var distance: float = place.distance_to(_level.ball.global_position)
			if (_level.ball.global_position - head).dot(across) * side < 0.0:
				distance += 8.0
			if distance < best_distance:
				best_distance = distance
				best = place
	return best


## Like someone who only sees the serpent: nothing happens until a moment after it has
## committed to an attack. Then out of its way.
func _get_safe_place() -> Vector3:
	var here: Vector3 = _boss.to_local(_level.ball.global_position) * Vector3(1, 0, 1)
	_seen_for = _seen_for + 1 if _boss.is_committed() else 0
	var has_seen: bool = _seen_for >= REACTION
	var wanted: Vector3 = here
	if not has_seen:
		wanted = here.limit_length(6.0) if _boss.state != TreeSerpent.State.DORMANT else Vector3.ZERO
		if _is_clear(wanted, here):
			return _boss.to_global(wanted)
	var best := Vector3.ZERO
	var best_distance: float = INF
	for x in range(-24, 25):
		for z in range(-24, 25):
			var place := Vector3(x, 0.0, z) * 0.5
			var distance: float = place.distance_to(wanted)
			if distance >= best_distance or place.length() > _boss.arena_radius - 1.5 \
					or (has_seen and _boss.get_distance_to_strike(_boss.to_global(place)) < 1.2) or not _is_clear(place, here):
				continue
			best_distance = distance
			best = place
	return _boss.to_global(best)


## No venom there, and its body isn't in between.
func _is_clear(place: Vector3, here: Vector3) -> bool:
	if _boss.get_distance_to_venom(_boss.to_global(place)) < 0.5:
		return false
	var crossing: SerpentCrossing = _boss._crossing
	return crossing.state != SerpentCrossing.State.LYING or (crossing.get_side(place) == crossing.get_side(here) and crossing.get_distance(place) > 2.0)


## Through the roots at the back.
func _leave() -> void:
	await _wait(90)
	_bot.speed = 6.0
	await _bot.go(_in_tree(0.0, -6.0))
	await _bot.go(_in_tree(0.0, -15.0))
	await _run_out()
	await _up_to_the_sun()
	_bot.release()


## Out of the falling tree, or until it falls.
func _run_out() -> void:
	var way: Curve3D = _collapse.way
	var end: float = way.get_closest_offset(_collapse.get_edge())
	# When the bot saw each thing move for the first time.
	var seen: Dictionary[Object, int] = {}
	var frame: Array[int] = [0]
	_least_lead = INF
	var is_over := func() -> bool: return _bot.falls > 0 or _collapse.has_escaped()
	while not is_over.call() and _level.state == Level.State.PLAYING and frame[0] < 4000:
		var until: int = frame[0] + 400
		await _bot.follow(func() -> Vector3:
				frame[0] += 1
				return _steer_out(way, end, seen, frame[0]),
			func() -> bool: return is_over.call() or frame[0] > until)
	if _bot.falls == 0:
		await _bot.dash((_level.get_node("Stage/Haven") as Node3D).global_position, 9.0)
	_bot.speed = 6.0


func _steer_out(way: Curve3D, end: float, seen: Dictionary[Object, int], frame: int) -> Vector3:
	var ball: Vector3 = _level.ball.global_position
	var at: float = way.get_closest_offset(ball)
	var pace: float = (_level.ball.linear_velocity * Vector3(1, 0, 1)).length()
	if _collapse.is_moving and _collapse.get_lead() < _least_lead:
		_least_lead = _collapse.get_lead()
		_least_at = ball
	if OS.get_cmdline_user_args().has("log") and frame % 60 == 0:
		print("       %.0f m, lead %.1f, %.1f m/s at %s" % [at, _collapse.get_lead(), pace, ball])
	var aside: float = 0.0
	var nearest: float = INF
	for piece: TreeCollapse.Piece in _collapse._pieces:
		if piece.early > 0.0 and piece.state != TreeCollapse.PieceState.SOLID and piece.to > at - 0.5:
			if not seen.has(piece):
				seen[piece] = frame
			if frame - seen[piece] > REACTION and piece.from - at < nearest:
				nearest = piece.from - at
				var body := piece.body as NarrowBridge
				var middle: Vector3 = piece.rest * (body._centre_line_transform(body.length * 0.5).origin)
				aside = -signf(_side_of(way, middle)) * 1.3
	for timber: FallingTimber in _collapse._timbers:
		if (timber.is_falling or timber.has_fallen) and _collapse._places[timber] > at - 0.8:
			if not seen.has(timber):
				seen[timber] = frame
			if frame - seen[timber] > REACTION and _collapse._places[timber] - at < nearest:
				nearest = _collapse._places[timber] - at
				aside = -signf(_side_of(way, timber._rest.origin)) * 1.7
	_bot.speed = 12.0 if at > end - 10.0 else 9.0
	var next: float = minf(at + 2.5 + pace * 0.38, end + 0.1)
	var place: Vector3 = way.sample_baked(next) + _across(way, minf(next, end - 1.0)) * aside
	var offset: Vector3 = (place - ball) * Vector3(1, 0, 1)
	return ball + offset.normalized() * maxf(offset.length(), 7.0)


func _across(way: Curve3D, at: float) -> Vector3:
	return ((way.sample_baked(at + 0.6) - way.sample_baked(maxf(at - 0.6, 0.0))) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)


## How far to the right of the way.
func _side_of(way: Curve3D, place: Vector3) -> float:
	var at: float = way.get_closest_offset(place)
	return (place - way.sample_baked(at)).dot(_across(way, at))


## As if the serpent had been beaten, at the checkpoint after it.
func _go_to_way_out() -> void:
	await _enter_arena()
	await _beat()
	await _wait(100)
	_bot.falls = 0
	await _put_ball_quietly(_in_tree(0.0, -13.0))
	await _wait(5)


func _test_escape(is_time_attack: bool) -> void:
	print("  -- out of the falling tree%s" % [", in Time Attack" if is_time_attack else ""])
	await _open(is_time_attack)
	await _go_to_way_out()
	var start: float = _level.level_timer.elapsed_time
	var damage: int = _level.damage_taken
	await _bot.go(_in_tree(0.0, -15.0))
	await _run_out()
	_check(_bot.falls == 0 and _collapse.has_escaped() and _level.damage_taken == damage, "bot gets out in %.1f s" % (_level.level_timer.elapsed_time - start))
	_check(_least_lead < 12.0 and _least_lead > 2.0, "the tree keeps the pressure on (%.1f m behind at the least, at %s)" % [_least_lead, _least_at])
	_check(_village.is_gone(), "all of the village has come down")
	await _bot.settle((_level.get_node("Stage/Haven") as Node3D).global_position)
	_bot.release()  # or it rolls off while the tree comes down
	# In Time Attack there is no scene: as soon as it has all come down.
	await _wait_until(func() -> bool: return not _collapse.is_moving, 1200)
	_check_nothing_floats("after")
	await _up_to_the_sun()
	_check(_bot.completed == 1, "and reaches the goal")
	await _close()


func _test_collapse() -> void:
	print("  -- the falling tree")
	await _open(false)
	var music: GameMusic = root.get_node("MusicAudio")
	_check(not (_level.get_node("Stage/Escape/Chunk1") as Node3D).visible and not _collapse.is_moving, "all in one piece at first")
	_check(_village.is_standing(), "the village as well")
	_check_village_is_aside()
	await _go_to_way_out()
	var checkpoint: Node3D = _level.get_node("Stage/WayOutCheckpoint")
	await _put_ball(checkpoint.global_position + Vector3.UP * 0.8)
	await _wait(10)
	_check(_level._active_checkpoint == checkpoint and not _collapse.is_moving, "a checkpoint on the way out, and time to look around")
	await _put_ball(_collapse.way.sample_baked(_collapse.set_off_at + 1.0) + Vector3.UP * 0.8)
	_check(await _wait_until(func() -> bool: return _collapse.is_moving, 60) and music.current_track == GameMusic.Track.CHASE, "a little further it all comes down, with the chase music")
	_check(_collapse.get_lead() > 9.0, "%.0f m behind the ball" % _collapse.get_lead())
	_check(await _wait_until(func() -> bool: return _bot.falls == 1, 900), "a ball that dawdles goes down with it")
	_check(_get_message() == "CAUGHT!", "the message says so")
	_level.level_timer.stop()
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_flat(_level.ball.global_position - checkpoint.global_position) < 1.5 and _boss.state == TreeSerpent.State.DEFEATED, "and is back on the way out, the serpent stays beaten")
	_check(_collapse._pieces.all(func(piece: TreeCollapse.Piece) -> bool: return piece.state == TreeCollapse.PieceState.SOLID and piece.body.collision_layer != 0 and piece.body.visible)
		and _collapse._timbers.all(func(timber: FallingTimber) -> bool: return not timber.visible), "everything is back in place")
	_check(_village.is_standing(), "and so is the village")
	# What gives way ahead has gone before the ball is there, what comes down has landed.
	for piece: TreeCollapse.Piece in _collapse._pieces:
		if piece.early > 0.0:
			_check(piece.early / 14.0 > _collapse.early_shake_time, "%s is gone before the fastest ball gets there" % piece.body.name)
	for timber: FallingTimber in _collapse._timbers:
		_check(timber.trigger_distance / 14.0 > timber.drop_time, "%s has landed before the fastest ball gets there" % timber.name)
	# Out of HP here: back here, not to the fight.
	_level.game_over_menu = null
	_level.game_over_delay = 0.3
	_level._take_hit_damage(100)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_flat(_level.ball.global_position - checkpoint.global_position) < 1.5 and _boss.state == TreeSerpent.State.DEFEATED, "the same after a game over")
	# From the very start.
	_level.restart_stage(100)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_boss.state == TreeSerpent.State.DORMANT and not _collapse.is_moving, "starting over brings it all back")
	await _close()

	# Time Attack has no checkpoints: the way through the tree has to be open again.
	await _open(true)
	await _go_to_way_out()
	await _put_ball(_level.spawn_point.global_position)
	await _wait(120)
	_check(not _is_blocked(_in_tree(0.2, 18.0), _in_tree(0.2, 11.0)) and not _is_blocked(_in_tree(0.2, -12.0), _in_tree(0.2, -15.0)), "in Time Attack the tree is open after a fall")
	await _close()


## Pip at speed from each part of the escape: he can cut a corner, not skip most of it.
func _test_shortcuts() -> void:
	print("  -- Pip on the way out")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	_serpent.process_mode = Node.PROCESS_MODE_DISABLED
	_collapse.process_mode = Node.PROCESS_MODE_DISABLED
	var haven: Vector3 = (_level.get_node("Stage/Haven") as Node3D).global_position
	for at: float in [44.0, 64.0, 87.0, 98.0, 110.0, 140.0]:
		var nearest: float = INF
		for delay: float in [0.0, 0.4]:
			var landed: Vector3 = await _fly(_collapse.way.sample_baked(at), haven, delay)
			if landed != Vector3.INF:
				nearest = minf(nearest, _flat(landed - haven))
		_check(nearest > 13.0, "from %.0f m he doesn't get to the end (%.0f m short)" % [at, nearest])
	progress.selected_character = chosen
	await _close()


## Nothing of the village stands or falls onto the way: from above there's none over it.
func _check_village_is_aside() -> void:
	var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
	var in_the_way: Dictionary[String, bool] = {}
	var end: float = _collapse.way.get_closest_offset(_collapse.get_edge())
	for at: int in int(end):
		var middle: Vector3 = _collapse.way.sample_baked(at)
		for aside: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
			var place: Vector3 = middle + _across(_collapse.way, at) * aside
			for part: Node in _village.get_children():
				if part is LanternLine:
					var line := part as LanternLine
					var from: Vector3 = line.global_position
					var to: Vector3 = line.to_global(Vector3.RIGHT * line.length)
					if Geometry2D.get_closest_point_to_segment(Vector2(place.x, place.z), Vector2(from.x, from.z), Vector2(to.x, to.z)).distance_to(Vector2(place.x, place.z)) < 1.0:
						in_the_way[String(line.name)] = true
			var ray := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 40.0, place + Vector3.DOWN * 40.0)
			while true:
				var hit: Dictionary = space.intersect_ray(ray)
				if hit.is_empty():
					break
				if _village.is_ancestor_of(hit.collider as Node):
					in_the_way[String((hit.collider as Node).name)] = true
				ray.exclude = ray.exclude + [hit.rid]
	_check(in_the_way.is_empty(), "nothing of it hangs over the way %s" % ", ".join(in_the_way.keys()))


## The logs, posts and lanterns, too: none of the way may be left hanging in the air.
func _check_nothing_floats(when: String) -> void:
	var left: PackedStringArray = []
	for holder: Node in [_collapse.pieces_root, _village]:
		for node: Node in holder.find_children("*", "MeshInstance3D", true, false):
			if (node as Node3D).is_visible_in_tree():
				left.append(String(holder.get_path_to(node)))
	_check(left.is_empty(), "nothing floats around %s the tree falls %s" % [when, ", ".join(left)])


func _test_finale() -> void:
	print("  -- the scenes around the escape")
	await _open(false, false, true)
	(_level.get_node("BossIntro") as TreeSerpentIntro)._has_played = true
	var intro: FloodIntro = _level.get_node("CollapseIntro")
	var finale: ChaseFinale = _level.get_node("CollapseFinale")
	await _go_to_way_out()
	await _put_ball(_collapse.way.sample_baked(_collapse.set_off_at + 1.0) + Vector3.UP * 0.8)
	_check(await _wait_until(func() -> bool: return intro.dialogue.is_open and paused, 120), "a message as the tree begins to crack")
	intro.dialogue.close()
	_check(await _wait_until(func() -> bool: return intro.is_playing, 30), "then a look back at it")
	_check(await _wait_until(func() -> bool: return not paused, 400), "and off we go")
	_check(_collapse.get_lead() > 9.0, "with %.0f m to spare" % _collapse.get_lead())
	await _put_ball((_level.get_node("Stage/HavenCheckpoint") as Node3D).global_position + Vector3.UP * 0.8)
	_check(await _wait_until(func() -> bool: return finale.dialogue.is_open, 120), "a message on safe ground")
	finale.dialogue.close()
	_check(await _wait_until(func() -> bool: return finale.is_playing, 30), "then a look back")
	var rumble: AudioStreamPlayer = finale.get_node("Rumble")
	_check(await _wait_until(func() -> bool: return rumble.playing, 500), "it rumbles as it falls")
	_check_nothing_floats("while")
	_check(await _wait_until(func() -> bool: return not paused, 800), "and play goes on")
	_check(not rumble.playing, "without the rumble")
	_check_nothing_floats("after")
	await _wait(150)
	_check(not (_collapse.get_node("Rumble") as AudioStreamPlayer).playing, "or that of the escape")
	_check(_level.get_node("Stage").find_children("Tree*", "JungleTree", false, false).all(func(tree: Node3D) -> bool: return tree.visible), "with every tree in view again")
	_check(_is_tree_down(), "the tree is down")
	await _put_ball((_level.get_node("Stage/HavenCheckpoint") as Node3D).global_position + Vector3.UP * 0.8)
	await _wait(5)
	_check(_is_tree_down() and not (_level.get_node("Stage/Escape/Limb1") as Node3D).visible, "and stays down after a respawn there")
	await _close()

	# Skipped as soon as it begins: the tree must not be left standing, or half over.
	await _open(false, false, true)
	(_level.get_node("BossIntro") as TreeSerpentIntro)._has_played = true
	(_level.get_node("CollapseIntro") as FloodIntro)._has_played = true
	finale = _level.get_node("CollapseFinale")
	finale.dialogue = null
	await _go_to_way_out()
	await _put_ball((_level.get_node("Stage/HavenCheckpoint") as Node3D).global_position + Vector3.UP * 0.8)
	_check(await _wait_until(func() -> bool: return finale.is_playing, 60), "the look back again")
	await _wait_until(func() -> bool: return (finale.get_node("Rumble") as AudioStreamPlayer).playing, 500)
	await _wait(20)
	finale.skip()
	_check(await _wait_until(func() -> bool: return not paused, 10) and _is_tree_down(), "skipped, the tree is down at once")
	_check(not (finale.get_node("Rumble") as AudioStreamPlayer).playing, "and quiet")
	await _wait(150)
	_check(not (_collapse.get_node("Rumble") as AudioStreamPlayer).playing, "with the escape quiet as well")
	_level.restart_stage(100)
	await _wait(60)
	_check(_flat(_collapse.get_tree_middle() - (_level.get_node("Stage/HollowFloor") as Node3D).global_position) < 1.0, "and stands again when the stage starts over")
	_check(_village.is_standing() and _collapse._pieces.all(func(piece: TreeCollapse.Piece) -> bool: return piece.body.visible and piece.body.collision_layer != 0), "with the way and the village back as well")
	await _close()


## From safe ground up around the living tree to the goal.
func _up_to_the_sun(with_shard: bool = false) -> void:
	_bot.speed = 6.0
	await _bot.go(_sun("Footbridge", 0.0, 1.0))
	await _bot.go(_sun("Footbridge", 0.0, 7.0))
	await _bot.go(_sun("RiseA", -1.6, 7.0))
	await _bot.go(_sun("CornerA", 0.0, 0.5))
	await _bot.go(_coin_or("Coin2", _sun("RiseB", 0.0, -3.0)))
	await _bot.go(_sun("RiseB", 0.0, 1.0))
	await _bot.go(_sun("CornerB", 0.0, 0.5))
	if with_shard:
		await _to_the_shard()
	await _bot.go(_coin_or("Coin3", _sun("RiseC", 0.0, -3.0)))
	await _bot.go(_sun("RiseC", -1.6, 7.0))
	await _bot.go(_sun("CornerC", 0.0, 0.5))
	await _bot.go(_sun("Landing", 0.0, -3.0))
	await _bounce_up()
	await _bot.go(_coin_or("Coin5", _sun("SunTop", 0.0, 0.0)))
	await _bot.go(_sun("SunTop", 0.0, 0.0))
	await _bot.go((_level.get_node("Goal") as Node3D).global_position)


func _bounce_up() -> void:
	await _bot.go(_sun("Landing", 1.0, 0.0))
	await _bot.follow(func() -> Vector3: return _sun("SunMushroom", 0.0, 5.0),
		func() -> bool: return _level.ball.global_position.y > _sun("SunTop", 0.0).y and _level.ball.is_on_ground())


func _to_the_shard() -> void:
	var sights: PackedStringArray = []
	var shard: Node3D = _level.get_node("StarShard")
	for piece: String in ["Footbridge", "RiseA", "CornerA", "RiseB", "CornerB", "RiseC", "CornerC", "Landing", "SunTop"]:
		var place: Node3D = _level.get_node("Stage/Sunrise/" + piece)
		# From where the camera is, a bit above and behind the ball.
		for behind: float in [0.0, 5.0]:
			var from: Vector3 = place.global_position + Vector3.UP * (1.0 + behind * 0.7) + place.global_basis.z * behind
			if not _is_blocked(from, shard.global_position):
				sights.append(piece)
	_check(sights.is_empty(), "the shard can't be seen from the way up %s" % sights)
	await _bot.settle(_sun("ShardWalk", 0.0, -1.0))
	_bot.speed = 3.0
	await _bot.go(_sun("ShardWalk", 0.0, 6.5))
	var bend: NarrowBridge = _level.get_node("Stage/Sunrise/ShardBend")
	var steps: int = 8
	for i: int in range(1, steps + 1):
		await _bot.go(bend.to_global(bend._centre_line_transform(bend.length * i / steps).origin))
	await _bot.settle(shard.global_position)
	_check(_level.shard_held, "round the tree to the shard")
	for i: int in range(steps, -1, -1):
		await _bot.go(bend.to_global(bend._centre_line_transform(bend.length * i / steps).origin))
	await _bot.go(_sun("ShardWalk", 0.0, -1.0))
	_bot.speed = 6.0


## A place on a piece of the last section.
func _sun(piece: String, right: float, along: float = 0.0) -> Vector3:
	return _at("Sunrise/" + piece, right, along)


## Time Attack has no coins.
func _coin_or(coin: String, place: Vector3) -> Vector3:
	return place if _level.is_time_attack() else (_level.get_node("Coins/" + coin) as Node3D).global_position


func _go_to_haven() -> void:
	_serpent.process_mode = Node.PROCESS_MODE_DISABLED
	_collapse.process_mode = Node.PROCESS_MODE_DISABLED
	await _put_ball((_level.get_node("Stage/Haven") as Node3D).global_position + Vector3.UP * 0.8)
	await _wait(5)


func _test_sunrise(is_time_attack: bool, with_shard: bool) -> void:
	print("  -- up to the sun%s%s" % [", in Time Attack" if is_time_attack else "", ", by way of the shard" if with_shard else ""])
	await _open(is_time_attack)
	await _go_to_haven()
	var start: float = _level.level_timer.elapsed_time
	await _up_to_the_sun(with_shard)
	_bot.release()
	_check(_bot.falls == 0 and _level.damage_taken == 0, "bot never falls out")
	_check(_bot.completed == 1 and _level.coins_collected == _level.get_coins_total(), "and clears the stage with %d coins in %.0f s" % [_level.coins_collected, _level.level_timer.elapsed_time - start])
	if with_shard:
		_check(_level.is_shard_obtained(), "shard secured")
	await _close()


## Whoever finds the goal locked has to get back down for the coins.
func _test_way_back() -> void:
	print("  -- back down from the top")
	await _open(false)
	await _go_to_haven()
	await _put_ball(_sun("SunTop", 0.0, 0.0) + Vector3.UP * 0.8)
	await _wait(20)
	_bot.speed = 4.0
	await _bot.go(_sun("SunTop", -1.0, -5.0))
	await _bot.follow(func() -> Vector3: return _sun("Landing", -1.7, 3.4),
		func() -> bool: return _bot.falls > 0 or (_level.ball.is_on_ground() and _level.ball.global_position.y < _sun("SunTop", 0.0).y - 3.0))
	await _bot.go(_sun("Landing", -1.7, 3.4))
	await _bot.settle(_sun("Landing", -0.5, -2.0))
	_check(_bot.falls == 0 and absf(_level.ball.global_position.y - _sun("Landing", 0.0).y - 0.5) < 0.3, "it drops back onto the landing")
	await _bounce_up()
	_check(_bot.falls == 0 and _level.ball.global_position.y > _sun("SunTop", 0.0).y, "and bounces up again")
	_bot.release()
	await _close()


## The huts on the living tree reach from the bottom to the top: whoever could rest on
## one, until the wind has come back, would hop up from there. So everybody slides off.
func _check_no_rest_on_huts() -> void:
	var resting: PackedStringArray = []
	var ball: Ball = _level.ball
	_level.tilt_controller.input_enabled = false
	for hut: Node in _level.get_node("Stage/Sunrise/Home").get_children():
		if hut is not TreeHouse or not hut.name.begins_with("TrunkHut"):
			continue
		var house := hut as TreeHouse
		for lean: Vector3 in [Vector3.ZERO, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT, Vector3.BACK] as Array[Vector3]:
			for place: Vector3 in [Vector3(0.0, 0.0, 1.9), Vector3(1.8, 0.0, 1.5), Vector3(-1.8, 0.0, 1.5)] as Array[Vector3]:
				ball.reset_to(Transform3D(Basis.IDENTITY, house.to_global(place + Vector3.UP * (house.wall_height + 2.6))))
				await ball.teleported
				for _i in 240:
					ball.set_gravity_direction((Vector3.DOWN + house.global_basis * lean * tan(deg_to_rad(23.0))).normalized())
					await physics_frame
				var at: Vector3 = house.to_local(ball.global_position)
				if at.y > -1.0 and Vector2(at.x, at.z).length() < 4.0:
					resting.append("%s leaning %s: %s" % [hut.name, lean, at])
	_check(resting.is_empty(), "nobody can rest on the huts on the trunk %s" % ", ".join(resting))


## Pip leaves each part at speed: he can cut a corner, not skip the climb.
func _test_flying_up() -> void:
	print("  -- Pip on the way up")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	await _go_to_haven()
	var top: Vector3 = _sun("SunTop", 0.0)
	for from: Array in [["Haven", top], ["Haven", _sun("RiseC", 0.0, 7.0)], ["Haven", _sun("CornerC", 0.0, 1.0)], ["Footbridge", top], ["CornerA", top], ["CornerB", top]]:
		var place: Vector3 = _at("Haven", 0.0) if from[0] == "Haven" else _sun(from[0], 0.0, 0.5)
		for delay: float in [0.0, 0.4]:
			var landed: Vector3 = await _fly(place, from[1], delay)
			# Where he stays, that is: he slides off the roofs of the huts.
			if landed != Vector3.INF:
				for _i in 150:
					await physics_frame
					if _level.ball.global_position.y < place.y - 9.0:
						landed = Vector3.INF
						break
				if landed != Vector3.INF:
					landed = _level.ball.global_position
			_check(landed == Vector3.INF or landed.y < _sun("RiseB", 0.0, 0.0).y + (3.0 if from[0] != "CornerB" else 5.5), "from %s he doesn't get far up (%s)" % [from[0], landed])
	await _check_no_rest_on_huts()
	progress.selected_character = chosen
	await _close()


## It lies on the ground, below the ball.
func _is_tree_down() -> bool:
	return _collapse.tree_parts[0].global_basis.y.y < 0.15 and _collapse.get_tree_middle().y < _level.ball.global_position.y - 5.0


func _in_tree(right: float, back: float) -> Vector3:
	return _boss.to_global(Vector3(right, 0.8, back))


func _flat(offset: Vector3) -> float:
	return Vector2(offset.x, offset.z).length()


func _until(state: TreeSerpent.State, max_frames: int = 1500) -> bool:
	return await _wait_until(func() -> bool: return _boss.state == state, max_frames)


func _is_blocked(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, StagePiece.STAGE_LAYER)
	return not _level.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Still, but alive.
func _hold_ball(at: Vector3) -> void:
	await _put_ball(at)
	await _wait(3)


func _test_rules() -> void:
	print("  -- the fight's rules")
	await _open(false)
	var music: GameMusic = root.get_node("MusicAudio")
	_check(_boss.state == TreeSerpent.State.DORMANT and not (_boss.get_node("BossBar") as CanvasLayer).visible, "nothing to see before the ball gets there")
	_check(not _is_blocked(_in_tree(0.0, 18.0), _in_tree(0.0, 11.0)), "the way in is open")
	_check(_is_blocked(_in_tree(0.2, -11.0), _in_tree(0.2, -18.0)), "the way out is closed")
	await _hold_ball(_in_tree(0.0, 11.6))
	_check(_level.has_reached_checkpoint() and _boss.state == TreeSerpent.State.DORMANT, "a checkpoint before the fight")
	await _hold_ball(_in_tree(0.0, 7.0))
	await _wait(40)
	_check(_boss.state != TreeSerpent.State.DORMANT and _is_blocked(_in_tree(0.2, 18.0), _in_tree(0.2, 11.0)), "the roots close behind the ball")
	_check(music.current_track == GameMusic.Track.DANGER, "with the danger music")

	# A ball that just stays there.
	_check(await _until(TreeSerpent.State.WARNING), "it warns first")
	_check(_boss.get_distance_to_strike(_level.ball.global_position) < 0.0 and not _boss.is_committed(), "and follows the ball")
	_check(await _until(TreeSerpent.State.CROSSING) and await _until(TreeSerpent.State.HIDING), "it goes right across")
	_check(_strikes == 1 and _level.damage_taken == _level.fire_damage, "a ball that stays loses %d HP" % _level.damage_taken)
	_check(_boss._crossing.state == SerpentCrossing.State.LEAVING, "its body slides out after its head")
	_check(await _wait_until(func() -> bool: return not _boss._crossing.is_there(), 100) and _flat(_boss.to_local(_level.ball.global_position)) < _boss.arena_radius and _strikes == 1, "the ball is hit once, and is still in the arena")
	var holes: Array[int] = [_boss._far_hole]
	await _until(TreeSerpent.State.WATCHING)
	holes.append(_boss._hole)
	_check(_boss._attack_index == 1 and holes[0] != holes[1], "then it comes back, from another hole")
	await _until(TreeSerpent.State.STUCK)
	await _wait(60)
	# Too gentle, then hard enough.
	_level.tilt_controller.input_enabled = false
	var head: Vector3 = _boss.get_head_position()
	var line: PackedVector3Array = _boss.get_strike_line()
	var across: Vector3 = (line[1] - line[0]).normalized().cross(Vector3.UP)
	if _flat(_boss.to_local(head + across * 4.0)) > _flat(_boss.to_local(head - across * 4.0)):
		across = -across
	var tickled: Array[int] = [0]
	_boss.tickled.connect(func() -> void: tickled[0] += 1)
	var beside: Vector3 = Vector3(head.x, _boss.global_position.y + 0.8, head.z) + across * 3.0
	await _put_ball_quietly(beside - across * 0.7)
	_level.ball.linear_velocity = -across * 2.5
	await _wait(60)
	_check(_boss.hits == 0 and tickled[0] == 1, "a gentle touch doesn't hurt it")
	_check(_level.ball.global_position.distance_to(head) > 1.6, "its head is solid")
	await _put_ball_quietly(beside)
	_level.ball.linear_velocity = -across * 9.0
	await _wait(25)
	_check(_boss.hits == 1 and _boss.state == TreeSerpent.State.HURT, "ramming it does")
	await _wait(60)
	_check(_flat(_boss.to_local(_level.ball.global_position)) < _boss.arena_radius and _level.state == Level.State.PLAYING, "the ball bounces off, into the arena")

	# The tail: on a ball that stays, and on one that gets out of the way.
	for stays: bool in [true, false]:
		await _put_ball_quietly(_in_tree(0.0, 3.0))
		_level.health = 100
		_boss._attack_index = 1
		_boss._enter(TreeSerpent.State.HIDING)
		await _until(TreeSerpent.State.TAIL_AIMING)
		_strikes = 0
		await _wait_until(func() -> bool: return _boss.is_committed(), 200)
		_check(_boss.get_distance_to_strike(_level.ball.global_position) < 0.0, "the tail follows the ball")
		if not stays:
			var from_middle: Vector3 = _boss.to_local(_level.ball.global_position) * Vector3(1, 0, 1)
			var aside: Vector3 = _boss._tail_way.cross(Vector3.UP) * 3.0
			if (from_middle + aside).length() > (from_middle - aside).length():
				aside = -aside
			await _put_ball_quietly(_boss.to_global(from_middle + aside + Vector3.UP * 0.8))
		await _until(TreeSerpent.State.TAIL_DOWN)
		await _wait(2)
		_check(_strikes == int(stays), "and %s" % ["hits one that stays, once" if stays else "misses one that got away"])
		if not stays:
			_check(not _boss._solid_shapes[0].disabled, "it's solid while it lies there")
	_check(_flat(_boss.to_local(_level.ball.global_position)) < _boss.arena_radius, "the ball is still in the arena")
	await _until(TreeSerpent.State.TAIL_LEAVING)
	_check(_boss._slams_done == _boss.slam_count, "%d slams in a row" % _boss.slam_count)

	# If nobody rams it, it starts the round over.
	await _put_ball_quietly(_in_tree(0.0, 0.0))
	_level.health = 100
	_check(await _until(TreeSerpent.State.STUCK) and await _until(TreeSerpent.State.CROSSING) and _boss.hits == 1, "without a hit, its round starts over")
	await _test_wall_of_body()
	await _test_venom()

	# After a fall it goes on.
	_level.tilt_controller.input_enabled = true
	_level.health = 100
	await _put_ball_quietly(_in_tree(0.0, 18.0))
	_check(await _wait_until(func() -> bool: return _bot.falls == 1, 400), "a ball that got out can fall")
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	_check(_flat(_level.ball.global_position - _in_tree(0.0, 11.6)) < 1.0 and _boss.hits == 1, "and is back at the tree, its hit still counts")
	_check(not _serpent.is_moving and not _is_blocked(_in_tree(0.0, 18.0), _in_tree(0.0, 13.5)), "no chase again, and the roots are open")
	await _wait(120)
	_check(_boss.state == TreeSerpent.State.HIDING, "it waits for the ball")
	# Rolling in, as a player does.
	await _bot.go(_in_tree(0.0, 8.0))
	_bot.release()
	_check(await _until(TreeSerpent.State.WARNING, 200) and _boss.get_attack() == TreeSerpent.Attack.WALL and music.current_track == GameMusic.Track.DANGER, "and goes on with its second round, and the music")

	# Beaten.
	await _beat()
	_check(music.current_track == GameMusic.Track.STAGE, "beaten: the usual music")
	await _wait(100)
	_check(not _is_blocked(_in_tree(0.2, -11.0), _in_tree(0.2, -18.0)) and _is_blocked(_in_tree(0.2, 18.0), _in_tree(0.2, 11.0)), "the way out opens, not the way back")
	_level.restart_stage(100)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_boss.state == TreeSerpent.State.DORMANT and _boss.hits == 0 and _is_blocked(_in_tree(0.2, -11.0), _in_tree(0.2, -18.0))
		and not _is_blocked(_in_tree(0.0, 18.0), _in_tree(0.0, 11.0)) and _serpent.is_moving, "starting over brings it all back")
	await _close()


## In round 2 its body stays in the way, and its tail comes out on the ball's side.
func _test_wall_of_body() -> void:
	var crossing: SerpentCrossing = _boss._crossing
	var wrong: PackedStringArray = []
	for degrees: float in [20.0, 100.0, 200.0, 300.0]:
		_boss._clear_arena()
		_level.health = 100
		_boss._attack_index = 0
		_boss._enter(TreeSerpent.State.HIDING)
		await _until(TreeSerpent.State.HIDING)
		await _until(TreeSerpent.State.CROSSING)
		var place := Vector2.from_angle(deg_to_rad(degrees)) * 7.5
		await _put_ball_quietly(_in_tree(place.y, place.x))
		_level.ball.linear_velocity = Vector3.ZERO
		await _until(TreeSerpent.State.TAIL_RISING)
		await _wait(3)
		var at: Vector3 = _boss.to_local(_level.ball.global_position)
		if crossing.state != SerpentCrossing.State.LYING or crossing.get_side(_boss._hole_place(_boss._hole)) != crossing.get_side(at):
			wrong.append("%.0f: tail on the other side" % degrees)
		# All along it, a ball can't get to the other side.
		for share: float in [0.06, 0.2, 0.5, 0.8, 0.94]:
			var middle: Vector3 = crossing.get_closest(crossing.get_place(crossing._length * share))
			var across: Vector3 = (crossing.get_closest(crossing.get_place(crossing._length * share + 0.5)) - middle).normalized().cross(Vector3.UP) * 2.5
			if not _is_blocked(_boss.to_global(middle - across + Vector3.UP * 0.8), _boss.to_global(middle + across + Vector3.UP * 0.8)):
				wrong.append("%.0f: open at %.2f" % [degrees, share])
		await _until(TreeSerpent.State.TAIL_DOWN)
		if crossing.get_distance(_boss._hole_floor() + _boss._tail_way * _boss._tail_length) < 1.5:
			wrong.append("%.0f: tail in its own body" % degrees)
		await _until(TreeSerpent.State.WARNING)
		if crossing.is_there():
			wrong.append("%.0f: still there for the lunge" % degrees)
	_check(wrong.is_empty(), "its body shuts the ball in with its tail, then goes %s" % [wrong])
	_check(_flat(_boss.to_local(_level.ball.global_position)) < _boss.arena_radius, "the ball is still in the arena")


func _test_venom() -> void:
	_boss._clear_arena()
	_boss.hits = 2
	_boss._attack_index = 0
	_level.health = 100
	await _put_ball_quietly(_in_tree(0.0, 0.0))
	_boss._enter(TreeSerpent.State.HIDING)
	_strikes = 0
	_check(await _until(TreeSerpent.State.SPITTING) and _strikes == 0, "round 3: it spits venom")
	_check(await _wait_until(func() -> bool: return _strikes > 0, 120) and _level.health == 100 - _level.fire_damage, "which burns a ball that stays")
	await _until(TreeSerpent.State.CROSSING)
	_check(_boss._venom.get_count() == _boss.spit_count, "%d puddles stay while it goes on" % _boss.spit_count)
	_level.health = 100
	var mark: int = _boss._attack_index
	_check(mark == 1 and await _until(TreeSerpent.State.STUCK), "twice across, and a lunge")
	await _wait(45)
	_check(_boss._venom.get_count() == 0, "the floor is clear again for the run-up")
	_boss.hits = 1
	_boss._attack_index = 0
	_level.health = 100


## A ball that hides along the wall isn't safe there, from any attack.
func _test_walls() -> void:
	print("  -- along the walls")
	await _open(false)
	await _enter_arena()
	await _until(TreeSerpent.State.HIDING)
	_level.tilt_controller.input_enabled = false
	var missed: PackedStringArray = []
	for degrees: float in [0.0, 25.0, 70.0, 110.0, 180.0, -45.0, -90.0, -150.0]:
		var place := Vector2.from_angle(deg_to_rad(degrees)) * 12.2
		# Up to the first attack of each round that is meant for it there.
		for hits: int in 3:
			_boss._set_solid(false)
			await _put_ball_quietly(_in_tree(place.y, place.x))
			_level.health = 100
			_boss.hits = hits
			_boss._clear_arena()
			_boss._attack_index = 0
			_boss._enter(TreeSerpent.State.HIDING)
			_strikes = 0
			var last: int = 2 if hits == 1 else 1
			await _wait_until(func() -> bool: return _strikes > 0 or _boss._attack_index >= last, 1500)
			if _strikes == 0:
				missed.append("%.0f degrees, round %d" % [degrees, hits + 1])
	_check(missed.is_empty(), "nowhere to hide %s" % [missed])
	# Stuck that close to the wall, its head can still be rammed in time: at the second
	# try at the latest, if it came down in an awkward place.
	var too_late: PackedStringArray = []
	for degrees: float in [0.0, 70.0, 110.0, 180.0, -45.0, -90.0, -150.0]:
		var place := Vector2.from_angle(deg_to_rad(degrees)) * 12.2
		_boss.hits = 0
		for _try: int in 2:
			if _boss.hits > 0:
				break
			_boss._set_solid(false)
			_level.tilt_controller.input_enabled = false
			await _put_ball_quietly(_in_tree(place.y, place.x))
			_level.health = 100
			_boss._clear_arena()
			_boss._attack_index = 2
			_boss._enter(TreeSerpent.State.HIDING)
			await _until(TreeSerpent.State.STUCK)
			_level.tilt_controller.input_enabled = true
			await _ram()
			_bot.release()
		if _boss.hits == 0:
			too_late.append("%.0f degrees" % degrees)
	_check(too_late.is_empty(), "and its head can be rammed there %s" % [too_late])
	await _close()


## Out of HP in the fight: a new fight, but not the chase again.
func _test_lost_fight() -> void:
	print("  -- losing the fight")
	await _open(false)
	_level.game_over_menu = null
	_level.game_over_delay = 0.3
	await _hold_ball(_in_tree(0.0, 11.6))
	await _hold_ball(_in_tree(0.0, 7.0))
	await _until(TreeSerpent.State.HIDING)
	_boss.hits = 2
	_level.health = 10
	_check(await _wait_until(func() -> bool: return _level.state == Level.State.GAME_OVER, 1200), "the last HP are gone")
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_flat(_level.ball.global_position - _in_tree(0.0, 11.6)) < 1.0 and _level.health == _level.max_health, "a retry starts at the tree, with full health")
	_check(_boss.hits == 0 and _boss.state == TreeSerpent.State.HIDING and not _serpent.is_moving, "against a serpent that has recovered too")
	_check(_level.damage_taken > 0, "the damage still counts for the rank")
	# Without the checkpoint, from the very start as always.
	_level._active_checkpoint = null
	_level._take_hit_damage(100)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_level.ball.global_position.distance_to(_level.spawn_point.global_position) < 2.0 and _boss.state == TreeSerpent.State.DORMANT, "from the start if it wasn't reached")
	await _close()


## Run it with a character that has a power.
func _test_curse() -> void:
	print("  -- the curse")
	await _open(false)
	var power: CharacterPower = CharacterHandling.find_power(_level.ball)
	if power == null:
		_check(true, "no power, nothing to curse")
		await _close()
		return
	await _hold_ball(_in_tree(0.0, 11.6))
	_check(power.can_use() and not power.is_cursed, "the power works before the fight")
	await _enter_arena()
	_check(power.is_cursed and not power.can_use(), "not in it")
	await _put_ball(_in_tree(0.0, 11.6))
	await _wait(5)
	_check(not power.is_cursed, "back after a fall")
	await _enter_arena()
	_check(power.is_cursed, "gone again in the arena")
	await _beat()
	_check(not power.is_cursed and power.can_use(), "back for good once it's beaten")
	await _close()


func _test_scene() -> void:
	print("  -- the scene in the tree")
	await _open(false, false, true)
	var intro: TreeSerpentIntro = _level.get_node("BossIntro")
	var has_power: bool = CharacterHandling.find_power(_level.ball) != null
	var pages: int = intro.dialogue.pages.size()
	await _enter_arena()
	_check(intro.is_playing and paused, "the game holds still")
	_check(await _wait_until(func() -> bool: return intro.dialogue.is_open, 900), "then a hint")
	_check(_boss.state == TreeSerpent.State.DIVING and _boss._head.visible and not (_serpent.get_node("Body") as Node3D).visible, "with the serpent in front of the ball")
	_check(intro.dialogue.pages.size() == pages + int(has_power), "which explains the curse, if there's one")
	await create_timer(0.5).timeout
	while intro.dialogue.is_open:
		intro.dialogue._on_button_pressed()
		await create_timer(0.1).timeout
	await _wait(5)
	_check(not paused and _level.state == Level.State.PLAYING, "and play goes on")
	_check(await _until(TreeSerpent.State.WARNING, 600), "with its first attack")
	await _close()

	await _open(false, false, true)
	intro = _level.get_node("BossIntro")
	await _enter_arena()
	intro.skip()
	_check(await _wait_until(func() -> bool: return intro.dialogue.is_open, 10), "it can be skipped, up to the hint")
	paused = false
	await _close()

	await _open(true, false, true)
	intro = _level.get_node("BossIntro")
	await _enter_arena()
	_check(not intro.is_playing and not paused and _boss.state != TreeSerpent.State.ENTERING, "no scene in Time Attack")
	await _close()


## As if it had rolled in there.
func _enter_arena() -> void:
	await _put_ball_quietly(_in_tree(0.0, 9.0))
	await _wait(6)


func _beat() -> void:
	_boss.hits = 2
	_boss._attack_index = 3
	_boss._enter(TreeSerpent.State.STUCK)
	_boss._take_hit(Vector3.BACK)
	await _until(TreeSerpent.State.DEFEATED)
	await _wait(3)


## Without the level or the serpent taking it for a respawn.
func _put_ball_quietly(at: Vector3) -> void:
	_boss.ball.teleported.disconnect(_boss._on_ball_teleported)
	await _put_ball(at)
	_boss.ball.teleported.connect(_boss._on_ball_teleported)
	await _wait(1)


func _press(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"power"
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _open(time_attack: bool, with_opening: bool = false, with_scene: bool = false) -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = time_attack
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	(_level.goal_sequence as RiftGoalSequence).tear_duration = 0.2
	(_level.goal_sequence as RiftGoalSequence).fly_duration = 0.2
	(_level.goal_sequence as RiftGoalSequence).dialogue = null
	_level.results_screen = null
	if not with_opening:
		_level.start_sequence = null
	_serpent = _level.get_node("Serpent")
	_boss = _level.get_node("Stage/Boss")
	_collapse = _level.get_node("TreeCollapse")
	_village = _level.get_node("Stage/Village")
	(_level.get_node("CollapseIntro") as FloodIntro)._has_played = not with_scene
	(_level.get_node("CollapseFinale") as ChaseFinale)._has_played = not with_scene
	(_level.get_node("BossIntro") as TreeSerpentIntro)._has_played = not with_scene
	_strikes = 0
	_boss.struck.connect(func(_ball: Ball) -> void: _strikes += 1)
	root.add_child(_level)
	_bot = StageBot.new(_level, self)
	if not with_opening:
		await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 200)


func _close() -> void:
	_bot.release()  # or the next test starts with its tilt still held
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

## The big message on the screen; empty while there is none.
func _get_message() -> String:
	var label: Label = _level.get_node("Hud").get_node("%MessageLabel")
	return label.text if label.visible else ""
