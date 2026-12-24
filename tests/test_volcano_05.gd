extends SceneTree
## Headless check for World 3's last stage, so far the fight with the golem. A bot
## beats it twice without being hit: with the coins, and in Time Attack. Also
## checks that every blow can be dodged from where it hurts most, what a hit and
## a fall do, that the core only counts while the fist is stuck, the opening
## scene, the music, and that nobody flies past the golem.
## Run: godot --headless --path . --script res://tests/test_volcano_05.gd
## Add "-- coins", "-- time", "-- rules" or "-- scene" to run just one of them.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/volcano_05.tscn"
## Where the bot waits for the next blow, seen from the golem.
const WAITING_PLACE := Vector3(0.0, 0.0, 16.5)

var _failures: int = 0
var _level: Level
var _bot: StageBot
var _golem: LavaGolem
var _strikes: int = 0


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"coins": _play.bind(false), "time": _play.bind(true), "rules": _test_rules, "scene": _test_scene,
	}
	var chosen: Array = tests.keys().filter(func(test: String) -> bool: return only.has(test))
	for test: String in tests.keys() if chosen.is_empty() else chosen:
		print("  -- %s" % test)
		await tests[test].call()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(is_time_attack: bool) -> void:
	await _open(is_time_attack)
	var arena: Node3D = _level.get_node("Stage/Arena")
	if is_time_attack:
		_check(_level.get_coins_total() == 0, "no coins")
	else:
		var gate: SectionGate = _level.get_node("Stage/Gate")
		_check(_level.get_coins_total() == 5 and not gate.is_open, "5 coins keep the gate closed")
		for i in 5:
			var coin: Node3D = _level.get_node("Coins/Section1/Coin%d" % (i + 1))
			if i == 4:
				await _bot.go(_at("CornerB", 0.0, 5.0))
			await _bot.go(coin.global_position)
		_check(gate.is_open, "and open it")
	await _bot.go(_at("CornerA", 0.0, 5.0))
	await _bot.go(_at("CornerB", 0.0, 5.0))
	await _bot.go(_at("GatePad", 0.0, 5.0))
	await _bot.go(_at("Causeway", 0.0, 1.0))
	await _bot.go(arena.global_position + Vector3(0.0, 0.0, 6.0))
	_note("arena")
	await _fight()
	_note("golem beaten")
	_check(_golem.state == LavaGolem.State.DEFEATED and _golem.hits == 3, "three hits beat it")
	_check(_strikes == 0 and _level.damage_taken == 0, "without a blow to the ball (%d damage)" % _level.damage_taken)
	var door: BossDoor = _level.get_node("Stage/Door")
	_check(door.is_open, "the door opens")
	await _bot.go(_golem.to_global(Vector3(0.0, 0.0, 5.0)))
	await _wait(roundi(door.open_duration * 60.0))
	await _bot.go(_golem.to_global(Vector3(0.0, 0.0, -4.5)))
	await _bot.go(_golem.to_global(Vector3(0.0, 0.0, -9.5)))
	await _bot.go((_level.get_node("Goal") as Node3D).global_position)
	_bot.release()
	_note("goal")
	_check(_bot.falls == 0 and _bot.completed == 1, "across its back to the goal")
	await _close()


func _fight() -> void:
	var round_seen: int = -1
	for _i in 60:
		if _golem.state == LavaGolem.State.DEFEATED or _bot.completed > 0 or _level.state == Level.State.GAME_OVER:
			return
		if _golem.hits != round_seen:
			round_seen = _golem.hits
			_note("round %d" % (round_seen + 1))
		var state: LavaGolem.State = _golem.state
		if _golem.is_core_open():
			await _climb()
		elif state == LavaGolem.State.PLANTED and _golem.get_attack() == LavaGolem.Attack.WHEEL:
			await _bot.follow(_lead, func() -> bool: return _golem.state != state)
		else:
			await _bot.follow(_get_safe_place, func() -> bool: return _golem.state != state)


## Around the fist to where the arm starts, and up.
func _climb() -> void:
	var is_over := func() -> bool: return not _golem.is_core_open()
	var hits: int = _golem.hits
	var start: Vector3 = _golem.get_ramp_start()
	var along: Vector3 = ((_golem.get_ramp_end() - start) * Vector3(1.0, 0.0, 1.0)).normalized()
	var across := Vector3(-along.z, 0.0, along.x)
	var from: Vector3 = _level.ball.global_position - start
	var side: float = 1.0 if from.dot(across) >= 0.0 else -1.0
	var corner: Vector3 = start + across * side * 3.4 - along * 0.4
	var foot: Vector3 = start - along * 1.7
	if from.dot(along) > 0.0:
		await _bot.follow(func() -> Vector3: return corner, func() -> bool: return is_over.call() or _flat(_level.ball.global_position - corner) < 0.8)
	await _bot.follow(func() -> Vector3: return foot, func() -> bool: return is_over.call() or _flat(_level.ball.global_position - foot) < 0.6)
	var left: Array[float] = [0.0]
	await _bot.follow(func() -> Vector3:
			left[0] = _golem.get_time_left()
			var gone: float = (_level.ball.global_position - start).dot(along)
			return start + along * (gone + 5.0), is_over)
	_check(_golem.hits == hits + 1, "up the arm into the core (%.1f s to spare)" % left[0])


## The nearest place out of the marked danger and away from the jets and the edge.
func _get_safe_place() -> Vector3:
	var here: Vector3 = _golem.to_local(_level.ball.global_position)
	var is_warned: bool = _golem.state in [LavaGolem.State.WARNING, LavaGolem.State.SLAMMING] or (_golem.state == LavaGolem.State.PLANTED)
	var goal: Vector3 = here if is_warned else WAITING_PLACE
	var best := WAITING_PLACE
	var best_distance: float = INF
	for x in range(-8, 9):
		for z in range(4, 22):
			var place := Vector3(x, 0.0, z)
			if _flat(place - Vector3(0.0, 0.0, _golem.arena_distance)) > _golem.arena_radius - 1.5:
				continue
			if _golem.get_attack() == LavaGolem.Attack.WHEEL and _flat(place - Vector3(0.0, 0.0, _golem.arena_distance)) < 6.0:
				continue
			if is_warned and _golem.get_distance_to_mark(_golem.to_global(place)) < 0.9:
				continue
			if _golem.hits == 2 and _jets().any(func(jet: Node3D) -> bool: return _flat(jet.position - place) < 2.4):
				continue
			var distance: float = _flat(place - goal)
			if distance < best_distance:
				best_distance = distance
				best = place
	return _golem.to_global(best)


## Around with the flames, halfway between them.
func _lead() -> Vector3:
	var hub: Vector3 = (_golem.get_node("Wheel") as Node3D).global_position
	var from_hub: Vector3 = _level.ball.global_position - hub
	var place: float = atan2(from_hub.x, from_hub.z)
	var flame: Vector3 = (_golem.get_node("Wheel") as Node3D).global_basis.x
	var direction: float = _golem._wheel_direction
	var behind: float = fposmod(rad_to_deg(atan2(flame.x, flame.z) - place) * direction, 180.0)
	place += deg_to_rad(clampf(20.0 + (behind - 90.0) * 0.8, -40.0, 50.0)) * direction
	return hub + Vector3(sin(place), 0.0, cos(place)) * 6.4


func _jets() -> Array[Node]:
	return _golem.get_node("FloorJets").get_children()


func _test_rules() -> void:
	await _open(false)
	_check(not _golem.visible and _golem.state == LavaGolem.State.DORMANT, "nothing to see before the ball gets there")
	# A checkpoint, as if the coins were there.
	for coin: Coin in _level._coins:
		coin._on_body_entered(_level.ball)
	await _wait(5)
	await _put_ball((_level.get_node("Stage/Checkpoint") as Node3D).global_position + Vector3.UP * 0.8)
	await _wait(10)
	_check(_level.has_reached_checkpoint(), "a checkpoint before the fight")

	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
	await _until(func() -> bool: return _golem.state == LavaGolem.State.WARNING)
	_check(_golem.get_distance_to_mark(_level.ball.global_position) < 0.0, "it aims at the ball")
	await _until(func() -> bool: return _golem.state == LavaGolem.State.PLANTED)
	await _wait(3)
	_check(_strikes == 1 and _level.damage_taken == _level.fire_damage, "a ball that stays loses %d HP" % _level.damage_taken)
	await _wait(60)
	_check(_level.state == Level.State.PLAYING and _is_in_arena(), "and is still in the arena")
	_check((_golem._arms[_golem._striking] as GolemArm).is_solid(), "next to a solid arm")
	await _until(func() -> bool: return not _golem.is_core_open())
	await _until(func() -> bool: return _golem.state == LavaGolem.State.AIMING)
	await _put_ball(_golem.to_global(Vector3(0.0, 4.9, 6.0)))
	await _wait(20)
	_check(_golem.hits == 0, "the core doesn't count while it's covered")

	for round_index in 3:
		await _put_ball(_golem.to_global(Vector3(5.0, 0.8, 15.0)))
		await _until(func() -> bool:
			_level.health = 100
			return _golem.is_core_open())
		await _wait(5)
		await _put_ball_quietly(_golem.get_ramp_end() + _golem._torso.global_basis.z * 2.2 + Vector3.UP * 0.6)
		await _until(func() -> bool: return _golem.hits == round_index + 1)
		_check(_golem.hits == round_index + 1, "hit %d" % (round_index + 1))
		if round_index == 0:
			await _test_wheel()
		if round_index < 2:
			await _wait(100)
			_check(_level.state == Level.State.PLAYING and _is_in_arena(), "throws the ball back into the arena (%s)" % _golem.to_local(_level.ball.global_position).round())
		if round_index == 0:
			var falls: int = _bot.falls
			await _put_ball(_golem.to_global(Vector3(11.0, 0.8, 12.0)))
			await _until(func() -> bool: return _bot.falls > falls)
			_level.health = 100
			await _until(func() -> bool: return _level.state == Level.State.PLAYING)
			_check(_golem.hits == 1 and _golem.state == LavaGolem.State.WAITING, "after a fall it keeps its hit, and waits")
	await _until(func() -> bool: return _golem.state == LavaGolem.State.DEFEATED)
	await _wait(5)
	var back: float = (_golem._torso.global_position.y + LavaGolem.TORSO_TOP)
	_check(absf(back) < 0.02, "its back ends level with the arena")

	_level.restart_stage(100)
	await _until(func() -> bool: return _level.state == Level.State.PLAYING)
	var door: BossDoor = _level.get_node("Stage/Door")
	_check(_golem.state == LavaGolem.State.DORMANT and _golem.hits == 0 and not door.is_open, "starting over brings it all back")
	await _close()


## Halfway between the flames all along: fine further out, but not next to the fist.
func _test_wheel() -> void:
	for distance: float in [6.4, 4.0]:
		await _put_ball(_golem.to_global(Vector3(0.0, 0.8, _golem.arena_distance + 7.0)))
		await _until(func() -> bool: return _golem.state == LavaGolem.State.PLANTED)
		var before: int = _level.damage_taken
		var hub: Vector3 = (_golem.get_node("Wheel") as Node3D).global_position
		while _golem.state == LavaGolem.State.PLANTED:
			_level.health = 100
			_level.ball.global_position = hub + (_golem.get_node("Wheel") as Node3D).global_basis.z * distance
			_level.ball.linear_velocity = Vector3.ZERO
			await physics_frame
		if distance > 5.0:
			_check(_level.damage_taken == before, "going around with the flames is safe")
		else:
			_check(_level.damage_taken > before, "but not right next to the fist")


func _test_scene() -> void:
	await _open(false, true)
	var intro: GolemIntro = _level.get_node("GolemIntro")
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 18.0)))
	await _wait(5)
	_check(intro.is_playing and paused, "the golem rises while the game holds still")
	_check(_get_music() == GameMusic.Track.DANGER, "with the music for danger")
	await _until(func() -> bool: return not intro.is_playing)
	_check(intro.dialogue.is_open and _golem.state != LavaGolem.State.RISING, "then a hint")
	await create_timer(0.5).timeout
	while intro.dialogue.is_open:
		intro.dialogue._on_button_pressed()
		await create_timer(0.1).timeout
	await _wait(5)
	_check(not paused and _level.state == Level.State.PLAYING, "and play goes on")
	_golem.hits = 2
	_golem._attack_index = 2
	_golem._enter(LavaGolem.State.PLANTED)
	_golem._take_hit()
	await _until(func() -> bool: return _golem.state == LavaGolem.State.DEFEATED)
	_check(_get_music() == GameMusic.Track.STAGE, "the usual music once it's beaten")
	await _close()


func _get_music() -> GameMusic.Track:
	return (root.get_node(^"MusicAudio") as GameMusic).current_track


func _is_in_arena() -> bool:
	var at: Vector3 = _golem.to_local(_level.ball.global_position)
	return at.y > 0.0 and _flat(at - Vector3(0.0, 0.0, _golem.arena_distance)) < _golem.arena_radius


func _open(time_attack: bool, with_scene: bool = false) -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = time_attack
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	_level.start_sequence = null
	_level.results_screen = null
	_level.intro_dialogue = null
	(_level.get_node("GolemIntro") as GolemIntro)._has_played = not with_scene
	root.add_child(_level)
	_golem = _level.get_node("Stage/Golem")
	_strikes = 0
	_golem.struck.connect(func(ball: Ball) -> void:
		_strikes += 1
		print("       struck at %s" % _golem.to_local(ball.global_position)))
	for jet: Node in _golem.find_children("*", "Area3D", true, false):
		if jet is FireJet:
			(jet as FireJet).burned.connect(func(ball: Ball) -> void: print("       burned by %s at %s" % [jet.name, _golem.to_local(ball.global_position)]))
	for _i in 200:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	_bot = StageBot.new(_level, self)
	_bot.speed = 6.5 if time_attack else 5.5


func _close() -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_bot.release()
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


func _put_ball(at: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _level.ball.teleported


## Without the golem noticing, as a respawn would make it.
func _put_ball_quietly(at: Vector3) -> void:
	_level.ball.teleported.disconnect(_golem._on_ball_teleported)
	await _put_ball(at)
	_level.ball.teleported.connect(_golem._on_ball_teleported)


## A place on a piece: how far to the right of its start, and how far along it.
func _at(piece: String, right: float, along: float) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_transform * Vector3(right, 0.0, -along)


func _flat(offset: Vector3) -> float:
	return Vector2(offset.x, offset.z).length()


func _wait(ticks: int) -> void:
	for _i in ticks:
		await physics_frame


func _until(condition: Callable) -> void:
	for _i in 60 * 30:
		if condition.call():
			return
		await physics_frame
	print("       waited in vain")


func _note(where: String) -> void:
	print("       %s at %.1f s" % [where, _level.level_timer.elapsed_time])


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
