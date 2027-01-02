extends SceneTree
## Headless check for World 5's last stage: the way up past the blade statues, and the
## three phases of the fight with the Warden. A bot that only reacts to what it can see
## beats it without being hit, with the coins and in Time Attack. Also checks what a hit
## and a fall do, which legs can be rammed, that there's nowhere to hide, the curse, the
## opening scene, the music, and that the sword never cuts into the Warden itself.
## Run: godot --headless --path . --script res://tests/test_fortress_05.gd
## Add "-- coins", "-- time", "-- fight", "-- rules", "-- walls", "-- lost", "-- curse", "-- scene", "-- shard",
## "-- statues", "-- armor", "-- second", "-- worlds", "-- skip", "-- slow", "-- duel", "-- slowduel", "-- sphere", "-- clash", "-- sealing" or "-- view" to run just some of them, and "log" for more to read.

const StageBot := preload("res://tests/stage_bot.gd")
const Clipping := preload("res://tests/warden_clipping.gd")
const STAGE_PATH := "res://scenes/levels/fortress_05.tscn"
## How long the bot takes to notice that the Warden winds up for a blow.
const REACTION: int = 18
## Instead of the rounds the Sphere makes up.
const SPHERE_PLANS: Array[Array] = [
	[WardenSphere.Attack.STORM, WardenSphere.Attack.CHARGE],
	[WardenSphere.Attack.STORM, WardenSphere.Attack.CHARGE, WardenSphere.Attack.RUSH],
	[WardenSphere.Attack.STORM, WardenSphere.Attack.CHARGE, WardenSphere.Attack.SLAM, WardenSphere.Attack.CHARGE, WardenSphere.Attack.RUSH],
]

var _failures: int = 0
var _level: Level
var _bot: StageBot
var _boss: Warden
var _was_rolling_heard: bool = false
var _strikes: int = 0
var _cuts: int = 0
var _seen_for: int = 0
var _look_in: int = 0
## Ticks between two looks at what's coming.
var _look_every: int = 6
## The same in the duel.
var _react_after: int = REACTION
var _way_out := Vector3.ZERO


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"coins": _play.bind(false), "time": _play.bind(true), "fight": _test_fight.bind([Vector2(0, 11), Vector2(-7, 7)]), "fight2": _test_fight.bind([Vector2(9, 2), Vector2(5, -9)]), "first": _test_first_fight, "rules": _test_rules, "walls": _test_walls,
		"lost": _test_lost_fight, "curse": _test_curse, "scene": _test_scene, "shard": _test_shard, "statues": _test_statues,
		"armor": _test_armor, "second": _test_second_fight, "worlds": _test_worlds, "skip": _test_skip, "slow": _test_slow_player,
		"duel": _test_duel, "slowduel": _test_slow_duel, "sphere": _test_sphere, "clash": _test_clash, "sealing": _test_sealing, "view": _test_view,
	}
	var chosen: Array = tests.keys().filter(func(test: String) -> bool: return only.has(test))
	for test: String in tests.keys() if chosen.is_empty() else chosen:
		await tests[test].call()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "%d FAILURE(S)" % _failures))
	quit(mini(_failures, 1))


# ---- The whole stage

func _play(is_time_attack: bool) -> void:
	print("  -- %s" % ("Time Attack" if is_time_attack else "with all coins"))
	await _open(is_time_attack)
	_bot.speed = 7.0
	await _climb(not is_time_attack)
	var reached_at: float = _level.level_timer.elapsed_time
	_check(_bot.falls == 0 and _cuts == 0, "up to the hall in %.0f s, cut %d time(s)" % [reached_at, _cuts])
	await _enter_hall()
	# The blows are meant to land now and then; what they cost is for "first" and "fight" to check.
	_level.max_health = 1000
	_level.health = 1000
	await _fight()
	_check(_boss.state == Warden.State.DEFEATED, "the Warden is beaten in %.0f s, struck %d time(s)" % [_level.level_timer.elapsed_time - reached_at, _strikes])
	await _wait(70)
	_bot.speed = 6.0
	await _bot.go(_hall(0.0, 0.0))
	await _bot.go(_hall(0.0, -14.5))
	await _bot.go(_hall(0.0, -20.5))
	await _wait(30)
	_bot.release()
	_check(_bot.completed == 1 and _bot.falls == 0, "goal at %.0f s" % _level.level_timer.elapsed_time)
	await _close()


func _climb(with_coins: bool) -> void:
	var coins: Array[Vector3] = []
	if with_coins:
		for coin: Node in _level.get_node("Coins/Section1").get_children():
			coins.append((coin as Node3D).global_position)
	var statues: Array[Node] = _level.find_children("Blade*", "BladeStatue", true, false)
	var stops: Array[Vector3] = coins.duplicate()
	if not with_coins:
		stops = [_at("RampA", 0.0), _at("Court", 0.0), _at("RampB", 0.0), _at("Avenue", 0.0), _at("RampC", 0.0), _at("Landing", 0.0)]
	var passed: Array[Node] = []
	stops.append(_at("Landing", 0.0, 12.0))
	for stop: Vector3 in stops:
		for statue: BladeStatue in statues:
			if passed.has(statue) or statue.global_position.z < stop.z:
				continue
			passed.append(statue)
			await _pass(statue)
		await _bot.go(stop)
	await _bot.go(_at("Causeway", 0.0, 4.0))


## Waits in front of it until the blade is up again, then past it.
func _pass(statue: BladeStatue) -> void:
	var line: float = statue.global_position.z
	var x: float = _level.ball.global_position.x * 0.5
	var before := Vector3(x, 0.0, line + 3.2)
	await _bot.follow(func() -> Vector3: return before, func() -> bool:
		var is_near: bool = _level.ball.global_position.z < line + 4.4
		return is_near and not statue.is_down() and statue.get_time_to_blow() > 1.3)
	await _bot.go(Vector3(x, 0.0, line - 2.6))


func _enter_hall() -> void:
	await _bot.go(_hall(0.0, 13.0))
	await _bot.follow(func() -> Vector3: return _hall(0.0, 9.0), func() -> bool: return _boss.state != Warden.State.DORMANT)


# ---- The fight

## All of its phases. It takes so long that it's two tests, to run side by side.
func _test_fight(places: Array) -> void:
	print("  -- the fight")
	for from: Vector2 in places:
		await _open(true)
		await _put_ball(_hall(from.x, from.y))
		# What counts is how much it costs, not whether the bot's luck holds.
		_level.max_health = 1000
		_level.health = 1000
		await _fight()
		_check(_boss.state == Warden.State.DEFEATED, "bot wins from %s in %.0f s" % [from, _level.level_timer.elapsed_time])
		_check(_level.damage_taken <= 180, "for %d HP" % _level.damage_taken)
		await _close()


## Up to the end of this phase.
func _fight(last_phase: int = Warden.PHASES) -> void:
	_bot.speed = 8.0
	for _i in 300:
		if _boss.phase > last_phase or _boss.is_beaten() or _bot.completed > 0 or _level.state != Level.State.PLAYING:
			break
		var state: Warden.State = _boss.state
		if _boss.is_open_to_attack():
			await _ram()
		elif _boss.is_heart_open():
			await _bounce()
		elif _boss.phase == 3 and _boss.get_sphere().is_wobbling():
			await _ram_sphere()
		elif _boss.phase == 3:
			var frames: Array[int] = [0]
			await _bot.follow(func() -> Vector3:
				var is_storm: bool = _boss.get_sphere().storm.get_count() > 0 and not _boss.get_sphere().is_committed() and _boss.get_sphere().move != WardenSphere.Move.LEAPING
				return _get_safe_place_from_worlds() if is_storm else _get_safe_place_from_sphere(), func() -> bool:
				frames[0] += 1
				return _boss.is_beaten() or _boss.get_sphere().is_wobbling() or frames[0] > 600)
		elif _boss.phase > 1:
			# In parts: the last attack is longer than the bot's patience.
			var frames: Array[int] = [0]
			await _bot.follow(_get_safe_place_from_worlds, func() -> bool:
				frames[0] += 1
				return _boss.state != state or frames[0] > 600)
		else:
			var frames: Array[int] = [0]
			await _bot.follow(_get_safe_place_from_worlds, func() -> bool:
				frames[0] += 1
				_seen_for = _seen_for + 1 if _boss.is_committed() or _boss.state == Warden.State.AIMING else 0
				return _boss.is_open_to_attack() or _boss.phase > 1 or frames[0] > 600)
	_bot.release()
	if last_phase == Warden.PHASES:
		await _until(Warden.State.DEFEATED, 400)


## Straight at it, after backing off a bit if it's too close.
func _ram_sphere() -> void:
	var sphere: WardenSphere = _boss.get_sphere()
	var is_over := func() -> bool: return not sphere.is_wobbling()
	while not is_over.call() and not _bot._stuck and _level.state == Level.State.PLAYING:
		var out: Vector3 = (sphere.place * Vector3(1, 0, 1)).normalized()
		await _bot.follow(func() -> Vector3: return _hall(out.x * 7.5, out.z * 7.5), func() -> bool:
			var here: Vector3 = _boss.to_local(_level.ball.global_position) * Vector3(1, 0, 1)
			return is_over.call() or here.dot(out) < 9.0 and absf(here.dot(out.cross(Vector3.UP))) < 2.0)
		_bot.speed = 9.0
		var frames: Array[int] = [0]
		await _bot.follow(func() -> Vector3: return _hall(out.x * 16.0, out.z * 16.0), func() -> bool:
			frames[0] += 1
			return is_over.call() or frames[0] > 90)
		_bot.speed = 8.0


## Like someone who sees where it's heading only a moment after it has committed itself.
func _get_safe_place_from_sphere() -> Vector3:
	var sphere: WardenSphere = _boss.get_sphere()
	var ball: Vector3 = _level.ball.global_position
	var here: Vector3 = _boss.to_local(ball) * Vector3(1, 0, 1)
	_seen_for = _seen_for + 1 if sphere.is_committed() or sphere.move == WardenSphere.Move.LEAPING else 0
	if _seen_for < _react_after:
		# Around the hall, not near the edge. It keeps rolling: a dash leaves no time to start.
		var speed: Vector3 = _boss.global_basis.inverse() * _level.ball.linear_velocity
		var turn: float = 1.0 if here.cross(speed).y >= 0.0 else -1.0
		return _boss.to_global((here.normalized() if here.length() > 0.5 else Vector3.BACK).rotated(Vector3.UP, turn * 1.0) * 8.0 + Vector3.UP * 0.8)
	# On in the way it rolls, if it can.
	var ahead: Vector3 = here + _boss.global_basis.inverse() * _level.ball.linear_velocity * Vector3(1, 0, 1) * 0.5
	var best := here
	var least: float = INF
	for x in range(-22, 23):
		for z in range(-22, 23):
			var place := Vector3(x, 0.0, z) * 0.5
			if place.length() > 11.0:
				continue
			var cost: float = place.distance_to(ahead) + maxf(1.2 - sphere.get_distance_to_strike(place, _level.ball.ball_radius), 0.0) * 12.0 + maxf(place.length() - 8.0, 0.0)
			if cost < least:
				least = cost
				best = place
	return _boss.to_global(best + Vector3.UP * 0.8)


# ---- The duel

## `most_lost`: HP on average. Its rounds are different each time, and so is the bot's luck.
func _test_duel(most_lost: int = 75) -> void:
	print("  -- the duel")
	var lost: int = 0
	for from: Vector2 in [Vector2(0, 11), Vector2(-7, 7), Vector2(9, 2), Vector2(5, -9)]:
		await _open(true)
		await _start_duel(from)
		var before: float = _level.level_timer.elapsed_time
		var damage_before: int = _level.damage_taken
		_level.health = 1000
		var damage: Array[String] = []
		_level.ball.was_hit.connect(func() -> void: damage.append("round %d, %s, %.1f m out" % [_boss.hits + 1,
			WardenSphere.Move.find_key(_boss.get_sphere().move), _flat(_boss.to_local(_level.ball.global_position))]))
		await _fight()
		_check(_boss.state == Warden.State.DEFEATED and _bot.falls == 0, "bot wins from %s in %.0f s, %d fall(s)" % [from, _level.level_timer.elapsed_time - before, _bot.falls])
		lost += _level.damage_taken - damage_before
		_check(_level.damage_taken - damage_before <= most_lost + 30, "%d HP lost %s" % [_level.damage_taken - damage_before, damage])
		await _close()
	_check(lost / 4.0 <= most_lost, "%.0f HP on average" % (lost / 4.0))


func _test_slow_duel() -> void:
	_react_after = 34
	_look_every = 20
	await _test_duel(85)
	_react_after = REACTION
	_look_every = 6


func _start_duel(from: Vector2) -> void:
	await _put_ball(_hall(from.x, from.y))
	await _until(Warden.State.WAITING)
	_boss.phase = 3
	_boss.hits = 0
	_boss._enter(Warden.State.REBORN)
	await _put_ball_quietly(_hall(from.x, from.y))
	await _until(Warden.State.DUEL)


func _test_sphere() -> void:
	print("  -- the duel's rules")
	await _open(false)
	var sphere: WardenSphere = _boss.get_sphere()
	(_level.get_node("Stage/CheckpointA") as Checkpoint).is_locked = false
	await _put_ball(_at("CheckpointA", 0.0) + Vector3.UP * 0.8)
	await _wait(4)
	_check(_is_blocked(_hall(12.0, 0.0), _hall(17.0, 0.0)), "there's a railing at first")
	await _start_duel(Vector2(0.0, 11.0))
	await _wait(110)
	_check(not _is_blocked(_hall(12.0, 0.0), _hall(17.0, 0.0)) and not (_level.get_node("Stage/Rim8") as Node3D).visible, "not anymore")
	_check(not _boss._body.sword.visible and not _boss._body._halo.visible and _boss._body.scale.x < 0.5, "it's small, without its sword and its halo")

	# Nowhere to hide, and nobody is thrown off the edge.
	_level.tilt_controller.input_enabled = false
	var missed: PackedStringArray = []
	var thrown: PackedStringArray = []
	for at: Vector2 in [Vector2(0, 0.5), Vector2(7, 3), Vector2(-7.5, 1), Vector2(3, -6), Vector2(10, 5), Vector2(13.8, 0), Vector2(-9.8, -9.8), Vector2(0, 13.6), Vector2(4.2, -14.2), Vector2(-4.2, -14.2), Vector2(0, -14.4), Vector2(-9.5, 9.5)]:
		for slam: bool in [false, true]:
			sphere.put(sphere.get_far_place(Vector3(at.x, 0.0, at.y)), 2)
			sphere._plan = SPHERE_PLANS[2]
			sphere._attack_index = 2 if slam else 1
			await _put_ball_quietly(_hall(at.x, at.y))
			_level.max_health = 1000
			_level.health = 1000
			var before: int = _level.damage_taken
			_strikes = 0
			await _wait_until(func() -> bool: return _level.damage_taken > before or sphere.is_wobbling(), 700)
			# By itself, or by what a leap splashes around.
			if _level.damage_taken == before or _level.damage_taken - before > _level.fire_damage:
				missed.append("%s %s: %d HP, %s, %s, %d shots, ball %s" % [at, "leap" if slam else "charge", _level.damage_taken - before, WardenSphere.Move.keys()[sphere.move], sphere.place, sphere.storm.get_count(), _boss.to_local(_level.ball.global_position)])
			sphere.put(Vector3.ZERO, 0)
			sphere.move = WardenSphere.Move.GONE
			sphere._is_last = true
			await _wait(100)
			if _bot.falls > 0 or _flat(_boss.to_local(_level.ball.global_position)) > 15.0:
				thrown.append("%s %s, to %s" % [at, "leap" if slam else "charge", _boss.to_local(_level.ball.global_position)])
				_bot.falls = 0
				await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
				_level.tilt_controller.input_enabled = false
	_check(missed.is_empty(), "a ball that stays is hit everywhere %s" % [missed])
	_check(thrown.is_empty(), "but not thrown off the edge %s" % [thrown])
	_level.max_health = 100
	_level.health = 100

	# Its storms reach everywhere, one hit at a time, and don't push anybody off either.
	missed = []
	for at: Vector2 in [Vector2(0, 3.2), Vector2(7, 3), Vector2(-9, -8), Vector2(13.6, 0), Vector2(-9.6, 9.6), Vector2(0, -13.8)]:
		for which: int in 3:
			await _put_ball_quietly(_hall(at.x, at.y))
			_level.max_health = 1000
			_level.health = 1000
			sphere.put(Vector3.ZERO, which)
			sphere._plan = [WardenSphere.Attack.STORM, WardenSphere.Attack.CHARGE]
			var before: int = _level.damage_taken
			await _wait_until(func() -> bool: return sphere._attack_index > 0, 900)
			if _level.damage_taken == before:
				missed.append("%s, round %d" % [at, which + 1])
			if _bot.falls > 0 or _level.damage_taken - before > 35:
				missed.append("%s, round %d: %d HP, %d fall(s)" % [at, which + 1, _level.damage_taken - before, _bot.falls])
				_bot.falls = 0
				await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
				_level.tilt_controller.input_enabled = false
	_check(missed.is_empty(), "its storms reach everywhere, without throwing anybody off %s" % [missed])
	_level.max_health = 100
	_level.health = 100

	# It bounces off the gates, and only wobbles where nothing is in the way.
	var wrong: PackedStringArray = []
	for degrees in range(0, 360, 15):
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(degrees))
		await _put_ball_quietly(_hall(way.x * 3.0, way.z * 3.0) + Vector3.UP * 5.0)
		sphere.put(way * -3.0, 0)
		sphere._plan = SPHERE_PLANS[0]
		sphere._way = way
		sphere._attack_index = 1
		sphere._enter(WardenSphere.Move.CHARGING)
		sphere._find_end()
		var is_gate: bool = sphere._is_end_blocked
		await _put_ball_quietly(_hall(way.z * 8.0, -way.x * 8.0))
		await _wait_until(func() -> bool: return sphere.move != WardenSphere.Move.CHARGING, 300)
		if sphere.is_wobbling() == is_gate or _touches_stage(sphere):
			wrong.append("%d degrees, at %s" % [degrees, sphere.place])
	_check(wrong.is_empty(), "it wobbles at the edge, and bounces off the gates %s" % [wrong])

	# Straight back from the edge, and sooner than with a run-up.
	await _put_ball_quietly(_hall(-9.0, 0.0))
	_level.health = 100
	sphere.put(Vector3.RIGHT * 6.0, 1)
	sphere._plan = SPHERE_PLANS[1]
	sphere._way = Vector3.RIGHT
	sphere._attack_index = 1
	sphere._enter(WardenSphere.Move.CHARGING)
	sphere._find_end()
	await _wait_until(func() -> bool: return sphere.move == WardenSphere.Move.BOUNCING, 300)
	_check(sphere.storm.get_count() > 10, "a dash throws things around (%d)" % sphere.storm.get_count())
	var moves: Array[WardenSphere.Move] = []
	var ticks: int = 0
	while sphere.move != WardenSphere.Move.CHARGING and ticks < 300:
		if not moves.has(sphere.move):
			moves.append(sphere.move)
		ticks += 1
		await physics_frame
	_check(not moves.has(WardenSphere.Move.PROWLING) and ticks > 30 and ticks < 70, "it rushes straight back from the edge (%.1f s)" % (ticks / 60.0))
	var is_repeated: bool = false
	for which: int in 3:
		for _i in 8:
			var plan: Array = sphere._plan
			sphere.start_round(which)
			is_repeated = is_repeated or sphere._plan == plan or sphere.get_attack() == WardenSphere.Attack.RUSH
			plan = sphere.storm._plan
			sphere.storm.start(which, Vector3.BACK)
			is_repeated = is_repeated or sphere.storm._plan == plan
	sphere.put_away()
	_check(not is_repeated, "no round is the same twice in a row")
	var is_wrong: bool = false
	for which: int in 3:
		for _i in 30:
			sphere.start_round(which)
			is_wrong = is_wrong or sphere._plan.count(WardenSphere.Attack.STORM) != 1 or not sphere._plan.back() in [WardenSphere.Attack.CHARGE, WardenSphere.Attack.RUSH]
			for i: int in sphere._plan.size():
				is_wrong = is_wrong or sphere._plan[i] == WardenSphere.Attack.RUSH and not sphere._plan[i - 1] in [WardenSphere.Attack.CHARGE, WardenSphere.Attack.RUSH]
	_check(not is_wrong, "each has a storm, and ends with a charge or a rush")

	# It pretends to go one way, then goes the other.
	await _put_ball_quietly(_hall(7.0, 0.0))
	sphere.put(Vector3.ZERO, 0)
	sphere._plan = [WardenSphere.Attack.CHARGE, WardenSphere.Attack.CHARGE]
	sphere._take_aim(Vector3.RIGHT * 7.0)
	sphere._is_feint = true
	await _wait_until(func() -> bool: return sphere.is_committed(), 100)
	await _put_ball_quietly(_hall(0.0, 7.0))
	ticks = 0
	while sphere.move != WardenSphere.Move.CHARGING and ticks < 300:
		ticks += 1
		await physics_frame
	_check(sphere._way.dot(Vector3.BACK) > 0.97 and ticks > 25 and ticks < 70, "a feint: it takes aim once more, at where the ball is now (%.1f s)" % (ticks / 60.0))
	sphere.put_away()
	_level.health = 100

	# Too gentle, then hard enough.
	var tickled: Array[int] = [0]
	_boss.tickled.connect(func() -> void: tickled[0] += 1)
	for speed: float in [3.7, 8.0]:
		await _wobble_at(Vector3.RIGHT, 0)
		await _put_ball_quietly(_hall(11.5, 0.0))
		_level.ball.linear_velocity = Vector3.RIGHT * speed
		await _wait(30)
		_check(_boss.hits == int(speed > 4.0) and tickled[0] == 1, "ramming it at %.0f m/s %s" % [speed, "sends it over" if speed > 4.0 else "does nothing"])
	_check(await _wait_until(func() -> bool: return sphere.move == WardenSphere.Move.RETURNING, 300), "it falls, and comes back up")
	await _wait_until(func() -> bool: return sphere.move == WardenSphere.Move.PROWLING, 300)
	_check(sphere.round_index == 1 and _flat(sphere.place) < 6.0 and _bot.falls == 0 and _level.damage_taken >= 0, "for the second round")
	await _wobble_at(Vector3.LEFT, 1)
	_check(_was_rolling_heard and _is_heard(sphere, WardenSphere.TEETER_SOUND), "it sounds different once it wobbles")
	await _wait(120)
	_check(_is_heard(sphere, WardenSphere.TEETER_SOUND), "for as long as it does")
	await _wait_until(func() -> bool: return not sphere.is_wobbling(), 600)
	_check(not sphere._sound.playing, "and not any longer")
	_check(_boss.hits == 1 and sphere._attack_index == 2, "without a hit it repeats its last charge")

	# When the time has run out.
	_level.tilt_controller.input_enabled = true
	_level._on_time_expired()
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(80)
	_check(_boss.phase == 3 and _boss.hits == 1 and sphere.move == WardenSphere.Move.RESTING and not _is_blocked(_hall(0.2, 18.0), _hall(0.2, 13.0)), "after a time over it waits, with its hits, and the gate is open")
	await _put_ball_quietly(_hall(0.0, 11.0))
	_check(await _wait_until(func() -> bool: return _has_begun(sphere), 400), "and it goes on")

	# The end of it.
	_level.tilt_controller.input_enabled = false
	await _put_ball_quietly(_hall(0.0, 9.0))
	_boss.hits = 2
	await _wobble_at(Vector3.RIGHT, 2)
	await _put_ball_quietly(_hall(10.4, 0.0))
	_level.ball.linear_velocity = Vector3.RIGHT * 8.0
	_check(await _until(Warden.State.DEFEATED, 400) and not sphere.visible and not _boss._body.visible, "the third time is the last")
	await _wait(80)
	_check(not _is_blocked(_hall(0.2, -13.0), _hall(0.2, -18.0)), "the way to the throne opens")
	_level.restart_stage(100)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_boss.state == Warden.State.DORMANT and _boss._body.visible and _boss._body.scale.x == 1.0 and _boss._body.sword.visible and not sphere.visible
			and _is_blocked(_hall(12.0, 0.0), _hall(17.0, 0.0)) and (_level.get_node("Stage/Rim8") as Node3D).visible, "starting over brings back the railing and the armor")
	await _close()


## Its round begins with a storm, a charge or a leap.
func _has_begun(sphere: WardenSphere) -> bool:
	return sphere.move in [WardenSphere.Move.STORMING, WardenSphere.Move.AIMING, WardenSphere.Move.LEAPING]


func _wobble_at(way: Vector3, which: int) -> void:
	var sphere: WardenSphere = _boss.get_sphere()
	await _put_ball_quietly(_hall(way.z * 8.0 - way.x * 4.0, 8.0))
	sphere.put(way * 6.0, which)
	sphere._way = way
	sphere._plan = SPHERE_PLANS[which]
	sphere._attack_index = sphere._plan.size() - 1
	sphere._enter(WardenSphere.Move.CHARGING)
	sphere._find_end()
	_was_rolling_heard = _is_heard(sphere, WardenSphere.ROLL_SOUND)
	await _wait_until(func() -> bool: return sphere.is_wobbling(), 300)
	# Or what it throws around would be in the way of what comes next.
	sphere.storm.stop()


func _is_heard(sphere: WardenSphere, sound: AudioStream) -> bool:
	return sphere._sound.playing and sphere._sound.stream == sound


## Its Sphere, in a rail or a gate.
func _touches_stage(sphere: WardenSphere) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = WardenSphere.RADIUS - 0.15
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, _boss.to_global(sphere.place))
	query.collision_mask = StagePiece.STAGE_LAYER
	query.exclude = [sphere._solid.get_rid()]
	return not _level.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## The scene that leads to the duel: whole, and skipped at any moment.
func _test_view() -> void:
	print("  -- the view while many small things fly around")
	await _open(true)
	_level.max_health = 1000
	_level.health = 1000
	var eye: Node3D = _level.camera_rig.get_node("TiltPivot/Camera3D")
	await _put_ball(_hall(0, 11))
	await _until(Warden.State.STALKING)
	await _wait(70)
	var low: float = eye.position.y
	# Where its rebirth would leave it.
	_boss._body.position = Vector3.ZERO
	_boss.phase = 2
	_boss._enter(Warden.State.REBORN)
	await _put_ball_quietly(_hall(0, 11))
	await _until(Warden.State.CASTING)
	await _wait(80)
	var high: float = eye.position.y
	_check(high > low + 2.5, "higher up while it calls the worlds (%.1f m, then %.1f m)" % [low, high])
	_boss._worlds.stop()
	_boss._enter(Warden.State.SPENT)
	await _wait(130)
	_check(absf(eye.position.y - low) < 0.3, "back down once it's out of breath (%.1f m)" % eye.position.y)
	await _close()

	await _open(true)
	await _start_duel(Vector2(0, 11))
	_level.max_health = 1000
	_level.health = 1000
	eye = _level.camera_rig.get_node("TiltPivot/Camera3D")
	var sphere: WardenSphere = _boss.get_sphere()
	sphere.put(Vector3.ZERO, 0)
	sphere._plan = [WardenSphere.Attack.STORM, WardenSphere.Attack.CHARGE]
	while sphere.move != WardenSphere.Move.STORMING:
		await physics_frame
	await _wait(80)
	_check(absf(eye.position.y - high) < 0.3, "and up during a storm (%.1f m)" % eye.position.y)
	sphere.storm.stop()
	sphere.put(Vector3(-6, 0, 0), 0)
	# Nothing flies around for as long as it does nothing.
	sphere.move = WardenSphere.Move.GONE
	sphere._is_last = true
	await _wait(130)
	_check(absf(eye.position.y - low) < 0.3, "down again once it's over (%.1f m)" % eye.position.y)
	await _close()


func _test_sealing() -> void:
	print("  -- the scene before the duel")
	for frames: int in [-1, 5, 110, 160, 240, 350, 460, 560]:
		await _open(false, true)
		(_level.get_node("WardenIntro") as WardenIntro)._has_played = true
		(_level.get_node("WardenRebirth") as WardenRebirth)._has_played = true
		var scene: WardenSealing = _level.get_node("WardenSealing")
		await _put_ball_quietly(_hall(0.0, 11.0))
		await _until(Warden.State.STALKING, 900)
		_boss._start_phase(2)
		_boss._body.position = Vector3.ZERO
		_boss.hits = 2
		_boss._enter(Warden.State.SPENT)
		_boss._take_heart_hit()
		_check(not _boss.is_beaten() and await _until(Warden.State.REBORN, 300) and _boss.phase == 3, "the second phase isn't the end")
		await _wait(5)
		_check(scene.is_playing and paused and _boss._body.sword.visible, "its last form is a scene")
		var power: CharacterPower = CharacterHandling.find_power(_level.ball)
		var broken: Array[int] = [0]
		if power != null:
			_check(power.is_cursed, "the ball is still cursed")
			power.curse_broken.connect(func() -> void: broken[0] += 1)
		if frames >= 0:
			await _wait(frames)
			scene.skip()
			await _wait(3)
		else:
			_check(await _wait_until(func() -> bool: return scene.dialogue.is_open, 900), "with a few words")
		_check(scene.dialogue.is_open and _boss._is_in_sphere and _boss.get_sphere().visible and not _boss._body.sword.visible and _boss._bar.visible
				and _boss._pips.value == Warden.ROUNDS and not _boss._fx.is_processing() and _boss.get_sphere()._shell.scale.x == 1.0, "after %d frames it's complete" % frames)
		_check(scene.dialogue.pages.size() == (3 if power == null else (5 if power is ChargePower else 4)), "and it tells about the power, if there is one")
		while scene.dialogue.is_open:
			scene.dialogue._on_button_pressed()
			await create_timer(0.05).timeout
		_check(await _wait_until(func() -> bool: return _has_begun(_boss.get_sphere()), 400) and not paused, "and the duel begins")
		_check(not (_level.get_node("Stage/Rim8") as Node3D).visible or frames >= 0, "without the railing")
		if power != null:
			_check(broken[0] == 1 and not power.is_cursed, "and without the curse")
		await _close()


## A few metres to the side of a leg that shines, then straight at it.
func _ram() -> void:
	var hits: int = _boss.hits
	var is_over := func() -> bool: return not _boss.is_open_to_attack()
	while not is_over.call():
		var leg: int = _choose_leg()
		var from: Vector3 = _run_up_place(leg)
		await _bot.follow(func() -> Vector3: return _way_around(from), func() -> bool:
			return is_over.call() or _flat(_level.ball.global_position - from) < 0.9)
		var time_left: Array[float] = [_boss.get_time_left()]
		var frames: Array[int] = [0]
		if OS.get_cmdline_user_args().has("log"):
			print("       runs up from %s to leg %d with %.1f s left; the Warden at %s, its sword toward %s" % [_boss.to_local(_level.ball.global_position), leg,
				_boss.get_time_left(), _boss.to_local(_boss.get_body_position()), _boss.to_local(_boss.get_strike_line()[1])])
		_bot.speed = 12.0
		await _bot.follow(func() -> Vector3:
				time_left[0] = _boss.get_time_left()
				return _level.ball.global_position + ((_boss.get_leg_position(leg) - _level.ball.global_position) * Vector3(1, 0, 1)).normalized() * 8.0,
			func() -> bool:
				frames[0] += 1
				return is_over.call() or frames[0] > 110)
		_bot.speed = 8.0
		if _boss.hits > hits and OS.get_cmdline_user_args().has("log"):
			print("       rammed with %.1f s to spare" % time_left[0])


## Onto the piece of armor, around the Warden if it's in the way.
func _bounce() -> void:
	var is_over := func() -> bool: return not _boss.is_heart_open()
	await _bot.follow(func() -> Vector3:
			var worlds: WardenWorlds = _boss.get_worlds()
			var here: Vector3 = _level.ball.global_position
			if worlds.get_piece().phase != WardenArmorPiece.Phase.LYING or worlds.get_piece().is_throwing():
				return here
			var to: Vector3 = worlds.get_piece().global_position
			return to + ((to - here) * Vector3(1, 0, 1)).normalized() * 1.5, is_over)


## Tries out every way it could tilt for the next moments, like a player who watches the
## gaps. Ten looks a second, and it only knows what can already be seen.
func _get_safe_place_from_worlds() -> Vector3:
	_look_in -= 1
	var ball: Vector3 = _level.ball.global_position
	if _look_in > 0:
		return ball + _boss.global_basis * _way_out * 20.0
	_look_in = _look_every
	var here: Vector3 = _boss.to_local(ball) * Vector3(1, 0, 1)
	var speed: Vector3 = (_boss.global_basis.inverse() * _level.ball.linear_velocity) * Vector3(1, 0, 1)
	var least: float = INF
	for i: int in 17:
		var way: Vector3 = Vector3.ZERO if i == 16 else Vector3.BACK.rotated(Vector3.UP, TAU * i / 16)
		var place: Vector3 = here
		var velocity: Vector3 = speed
		var cost: float = 0.0
		for step: int in 14:
			velocity = velocity.move_toward(way * 8.0, 0.62)
			place += velocity * 0.1
			var out: float = place.length()
			cost += maxf(0.45 - _get_distance_to_danger(place, (step + 1) * 0.1), 0.0) * (2.0 - step * 0.08)
			cost += maxf(out - (_boss.arena_radius - 1.8), 0.0) * 0.3
			if _boss.phase > 1:
				cost += maxf(4.6 - out, 0.0) * 0.4
			else:
				cost += maxf(4.0 - place.distance_to(_boss.to_local(_boss.get_body_position()) * Vector3(1, 0, 1)), 0.0) * 0.4
		cost += absf(place.length() - 8.5) * 0.03 + (0.0 if way == _way_out else 0.02)
		if cost < least:
			least = cost
			_way_out = way
	return ball + _boss.global_basis * _way_out * 20.0


func _get_distance_to_danger(place: Vector3, ahead: float) -> float:
	if _boss.phase == 1:
		var nearest: float = INF
		for wave: GolemWave in _boss.get_waves():
			nearest = minf(nearest, wave.get_distance_ahead(wave.to_local(_boss.to_global(place)) * Vector3(1, 0, 1), ahead, _level.ball.ball_radius * 0.5 + 0.2))
		# It starts to move a moment after it has seen the wind-up: standing still is the worst.
		var left: float = _boss.get_time_left() if _boss.state == Warden.State.WARNING else 0.0
		var is_aiming: bool = _boss.state == Warden.State.AIMING
		if is_aiming:
			left = _boss.get_time_left() + 0.5
		if (_boss.is_committed() or is_aiming) and _seen_for >= REACTION and ahead >= left - 0.1 and ahead <= left + 0.5:
			nearest = minf(nearest, _boss.get_distance_to_strike(_boss.to_global(place)))
		return nearest
	if _boss.phase < 3:
		return _boss.get_worlds().get_distance_to_danger(place, ahead)
	var sphere: WardenSphere = _boss.get_sphere()
	return minf(sphere.storm.get_distance(place, ahead), place.distance_to((sphere.place + sphere.velocity * ahead) * Vector3(1, 0, 1)) - 3.4)


func _choose_leg() -> int:
	var best: int = 0
	var nearest: float = INF
	for leg: int in 2:
		var distance: float = _flat(_run_up_place(leg) - _level.ball.global_position)
		if _boss.is_leg_weak(leg) and distance < nearest:
			nearest = distance
			best = leg
	return best


func _run_up_place(leg: int) -> Vector3:
	var middle: Vector3 = _boss.to_local(_boss.get_body_position())
	var out: Vector3 = _right() * (1.0 if leg == 1 else -1.0)
	var place: Vector3 = _boss.to_local(_boss.get_leg_position(leg)) + out * 4.6
	if _flat(place) > _boss.arena_radius - 1.2:
		place = place.limit_length(_boss.arena_radius - 1.2)
	return _boss.to_global(place + Vector3.UP * (0.8 - middle.y))


## Seen from the hall: from its left leg to its right one.
func _right() -> Vector3:
	return (_boss.to_local(_boss.get_strike_line()[1]) - _boss.to_local(_boss.get_strike_line()[0])).normalized().cross(Vector3.DOWN)


## Behind its back, if it or its sword is in the way.
func _way_around(to: Vector3) -> Vector3:
	var middle: Vector3 = _boss.get_body_position() * Vector3(1, 0, 1)
	var right: Vector3 = _boss.global_basis * _right()
	var here: Vector3 = _level.ball.global_position * Vector3(1, 0, 1) - middle
	var there: Vector3 = to * Vector3(1, 0, 1) - middle
	if here.dot(right) * there.dot(right) > 0.0 and absf(here.dot(right)) > 1.4:
		return to
	var back: Vector3 = right.cross(Vector3.DOWN)
	if back.dot(_boss.get_strike_line()[1] - middle) > 0.0:
		back = -back
	# First past its side, then behind it.
	if here.dot(back) < 2.0 and absf(here.dot(right)) > 1.2:
		return middle + back * 4.5 + right * signf(here.dot(right)) * 3.6
	return middle + back * 4.5 + right * signf(there.dot(right)) * 3.6


## Only its first phase, and what it costs.
func _test_first_fight() -> void:
	print("  -- the first phase")
	for from: Vector2 in [Vector2(0, 11), Vector2(-7, 7), Vector2(9, 2), Vector2(5, -9)]:
		await _open(true)
		await _put_ball(_hall(from.x, from.y))
		_level.max_health = 1000
		_level.health = 1000
		await _fight(1)
		_check(_boss.phase == 2, "bot wins from %s in %.0f s" % [from, _level.level_timer.elapsed_time])
		_check(_level.damage_taken <= 110, "with HP to spare: %d lost, %d blow(s)" % [_level.damage_taken, _strikes])
		await _close()


func _test_second_fight() -> void:
	print("  -- the second phase")
	# What comes is different each time, and so is the bot's luck: the average counts.
	var lost: int = 0
	for from: Vector2 in [Vector2(0, 11), Vector2(-7, 7), Vector2(9, 2), Vector2(5, -9)]:
		await _open(true)
		await _put_ball(_hall(from.x, from.y))
		await _until(Warden.State.WAITING)
		_boss._start_phase(2)
		_boss._body.position = Vector3.ZERO
		_boss._enter(Warden.State.REBORN)
		await _put_ball_quietly(_hall(from.x, from.y))
		var before: float = _level.level_timer.elapsed_time
		var damage: Array[String] = []
		var damage_before: int = _level.damage_taken
		_level.health = 1000
		_level.ball.was_hit.connect(func() -> void: damage.append("%s at %.1f s, %.1f m out, %s" % [
			WardenWorlds.Attack.find_key(_boss.get_worlds().attack), _boss.get_worlds()._time, _flat(_boss.to_local(_level.ball.global_position)), _name_danger()]))
		await _fight(2)
		_check(_boss.phase == 3, "bot wins from %s in %.0f s" % [from, _level.level_timer.elapsed_time - before])
		lost += _level.damage_taken - damage_before
		_check(_level.damage_taken - damage_before <= 80, "with HP to spare: %d lost %s" % [_level.damage_taken - damage_before, damage])
		await _close()
	_check(lost / 4.0 <= 60.0, "%.0f HP on average" % (lost / 4.0))


## Whatever is nearest.
func _name_danger() -> String:
	var worlds: WardenWorlds = _boss.get_worlds()
	var here: Vector3 = _boss.to_local(_level.ball.global_position) * Vector3(1, 0, 1)
	for i: int in worlds._icicles.size():
		if worlds._icicle_ages[i] >= 0.0 and worlds._icicles[i].has_landed and here.distance_to(worlds._icicles[i].position) < 1.7:
			return "icicle"
	for gear: WorldGear in worlds._gears:
		if gear.is_rolling and gear.get_distance(here) < 0.2 and absf((here - gear._middle).dot(gear._way) - gear._get_along()) < 3.2:
			return "gear"
	for plant: WorldPlant in worlds._plants:
		if plant.is_up and here.distance_to(plant.position * Vector3(1, 0, 1)) < 2.0 and absf(plant._time - plant.open_time - plant.warning_time) < 0.1:
			return "plant"
	return "fire" if worlds.has_fire() and worlds._jets.any(func(jet: FireJet) -> bool: return jet._cooldown_left > 0.65) else "shot"


func _test_worlds() -> void:
	print("  -- the second phase's rules")
	await _open(false, true)
	(_level.get_node("WardenIntro") as WardenIntro)._has_played = true
	var words: DialogueBox = (_level.get_node("WardenRebirth") as WardenRebirth).dialogue
	(_level.get_node("Stage/CheckpointA") as Checkpoint).is_locked = false
	await _put_ball(_at("CheckpointA", 0.0) + Vector3.UP * 0.8)
	await _wait(4)
	await _put_ball(_hall(0.0, 11.0))
	await _until(Warden.State.STALKING)
	_boss.hits = 2
	_boss._attack_index = 2
	_boss._enter(Warden.State.STUCK)
	_boss._take_hit(1, Vector3.RIGHT)
	_check(not _boss.is_beaten() and _boss.is_ball_shut_in(), "the third ram isn't the end")
	var rebirth: WardenRebirth = _level.get_node("WardenRebirth")
	_check(await _until(Warden.State.REBORN, 300) and _boss.phase == 2 and _boss.hits == 0, "it sinks to its knee")
	await _wait(5)
	_check(rebirth.is_playing and paused and _boss._body._breastplate.visible, "its rebirth is a scene")
	var ball_before: Vector3 = _level.ball.global_position
	var highest: Array[float] = [0.0]
	_check(await _wait_until(func() -> bool:
		highest[0] = maxf(highest[0], _boss._body.position.y)
		return words.is_open, 600) and paused, "with a few words")
	_check(highest[0] > 3.0 and _boss._body.position.y == 0.0 and _boss._body.reborn == 1.0 and not _boss._body._breastplate.visible, "it has risen, burst out of its armor and come down")
	_check(_level.ball.global_position.distance_to(ball_before) < 0.1 and _boss._pips.value == Warden.ROUNDS, "the ball has waited, and its bar is full")
	while words.is_open:
		words._on_button_pressed()
		await create_timer(0.05).timeout
	_check(await _until(Warden.State.CASTING, 200) and not paused, "then it calls the first world")

	# Nowhere to hide, close to it or at the rail.
	_level.tilt_controller.input_enabled = false
	var worlds: WardenWorlds = _boss.get_worlds()
	var missed: PackedStringArray = []
	for at: Vector2 in [Vector2(0, 3.0), Vector2(6, 3), Vector2(-9, -9), Vector2(13.6, 0), Vector2(0, -13.6)]:
		for hits: int in 3:
			_boss._body.position = Vector3.ZERO
			await _put_ball_quietly(_hall(at.x, at.y))
			_level.health = 1000
			_level.max_health = 1000
			_boss.hits = hits
			var before: int = _level.damage_taken
			_boss._enter(Warden.State.CASTING)
			await _wait_until(func() -> bool: return _level.damage_taken > before or _boss.state != Warden.State.CASTING, 700)
			if _level.damage_taken == before:
				missed.append("%s, round %d" % [at, hits + 1])
	_check(missed.is_empty(), "a ball that stays is hit everywhere %s" % [missed])
	var is_repeated: bool = false
	for which: int in 3:
		for _i in 8:
			var plan: Array = worlds._plan
			worlds.start(which as WardenWorlds.Attack, _level.ball, Vector3.ZERO, _boss._body.sword, Vector3.ZERO)
			is_repeated = is_repeated or worlds._plan == plan
	worlds.stop()
	_check(not is_repeated, "the worlds never come the same way twice in a row")
	_level.max_health = 100
	_level.health = 100

	# Plants come out of the floor bit by bit, spit and go back.
	_boss._enter(Warden.State.SPENT)
	worlds.stop()
	await _put_ball_quietly(_hall(0.0, 11.0))
	worlds.is_running = true
	worlds._plan = []
	var plant: WorldPlant = worlds._plants[0]
	plant.has_seed = true
	plant.sprout(Vector3(8.0, 0.0, 0.0))
	var steepest: float = 0.0
	var grown: float = 0.0
	var seeds: int = 0
	while plant.is_up:
		await physics_frame
		worlds.is_running = true
		steepest = maxf(steepest, absf(plant._plant.growth - grown) if plant.is_up else 0.0)
		grown = plant._plant.growth
		seeds = maxi(seeds, worlds._shots._shots.filter(func(shot: WardenShots.Shot) -> bool: return shot.kind == WardenShots.Kind.SEED).size())
	_check(steepest < 0.05 and grown < 0.05, "a plant grows and shrinks without a jump (%.3f)" % steepest)
	_check(seeds == 1, "and spits one seed")
	worlds.stop()

	# Two cogwheels whose tracks cross at the ball, but never at the same time.
	var nearest: float = INF
	for i: int in 10:
		var at: Vector2 = [Vector2(0, 11), Vector2(6, 3), Vector2(-9, 9), Vector2(3, 1), Vector2(0, -13.5)][i % 5]
		await _put_ball_quietly(_hall(at.x, at.y))
		_level.health = 100
		worlds._send(WardenWorlds.Stream.GEAR_CROSS, i / 5)
		for _i in 200:
			await physics_frame
			var wheels: Array = worlds._gears.filter(func(gear: WorldGear) -> bool: return gear.is_rolling and gear._get_along() > -gear._half_length)
			if wheels.size() == 2:
				nearest = minf(nearest, (wheels[0]._wheel.global_position as Vector3).distance_to(wheels[1]._wheel.global_position))
		worlds.stop()
	_level.health = 100
	_check(nearest > WorldGear.RADIUS * 2.0, "two cogwheels that cross never roll through each other (%.1f m)" % nearest)

	# At the rail, one icicle is one hit.
	await _put_ball_quietly(_hall(13.8, 0.0))
	worlds.stop()
	_boss._enter(Warden.State.SPENT)
	await _wait(2)
	worlds._send_icicle(0)
	var damage_before: int = _level.damage_taken
	await _wait(110)
	_check(_level.damage_taken - damage_before == _level.bumper_damage, "an icicle hits just once, even at the rail (%d HP)" % (_level.damage_taken - damage_before))

	# Small ones hurt less, and only one at a time.
	await _put_ball_quietly(_hall(9.0, 0.0))
	worlds.stop()
	worlds._mercy_left = 0.0
	var ball_at: Vector3 = _boss.to_local(_level.ball.global_position) * Vector3(1, 0, 1)
	for i: int in 3:
		worlds._shots.shoot(WardenShots.Kind.COG, ball_at + Vector3.RIGHT * (3.0 + i), Vector3.LEFT * 5.0)
	damage_before = _level.damage_taken
	await _wait(60)
	_check(_level.damage_taken - damage_before == _level.bumper_damage, "three small ones in a row are one hit (%d HP)" % (_level.damage_taken - damage_before))

	# The piece of armor, from wherever the ball touches it.
	var flown: PackedStringArray = []
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		_boss.hits = 0
		await _put_ball_quietly(_hall(side.x * 9.0, side.z * 9.0))
		_boss._enter(Warden.State.SPENT)
		await _wait(60)
		var place: Vector3 = worlds.get_piece().global_position
		await _put_ball_quietly(place + side * 2.6 + Vector3.UP * 0.1)
		_level.ball.linear_velocity = -side * 6.0
		if not await _wait_until(func() -> bool: return _boss.hits == 1, 150):
			flown.append(str(side))
		await _wait(90)
		if _flat(_boss.to_local(_level.ball.global_position)) > _boss.arena_radius or _level.state != Level.State.PLAYING:
			flown.append("%s out of the hall" % side)
	_check(flown.is_empty(), "the piece of armor throws it into the light, and it lands in the hall %s" % [flown])

	# Without a hit its round starts over.
	_boss.hits = 1
	# Behind it: its sword is only solid once the ball is out of the way.
	await _put_ball_quietly(_boss.to_global(_boss._get_front() * -9.0 + Vector3.UP * 0.8))
	_boss._enter(Warden.State.SPENT)
	await _wait(60)
	_check(not _boss._blade.disabled, "the sword it leans on is solid")
	_check(await _until(Warden.State.CASTING, 900) and _boss.hits == 1 and worlds.attack == _boss._calls[1] and worlds.get_piece().phase == WardenArmorPiece.Phase.AWAY, "without a hit, it calls the same world again")

	# When the time has run out.
	await _wait(30)
	_level._on_time_expired()
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(80)
	_check(_boss.phase == 2 and _boss.hits == 1 and _boss.state == Warden.State.WAITING and not worlds.is_running and not worlds._wheel.visible and worlds._shots.get_count() == 0, "after a time over it waits, with its hits, and its worlds are gone")
	_check(not _is_blocked(_hall(0.2, 18.0), _hall(0.2, 13.0)), "the gate is open")
	await _put_ball_quietly(_hall(0.0, 11.0))
	_check(await _until(Warden.State.CASTING, 400) and not words.is_open, "and goes on, without the words")

	# The last HP.
	_level.game_over_menu = null
	_level.game_over_delay = 0.3
	_level.health = 5
	_check(await _wait_until(func() -> bool: return _level.state == Level.State.GAME_OVER, 1200), "the last HP are gone")
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_boss.phase == 1 and _boss.hits == 0 and _boss.state == Warden.State.DORMANT and not worlds.is_running, "the next try starts with the first phase")
	_level.restart_stage(100)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_boss.state == Warden.State.DORMANT and _boss.phase == 1 and _boss._body._breastplate.visible and _boss._body.reborn == 0.0 and not _boss._greaves.has(false), "starting the stage over brings back its armor")
	await _close()


func _test_rules() -> void:
	print("  -- the fight's rules")
	await _open(false)
	var music: GameMusic = root.get_node("MusicAudio")
	_check(_boss.state == Warden.State.DORMANT and not (_boss.get_node("BossBar") as CanvasLayer).visible, "it sits on its throne")
	_check(not _is_blocked(_hall(0.0, 18.0), _hall(0.0, 11.0)), "the way in is open")
	_check(_is_blocked(_hall(0.0, -13.0), _hall(0.4, -18.0)) and _is_blocked(_hall(0.0, -13.0), _hall(-0.4, -18.0)), "the way to the throne is closed")
	(_level.get_node("Stage/CheckpointA") as Checkpoint).is_locked = false
	await _put_ball(_at("CheckpointA", 0.0) + Vector3.UP * 0.8)
	await _wait(4)
	_check(_level.has_reached_checkpoint(), "a checkpoint before the fight")
	await _put_ball(_hall(0.0, 11.0))
	await _wait(40)
	_check(_boss.state != Warden.State.DORMANT and _is_blocked(_hall(0.2, 18.0), _hall(0.2, 13.0)), "the gate closes behind the ball")
	_check(music.current_track == GameMusic.Track.DANGER, "with the danger music")
	_check(music._replacement == _boss.music, "or the Warden's own, if it has one")

	# A ball that just stays there.
	_level.tilt_controller.input_enabled = false
	_plan([Warden.Attack.STUCK_CHOP])
	_check(await _until(Warden.State.WARNING) and _boss.get_distance_to_strike(_level.ball.global_position) < 0.0, "it warns, aiming at the ball")
	await _until(Warden.State.STUCK)
	await _wait(3)
	_check(_strikes == 1 and _level.damage_taken == _level.fire_damage, "a ball that stays loses %d HP" % _level.damage_taken)
	await _wait(70)
	_check(_flat(_boss.to_local(_level.ball.global_position)) < _boss.arena_radius and _strikes == 1, "once, and is still in the hall")
	_check(_boss.is_leg_weak(0) and _boss.is_leg_weak(1), "both legs shine")

	# Too gentle, then hard enough.
	var tickled: Array[int] = [0]
	_boss.tickled.connect(func() -> void: tickled[0] += 1)
	await _roll_at_leg(0, 3.4)
	_check(_boss.hits == 0 and tickled[0] == 1, "a gentle touch doesn't hurt it")
	await _roll_at_leg(0, 9.0)
	_check(_boss.hits == 1 and _boss.state == Warden.State.HURT and not _boss._greaves[0], "ramming it does, and the greave is gone")
	await _wait(60)
	_check(_flat(_boss.to_local(_level.ball.global_position)) < _boss.arena_radius and _level.state == Level.State.PLAYING, "the ball bounces off, into the hall")

	# The thrust: back first, then across the hall, through the ball or past it.
	for aside: float in [0.0, 3.0, 5.0]:
		var is_aside: bool = aside > 4.5
		_boss._stop_waves()
		await _put_ball_quietly(_boss.get_body_position() + Vector3(0.0, 0.8, 7.0))
		_level.health = 100
		_plan([Warden.Attack.THRUST, Warden.Attack.STUCK_CHOP])
		_boss._enter(Warden.State.STALKING)
		await _until(Warden.State.AIMING)
		var start: Vector3 = _boss.get_body_position()
		await _until(Warden.State.WARNING)
		_check(_boss._body.position.y > 0.5, "it's in the air when it commits")
		_strikes = 0
		var from: Vector3 = _boss.to_global(_boss._get_strike_start())
		var front: Vector3 = (_boss.get_strike_line()[1] - _boss.get_strike_line()[0]).normalized()
		await _put_ball_quietly(from + front * 9.0 + front.cross(Vector3.UP) * aside + Vector3.UP * 0.8)
		await _until(Warden.State.STRIKING)
		_check(_flat(_boss.get_body_position() - start) > 2.0, "it has hopped back first")
		_check(_boss._body.position.y < 0.1, "and is off as soon as it's down")
		_check(_boss._body.aura.strength == 1.0, "with all of its aura")
		from = _boss.get_body_position()
		await _until(Warden.State.STUCK)
		_check(_boss.get_waves().is_empty(), "without a shockwave")
		_check(_flat(_boss.get_body_position() - from) > 7.0, "then it darts across the hall (%.1f m)" % _flat(_boss.get_body_position() - from))
		_check(_strikes == int(not is_aside), "(%.1f m aside) and %s" % [(_level.ball.global_position - from).dot(front.cross(Vector3.UP)), ("leaves a ball alone that isn't in its aura" if is_aside else "hits a ball %.1f m from its line, once" % aside)])
		await _wait(40)
		_check(not _boss._body.aura.visible, "its aura goes out")
		_check(_flat(_boss.to_local(_level.ball.global_position)) < _boss.arena_radius and _level.state == Level.State.PLAYING and _boss._are_legs_solid, "which stays in the hall, and its legs are solid again")

	# The shockwave: over a ball in its way, but not over one in a gap.
	for is_in_gap: bool in [false, true]:
		_boss._stop_waves()
		_boss._enter(Warden.State.WAITING)
		_boss._body.position = Vector3(0.0, 0.0, -4.0)
		await _put_ball_quietly(_hall(0.0, 8.0))
		_boss._mercy_left = 0.0
		_boss._send_wave(Vector3.ZERO)
		var wave: GolemWave = _boss.get_waves()[0]
		if is_in_gap:
			await _put_ball_quietly(_boss.to_global(Basis(Vector3.UP, wave._gaps.x) * Vector3.BACK * 8.0 + Vector3.UP * 0.75))
		_level.health = 100
		_level.ball.linear_velocity = Vector3.ZERO
		await _wait_until(func() -> bool: return wave.has_passed(wave.to_local(_level.ball.global_position)), 300)
		_check(_level.health == 100 - (0 if is_in_gap else _level.bumper_damage), "a shockwave %s" % ("leaves a ball in its gap alone" if is_in_gap else "costs a few HP"))

	# Only the other leg counts now.
	_boss._stop_waves()
	_plan([Warden.Attack.STUCK_CHOP])
	_boss._enter(Warden.State.STALKING)
	await _until(Warden.State.WARNING)
	await _put_ball_quietly(_boss.get_body_position() + (_boss.get_body_position() - _boss.get_strike_line()[1]).normalized() * 5.0 + Vector3.UP * 0.8)
	await _until(Warden.State.STUCK)
	await _wait(10)
	_check(_boss.is_open_to_attack() and not _boss.is_leg_weak(0) and _boss.is_leg_weak(1), "then only the leg with a greave shines")
	_check(not _boss._blade.disabled, "the sword is solid while it's stuck")
	await _roll_at_leg(0, 9.0)
	_check(_boss.hits == 1, "ramming the bare leg does nothing")
	await _roll_at_leg(1, 9.0)
	_check(_boss.hits == 2 and not _boss._greaves.has(true), "ramming the other one does")

	# If nobody rams it, its round starts over.
	_level.health = 1000
	_check(_boss._order.size() in [3, 4] and _boss._order.find(Warden.Attack.STUCK_CHOP) == _boss._order.size() - 1, "last round: two or three blows before the one that gets stuck")
	await _wait_until(func() -> bool: return _boss.is_open_to_attack(), 1500)
	_check(_boss.is_leg_weak(0) and _boss.is_leg_weak(1), "without greaves, both legs shine")
	_check(await _wait_until(func() -> bool: return _boss._attack_index == 0, 900) and _boss.hits == 2, "without a hit, its round starts over")
	_level.health = 100

	# When the time has run out it goes on afterwards.
	_level.tilt_controller.input_enabled = true
	_level._on_time_expired()
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	_check(_flat(_level.ball.global_position - _at("CheckpointA", 0.0)) < 1.0 and _boss.hits == 2, "and is back in front of the hall, its hits still count")
	await _wait(80)
	_check(not _is_blocked(_hall(0.2, 18.0), _hall(0.2, 13.0)) and _boss.state == Warden.State.WAITING, "the gate is open, the Warden waits")
	await _put_ball_quietly(_hall(0.0, 11.0))
	_check(await _until(Warden.State.AIMING, 400) and music.current_track == GameMusic.Track.DANGER, "and it goes on, with its music")

	await _beat()
	_check(music.current_track == GameMusic.Track.STAGE, "beaten: the usual music")
	await _wait(80)
	_check(not _is_blocked(_hall(0.2, -13.0), _hall(0.2, -18.0)) and _is_blocked(_hall(0.2, 18.0), _hall(0.2, 13.0)), "the way to the throne opens, not the way back")
	_check(_boss._scraps.is_empty(), "no scraps are left floating")
	_level.restart_stage(100)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_boss.state == Warden.State.DORMANT and _boss.hits == 0 and not _boss._greaves.has(false)
		and _is_blocked(_hall(0.2, -13.0), _hall(0.2, -18.0)) and not _is_blocked(_hall(0.0, 18.0), _hall(0.0, 11.0)), "starting over brings it all back")
	await _close()


## Instead of the blows it has thought of.
func _plan(blows: Array) -> void:
	_boss._order.assign(blows)
	_boss._hops_left = 0
	_boss._attack_index = 0


## From the side, as if it had taken a run-up.
func _roll_at_leg(leg: int, speed: float) -> void:
	var place: Vector3 = _boss.get_leg_position(leg)
	var out: Vector3 = _boss.global_basis * _right() * (1.0 if leg == 1 else -1.0)
	await _put_ball_quietly(place + out * 2.6 + Vector3.UP * 0.75)
	_level.ball.linear_velocity = -out * speed
	await _wait(50 if speed < 4.0 else 20)


## Wherever the ball waits, every attack gets there.
## Through the opening scene and a whole fight.
func _test_armor() -> void:
	print("  -- the sword and the armor")
	await _open(false, true)
	(_level.get_node("WardenIntro") as WardenIntro).dialogue = null
	(_level.get_node("WardenRebirth") as WardenRebirth).dialogue = null
	(_level.get_node("WardenSealing") as WardenSealing).dialogue = null
	_level.max_health = 1000
	_level.health = 1000
	var clipping := Clipping.new(_boss.get_node("Body"), [_level.get_node("Stage/Throne")])
	var worst: Dictionary[String, Dictionary] = {}
	var plates: Dictionary[String, Dictionary] = {}
	var arm: Array[Dictionary] = [{"depth": -INF, "in": "", "at": ""}]
	var cape: Array[Dictionary] = [{"depth": -INF, "in": "", "at": ""}]
	var slid: Array[float] = [0.0]
	var last: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var was_down: Array[bool] = [false, false]
	var frames: Array[int] = [0]
	# How far the edge is from going first, and whether each cut leaves a trail.
	var askew: Array[float] = [0.0]
	var trails: Array[int] = [0, 0]
	var look := func() -> void:
		frames[0] += 1
		var is_trail_drawn: bool = _boss._body.trail.mesh.get_surface_count() > 0
		if _boss.state == Warden.State.STRIKING and _boss._time > 0.08:
			trails[0] += 1 if is_trail_drawn else 0
			trails[1] += 0 if is_trail_drawn else 1
			var flat: Vector3 = _boss._body.sword.global_basis.x.normalized()
			var side: Vector3 = _boss._get_front().cross(Vector3.UP)
			askew[0] = maxf(askew[0], rad_to_deg(acos(minf(absf(flat.dot(side)), 1.0))))
		elif _boss.state != Warden.State.STRIKING and _boss._time > 0.3:
			trails[1] += 1 if is_trail_drawn else 0
		for side: int in 2:
			var foot: Vector3 = _boss.get_leg_position(side)
			var is_down: bool = _boss._step_shares[side] < 0.0 and not _boss.are_feet_loose()
			if is_down and was_down[side]:
				slid[0] = maxf(slid[0], foot.distance_to(last[side]))
			last[side] = foot
			was_down[side] = is_down
		if frames[0] % 3 != 0 or not _boss._body.sword.visible:
			if not _boss._body.sword.visible:
				worst.get_or_add("DUEL", {"depth": 0.0, "in": "nothing", "at": "no sword"})
			return
		var found: Dictionary = clipping.measure()
		var key: String = Warden.State.find_key(_boss.state)
		var cloth: Dictionary = clipping.measure_cape()
		if cloth["depth"] > cape[0]["depth"]:
			cape[0] = cloth
			cloth["at"] = "%s %.2f s" % [key, _boss._time]
		var arms: Dictionary = clipping.measure_arms()
		if arms["depth"] > arm[0]["depth"]:
			arm[0] = arms
			arms["at"] = "%s %.2f s" % [key, _boss._time]
		for limbs: String in ["legs", "arms"]:
			var body: WardenBody = _boss._body
			var hung: Dictionary = clipping.measure_plates(body._thighs if limbs == "legs" else body._upper_arms + body._forearms)
			var name: String = "%s: the plates in its %s" % [key.to_lower(), limbs]
			if not plates.has(name) or hung["depth"] > plates[name]["depth"]:
				plates[name] = hung
		if not worst.has(key) or found["depth"] > worst[key]["depth"]:
			worst[key] = found
			found["at"] = "%.2f s %s" % [_boss._time, Warden.Attack.find_key(_boss.get_attack())]
	physics_frame.connect(look)
	await _put_ball_quietly(_hall(0.0, 11.0))
	await _until(Warden.State.WAITING, 600)
	await _fight()
	await _wait(60)
	physics_frame.disconnect(look)
	_check(_boss.state == Warden.State.DEFEATED and worst.has("CASTING") and worst.has("SPENT") and worst.has("DUEL"), "through all three phases (phase %d, hits %d, %s, level %s, ball at %s)" % [_boss.phase, _boss.hits, Warden.State.find_key(_boss.state), Level.State.find_key(_level.state), _boss.to_local(_level.ball.global_position)])
	for key: String in worst:
		_check(worst[key]["depth"] < 0.15, "%s: the sword is at most %.2f m inside it (%s, %s)" % [key.to_lower(), maxf(worst[key]["depth"], 0.0), worst[key]["in"], worst[key]["at"]])
	_check(arm[0]["depth"] < 0.17, "its arms are at most %.2f m inside its head (%s, %s)" % [maxf(arm[0]["depth"], 0.0), arm[0]["in"], arm[0]["at"]])
	_check(cape[0]["depth"] < 0.3, "its cape is at most %.2f m inside it (%s, %s)" % [maxf(cape[0]["depth"], 0.0), cape[0]["in"], cape[0]["at"]])
	for name: String in plates:
		# When it's hit, its arms fly up past them in an instant.
		var is_flinching: bool = name.contains("arms") and (name.begins_with("hurt") or name.begins_with("falling"))
		_check(plates[name]["depth"] < (0.55 if is_flinching else 0.27), "%s, at most %.2f m (%s)" % [name, maxf(plates[name]["depth"], 0.0), plates[name]["in"]])
	_check(askew[0] < 25.0, "the edge of the sword goes first in every blow (%.0f degrees off)" % askew[0])
	_check(trails[0] > 20 and trails[1] == 0, "every blow leaves a trail, and nothing else does (%d, %d)" % [trails[0], trails[1]])
	_check(slid[0] < 0.02, "a foot on the floor stays where it is (%.3f m)" % slid[0])
	await _close()


## Somebody who sees what's coming only three times a second, and corrects as late.
func _test_slow_player() -> void:
	_look_every = 20
	await _test_second_fight()
	_look_every = 6


## Its rebirth, skipped at any moment.
func _test_skip() -> void:
	print("  -- skipping its rebirth")
	for frames: int in [5, 150, 300, 330]:
		await _open(false, true)
		(_level.get_node("WardenIntro") as WardenIntro)._has_played = true
		var rebirth: WardenRebirth = _level.get_node("WardenRebirth")
		await _put_ball_quietly(_hall(0.0, 11.0))
		await _until(Warden.State.STALKING, 900)
		_boss.hits = 2
		_boss._attack_index = 2
		_boss._enter(Warden.State.STUCK)
		_boss._take_hit(1, Vector3.RIGHT)
		await _until(Warden.State.REBORN, 300)
		await _wait(frames)
		rebirth.skip()
		await _wait(3)
		_check(rebirth.dialogue.is_open and _boss._body.reborn == 1.0 and not _boss._body._breastplate.visible and _boss._body.position.y == 0.0
				and _boss._bar.visible and _boss._pips.value == Warden.ROUNDS and not _boss._fx.is_processing(), "after %d frames it's complete at once" % frames)
		while rebirth.dialogue.is_open:
			rebirth.dialogue._on_button_pressed()
			await create_timer(0.05).timeout
		_check(await _until(Warden.State.CASTING, 300) and not paused, "and the fight goes on")
		await _close()


func _test_walls() -> void:
	print("  -- along the rails")
	await _open(false)
	await _put_ball(_hall(0.0, 11.0))
	await _until(Warden.State.STALKING)
	_level.tilt_controller.input_enabled = false
	var missed: PackedStringArray = []
	var too_late: PackedStringArray = []
	for degrees: float in [0.0, 45.0, 90.0, 135.0, 180.0, -60.0, -120.0]:
		var place := Vector2.from_angle(deg_to_rad(degrees)) * 14.0
		for hits: int in 3:
			_boss._let_go_of_floor()
			_boss._body.position = Warden.LANDING
			await _put_ball_quietly(_hall(place.x, place.y))
			_level.health = 1000
			_boss.hits = hits
			_plan([[Warden.Attack.STUCK_CHOP], [Warden.Attack.THRUST], [Warden.Attack.CHOP]][hits])
			_boss._enter(Warden.State.STALKING)
			_strikes = 0
			await _wait_until(func() -> bool: return _boss.state == Warden.State.STUCK, 900)
			await _wait(2)
			if _strikes == 0:
				missed.append("%.0f degrees, round %d" % [degrees, hits + 1])
			if hits > 0:
				continue
			_level.tilt_controller.input_enabled = true
			await _ram()
			_bot.release()
			_level.tilt_controller.input_enabled = false
			if _boss.hits == 0:
				too_late.append("%.0f degrees" % degrees)
			_boss._greaves = [true, true]
	_check(missed.is_empty(), "nowhere to hide %s" % [missed])
	_check(too_late.is_empty(), "and its legs can be rammed there %s" % [too_late])
	await _close()


func _test_lost_fight() -> void:
	print("  -- losing the fight")
	for phase: int in [1, 2, 3]:
		await _open(false)
		_level.game_over_menu = null
		_level.game_over_delay = 0.3
		(_level.get_node("Stage/CheckpointA") as Checkpoint).is_locked = false
		await _put_ball(_at("CheckpointA", 0.0) + Vector3.UP * 0.8)
		await _wait(4)
		if phase == 3:
			await _start_duel(Vector2(0.0, 11.0))
		else:
			await _put_ball(_hall(0.0, 11.0))
			await _until(Warden.State.STALKING)
			if phase == 2:
				_boss._start_phase(2)
				_boss._body.position = Vector3.ZERO
				_boss._enter(Warden.State.WAITING)
		_boss.hits = 1
		_boss._greaves[0] = false
		_level.health = 10 if phase < 3 else 90
		_level.tilt_controller.input_enabled = false
		if phase == 3:
			# Over the edge.
			await _put_ball_quietly(_hall(13.0, 0.0))
			_level.ball.linear_velocity = Vector3.RIGHT * 14.0
			_check(await _wait_until(func() -> bool: return _level.state == Level.State.FALLEN, 120) and _level.health == 0, "a fall costs all HP")
		_check(await _wait_until(func() -> bool: return _level.state == Level.State.GAME_OVER, 1800), "phase %d: the last HP are gone" % phase)
		await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
		await _wait(5)
		_check(_flat(_level.ball.global_position - _level.spawn_point.global_position) < 1.0 and not _level.has_reached_checkpoint() and _level.health == _level.max_health
				and _level.get_coins_left() == _level.get_coins_total() and _level.level_timer.elapsed_time < 1.0, "a retry starts the stage over, with full health")
		_check(_boss.state == Warden.State.DORMANT and _boss.phase == 1 and _boss.hits == 0 and not _boss._greaves.has(false) and not _boss._is_in_sphere
				and not _boss.get_sphere().visible and _boss._body.scale.x == 1.0 and _boss._body.sword.visible, "the next try is a new fight")
		_check(_is_blocked(_hall(12.0, 0.0), _hall(17.0, 0.0)), "with a railing")
		await _put_ball(_hall(0.0, 11.0))
		_check(await _until(Warden.State.STALKING) and _boss.phase == 1 and _boss.is_ball_shut_in() and not paused, "and it goes on right away")
		var power: CharacterPower = CharacterHandling.find_power(_level.ball)
		_check(power == null or power.is_cursed, "with its curse")
		await _close()

	# Only in its hall, and only until it's beaten.
	await _open(false)
	(_level.get_node("Stage/CheckpointA") as Checkpoint).is_locked = false
	await _put_ball(_at("CheckpointA", 0.0) + Vector3.UP * 0.8)
	await _wait(4)
	_level.health = 90
	await _put_ball(_at("CheckpointA", 0.0) + Vector3(12.0, 1.0, 0.0))
	_check(await _wait_until(func() -> bool: return _level.state == Level.State.FALLEN, 600) and _level.health == 90 - _level.fall_damage, "a fall before the hall costs as much as ever")
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _start_duel(Vector2(0.0, 5.0))
	await _beat()
	_level.health = 90
	await _put_ball_quietly(_hall(17.0, 0.0))
	_check(await _wait_until(func() -> bool: return _level.state == Level.State.FALLEN, 600) and _level.health == 90 - _level.fall_damage, "and so does one once it's beaten")
	await _close()


## Run it with a character that has a power.
## Dashing into its Sphere at the edge must not take the ball over it as well.
func _test_dash(power: CharacterPower) -> void:
	_level.tilt_controller.input_enabled = false
	var wrong: PackedStringArray = []
	for degrees: int in [90, 50, 130, 270]:
		for from: float in [6.0, 7.0, 9.5]:
			for aside: float in [0.0, 1.0]:
				_boss.hits = 0
				var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(degrees))
				await _wobble_at(way, 0)
				var start: Vector3 = way * from + way.cross(Vector3.UP) * aside
				await _put_ball_quietly(_hall(start.x, start.z))
				power.reset()
				await _wait(3)
				power._use()
				# Aimed well.
				_level.ball.linear_velocity = way * _level.ball.linear_velocity.length()
				await _wait(90)
				var is_off: bool = _boss.to_local(_level.ball.global_position).y < 0.0
				if _boss.hits != 1 or _bot.falls > 0 or is_off:
					wrong.append("%d degrees, from %.1f m, %.1f aside: %d hit(s), %d fall(s), at %s" % [degrees, from, aside, _boss.hits, _bot.falls, _boss.to_local(_level.ball.global_position)])
				if _bot.falls > 0 or is_off:
					await _wait_until(func() -> bool: return _bot.falls > 0, 300)
					_bot.falls = 0
					_level.health = _level.max_health
					await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
					_level.tilt_controller.input_enabled = false
	_check(wrong.is_empty(), "a dash sends its Sphere over, but not the ball %s" % [wrong])


## Bolt's dash against the Warden's. Everything else works without it.
func _test_clash() -> void:
	print("  -- a dash against its dash")
	(root.get_node(^"GameProgress") as PlayerProgress).selected_character = "bolt"
	await _open(false)
	await _start_duel(Vector2(0.0, 11.0))
	_level.tilt_controller.input_enabled = false
	var sphere: WardenSphere = _boss.get_sphere()
	var dash := CharacterHandling.find_power(_level.ball) as ChargePower
	sphere.feint_chances = [0.0, 0.0, 0.0]

	# From when to when it has to start, seen from the moment the Warden does.
	var works: PackedStringArray = []
	for frames: int in range(-36, 25, 4):
		if await _meet(sphere, dash, 90.0, 12.0, 0.0, frames):
			works.append("%+.2f" % (frames / 60.0))
	_check(works.size() >= 5 and works.size() <= 10, "it has to be timed, but not to the instant (works at %s s)" % [works])

	var wrong: PackedStringArray = []
	for degrees: float in [90.0, 45.0, 135.0, 270.0, 0.0, 180.0]:
		for off: float in [0.0, 30.0, -45.0]:
			for apart: float in [9.0, 15.0]:
				var health: int = _level.max_health
				var is_stunned: bool = await _meet(sphere, dash, degrees, apart, off, 0 if apart < 12.0 else 2)
				if is_stunned and not (sphere.storm.get_count() == 0 and _level.health == health and not dash.is_active):
					wrong.append("%.0f degrees, %.0f m, %.0f off: %d shots, harm %d, dashing %s" % [degrees, apart, off, sphere.storm.get_count(), health - _level.health, dash.is_active])
				if not is_stunned and off == 0.0:
					wrong.append("%.0f degrees, %.0f m, %.0f off: no clash" % [degrees, apart, off])
				# Nobody steers.
				await _wait(180)
				if _bot.falls > 0 or _boss.to_local(_level.ball.global_position).y < 0.0 or sphere.move == WardenSphere.Move.TIPPING:
					wrong.append("%.0f degrees, %.0f m, %.0f off: somebody fell" % [degrees, apart, off])
	_check(wrong.is_empty(), "then both are thrown back, and neither over the edge %s" % [wrong])

	_check(not await _meet(sphere, dash, 90.0, 12.0, 100.0, 2), "not by dashing across its way")
	_check(not await _meet(sphere, dash, 90.0, 12.0, 0.0, 999), "nor without a dash")

	# Rammed while it's stunned.
	_boss.hits = 0
	for ram: Array in [[5.5, false], [10.0, true]]:
		_check(await _meet(sphere, dash, 90.0, 12.0, 0.0, 2), "stunned")
		await _wait(40)
		sphere.place = Vector3(2.0, WardenSphere.RADIUS, 0.0)
		sphere.velocity = Vector3.ZERO
		await _put_ball_quietly(_hall(-1.5, 0.0))
		_level.ball.linear_velocity = Vector3.RIGHT * float(ram[0])
		_level.ball.angular_velocity = Vector3.FORWARD * float(ram[0]) / _level.ball.ball_radius
		await _wait(20)
		_check(sphere.velocity.x > 5.0, "a ram at %.0f m/s rolls it away (at %.0f m/s)" % [ram[0], sphere.velocity.x])
		await _wait(170)
		_check((_boss.hits == 1) == ram[1], "over the edge" if ram[1] else "but not far enough")
		_check(_bot.falls == 0, "the ball stays")
	_boss.hits = 0
	await _wait(200)

	# It's not over for good.
	_check(await _meet(sphere, dash, 90.0, 12.0, 0.0, 2), "stunned")
	_check(await _wait_until(func() -> bool: return sphere.move in [WardenSphere.Move.PROWLING, WardenSphere.Move.AIMING], 260), "it goes on after that")

	# Shots.
	sphere.put_away()
	var shots: WardenShots = sphere.storm._shots
	for is_dashing: bool in [true, false]:
		await _put_ball_quietly(_hall(-5.0, 0.0))
		dash.reset()
		sphere.storm._mercy_left = 0.0
		var health: int = _level.health
		if is_dashing:
			dash._use()
			_level.ball.linear_velocity = Vector3.RIGHT * 32.0
		else:
			_level.ball.linear_velocity = Vector3.RIGHT * 10.0
		for i: int in 4:
			shots.shoot(WardenShots.Kind.COG, Vector3(-3.0 + i * 1.6, 0.0, 0.0), Vector3.LEFT * 6.0)
		for _i in 16:
			shots.advance(1.0 / 60.0, _level.ball, true)
			await physics_frame
		_check((_level.health == health) == is_dashing, "shots %s" % ("can't hurt him as he dashes" if is_dashing else "hurt him otherwise"))
		shots.clear()
	await _close()


## Puts the Warden in front of the ball and lets it dash. The ball dashes at it `frames` after
## it has started, `off` degrees past it. Returns whether they have clashed.
func _meet(sphere: WardenSphere, dash: ChargePower, degrees: float, apart: float, off: float, frames: int) -> bool:
	var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(degrees))
	sphere.put(-way * minf(apart * 0.5, 7.0), 0)
	sphere._plan = [WardenSphere.Attack.CHARGE, WardenSphere.Attack.CHARGE]
	_level.health = _level.max_health
	_bot.falls = 0
	var at: Vector3 = -way * minf(apart * 0.5, 7.0) + way * apart
	await _put_ball_quietly(_hall(at.x, at.z))
	dash.reset()
	sphere._take_aim(at)
	var starts_in: int = roundi(sphere._get_duration() * 60.0) + 1
	for i: int in starts_in + 60:
		if i == starts_in + frames:
			dash._use()
			dash.way = (-way).rotated(Vector3.UP, deg_to_rad(off))
			_level.ball.linear_velocity = _boss.global_basis * dash.way * dash.launch_speed
		await physics_frame
		if sphere.is_stunned():
			return true
	return false


func _test_curse() -> void:
	print("  -- the curse")
	await _open(false)
	var power: CharacterPower = CharacterHandling.find_power(_level.ball)
	if power == null:
		_check(true, "no power, nothing to curse")
		await _close()
		return
	_check(power.can_use() and not power.is_cursed, "the power works before the fight")
	await _put_ball(_hall(0.0, 11.0))
	await _wait(8)
	_check(power.is_cursed and not power.can_use(), "not in it")
	await _put_ball(_at("CheckpointA", 0.0) + Vector3.UP * 0.8)
	await _wait(5)
	_check(not power.is_cursed, "back after a fall")
	await _put_ball(_hall(0.0, 11.0))
	await _wait(8)
	_check(power.is_cursed, "gone again in the hall")
	var broken: Array[int] = [0]
	power.curse_broken.connect(func() -> void: broken[0] += 1)
	(_level.get_node("Stage/CheckpointA") as Checkpoint).is_locked = false
	await _put_ball(_at("CheckpointA", 0.0) + Vector3.UP * 0.8)
	await _wait(5)
	await _put_ball(_hall(0.0, 11.0))
	await _wait(8)
	_boss.phase = 3
	_boss._enter(Warden.State.REBORN)
	await _until(Warden.State.DUEL)
	await _wait(3)
	_check(not power.is_cursed and power.can_use() and broken[0] == 1, "back for the duel")
	await _put_ball(_at("CheckpointA", 0.0) + Vector3.UP * 0.8)
	await _wait(5)
	await _put_ball_quietly(_hall(0.0, 11.0))
	await _wait(8)
	_check(_boss.is_ball_shut_in() and power.can_use(), "also after a time over")
	if power is ChargePower:
		await _test_dash(power)
		await _put_ball_quietly(_hall(0.0, 5.0))
		power.reset()
	await _beat()
	_check(not power.is_cursed and power.can_use(), "back once it's beaten")
	await _close()


func _test_scene() -> void:
	print("  -- the opening scene")
	await _open(false, true)
	var intro: WardenIntro = _level.get_node("WardenIntro")
	var has_power: bool = CharacterHandling.find_power(_level.ball) != null
	var pages: int = intro.dialogue.pages.size()
	await _put_ball_quietly(_hall(0.0, 11.0))
	await _wait(6)
	_check(intro.is_playing and paused, "the game holds still")
	_check(await _wait_until(func() -> bool: return intro.dialogue.is_open, 900), "then its words")
	_check(_boss.state == Warden.State.WAITING and _flat(_boss.to_local(_boss.get_body_position()) - Warden.LANDING) < 0.1, "with the Warden in the hall")
	_check(intro.dialogue.pages.size() == pages + int(has_power), "and the curse, if there's one")
	await create_timer(0.5).timeout
	while intro.dialogue.is_open:
		intro.dialogue._on_button_pressed()
		await create_timer(0.1).timeout
	await _wait(5)
	_check(not paused and _level.state == Level.State.PLAYING, "and play goes on")
	_check(await _until(Warden.State.WARNING, 900), "with its first blow")
	await _close()

	await _open(false, true)
	intro = _level.get_node("WardenIntro")
	await _put_ball_quietly(_hall(0.0, 11.0))
	await _wait(6)
	intro.skip()
	_check(await _wait_until(func() -> bool: return intro.dialogue.is_open, 10), "it can be skipped, up to the words")
	paused = false
	await _close()

	await _open(true, true)
	intro = _level.get_node("WardenIntro")
	await _put_ball_quietly(_hall(0.0, 11.0))
	await _wait(6)
	_check(not intro.is_playing and not paused and _boss.state in [Warden.State.WAITING, Warden.State.STALKING], "no scene in Time Attack")
	await _close()


# ---- The way up

func _test_shard() -> void:
	print("  -- the shard")
	await _open(false)
	_bot.speed = 6.0
	await _put_ball(_at("Avenue", 0.0, 21.8) + Vector3.UP * 0.8)
	await _bot.go(_at("SidePad", 0.0, 5.8))
	await _bot.go(_at("SideRamp", 0.0, 14.0))
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	await _wait(5)
	_check(_level._shard == null or _level._shard.is_collected, "it can be reached")
	_bot.speed = 8.0
	await _bot.go(_at("SideRamp", 0.0, 12.0))
	await _bot.go(_at("SideRamp", 0.0, -1.6))
	await _bot.go(_at("Avenue", 0.0, 21.8))
	_check(_bot.falls == 0 and _flat(_level.ball.global_position - _at("Avenue", 0.0, 21.8)) < 1.0, "and the way back leads up again")
	# From the path nobody sees it.
	var seen: int = 0
	for along in range(0, 36, 3):
		for side: float in [-2.0, 0.0, 2.0]:
			if not _is_blocked(_at("Avenue", side, along) + Vector3.UP * 3.7, (_level.get_node("StarShard") as Node3D).global_position):
				seen += 1
	_check(seen == 0, "seen from the path from %d place(s)" % seen)
	await _close()


func _test_statues() -> void:
	print("  -- the statues")
	await _open(false)
	_level.tilt_controller.input_enabled = false
	for statue: BladeStatue in _level.find_children("Blade*", "BladeStatue", true, false):
		for across: float in [2.3, 4.7, 7.0]:
			await _put_ball(statue.to_global(Vector3(0.2, 0.15, across)))
			_level.health = 100
			_cuts = 0
			await _next_blow(statue)
			await _wait(20)
			if _cuts != 1:
				_check(false, "%s cuts a ball %.1f m away (%d)" % [statue.name, across, _cuts])
		_cuts = 0
		await _put_ball(statue.to_global(Vector3(2.6, 0.15, 4.7)))
		await _next_blow(statue)
		await _wait(20)
		_check(_cuts == 0 and not statue._solid_blade.disabled, "%s cuts right across the path, not beside it" % statue.name)
	_check(_level.state == Level.State.PLAYING and _bot.falls == 0, "nobody is thrown off")
	await _close()


func _next_blow(statue: BladeStatue) -> void:
	await _wait_until(func() -> bool: return not statue.is_down(), 500)
	await _wait_until(func() -> bool: return statue.is_down(), 500)


# ---- Helpers

func _beat() -> void:
	_boss._start_phase(3)
	_boss.hits = 2
	_boss._enter(Warden.State.DUEL)
	_boss.get_sphere().start_round(2)
	_boss.get_sphere()._is_last = true
	_boss.get_sphere()._enter(WardenSphere.Move.TIPPING)
	_boss.get_sphere().velocity = Vector3.RIGHT * 6.0
	_boss._on_sphere_tipped(Vector3.RIGHT)
	await _until(Warden.State.DEFEATED)
	await _wait(3)


func _open(time_attack: bool, with_scene: bool = false) -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = time_attack
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	_level.results_screen = null
	_level.start_sequence = null
	_level.intro_dialogue = null
	_level.time_attack_dialogue = null
	(_level.get_node("WardenRebirth") as WardenRebirth)._has_played = not with_scene
	(_level.get_node("WardenSealing") as WardenSealing)._has_played = not with_scene
	_boss = _level.get_node("Stage/Warden")
	(_level.get_node("WardenIntro") as WardenIntro)._has_played = not with_scene
	_strikes = 0
	_cuts = 0
	_boss.struck.connect(func(_ball: Ball) -> void:
		if _boss.phase > 1:
			return
		_strikes += 1
		if OS.get_cmdline_user_args().has("log"):
			print("       struck by %s, round %d, %.1f m from the Warden, at %s" % [Warden.Attack.find_key(_boss.get_attack()), _boss.hits + 1,
				_flat(_level.ball.global_position - _boss.get_body_position()), _boss.to_local(_level.ball.global_position)]))
	for statue: BladeStatue in _level.find_children("Blade*", "BladeStatue", true, false):
		statue.struck.connect(func(_ball: Ball) -> void: _cuts += 1)
	root.add_child(_level)
	_bot = StageBot.new(_level, self)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 200)


func _close() -> void:
	_bot.release()  # or the next test starts with its tilt still held
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


func _hall(right: float, back: float) -> Vector3:
	return _boss.to_global(Vector3(right, 0.8, back))


func _put_ball(at: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _level.ball.teleported


## Without the Warden taking it for a respawn.
func _put_ball_quietly(at: Vector3) -> void:
	_boss.ball.teleported.disconnect(_boss._on_ball_teleported)
	await _put_ball(at)
	_boss.ball.teleported.connect(_boss._on_ball_teleported)
	await _wait(1)


func _is_blocked(from: Vector3, to: Vector3) -> bool:
	# As wide as the ball, or it would look between the bars.
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.5
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.collision_mask = StagePiece.STAGE_LAYER
	return _level.get_world_3d().direct_space_state.cast_motion(query)[0] < 1.0


func _until(state: Warden.State, max_frames: int = 1500) -> bool:
	return await _wait_until(func() -> bool: return _boss.state == state, max_frames)


func _flat(offset: Vector3) -> float:
	return Vector2(offset.x, offset.z).length()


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
	if not label.is_empty() or not condition:
		print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
