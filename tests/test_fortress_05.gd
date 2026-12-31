extends SceneTree
## Headless check for World 5's last stage: the way up past the blade statues, and the
## first two phases of the fight with the Warden. A bot that only reacts to what it can see
## beats it without being hit, with the coins and in Time Attack. Also checks what a hit
## and a fall do, which legs can be rammed, that there's nowhere to hide, the curse, the
## opening scene, the music, and that the sword never cuts into the Warden itself.
## Run: godot --headless --path . --script res://tests/test_fortress_05.gd
## Add "-- coins", "-- time", "-- fight", "-- rules", "-- walls", "-- lost", "-- curse", "-- scene", "-- shard",
## "-- statues", "-- armor", "-- second", "-- worlds", "-- skip" or "-- slow" to run just some of them, and "log" for more to read.

const StageBot := preload("res://tests/stage_bot.gd")
const Clipping := preload("res://tests/warden_clipping.gd")
const STAGE_PATH := "res://scenes/levels/fortress_05.tscn"
## How long the bot takes to notice that the Warden winds up for a blow.
const REACTION: int = 18

var _failures: int = 0
var _level: Level
var _bot: StageBot
var _boss: Warden
var _strikes: int = 0
var _cuts: int = 0
var _seen_for: int = 0
var _look_in: int = 0
## Ticks between two looks at what's coming.
var _look_every: int = 6
var _way_out := Vector3.ZERO


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"coins": _play.bind(false), "time": _play.bind(true), "fight": _test_fight, "rules": _test_rules, "walls": _test_walls,
		"lost": _test_lost_fight, "curse": _test_curse, "scene": _test_scene, "shard": _test_shard, "statues": _test_statues,
		"armor": _test_armor, "second": _test_second_fight, "worlds": _test_worlds, "skip": _test_skip, "slow": _test_slow_player,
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
	await _fight()
	_check(_boss.state == Warden.State.DEFEATED and _strikes == 0, "the Warden is beaten in %.0f s, struck %d time(s)" % [_level.level_timer.elapsed_time - reached_at, _strikes])
	await _wait(70)
	_bot.speed = 6.0
	# Around it: it kneels in the way.
	var middle: Vector3 = _boss.to_local(_boss.get_body_position()) * Vector3(1, 0, 1)
	var side: float = -1.0 if middle.x > 0.0 else 1.0
	for _i in 12:
		var here: Vector3 = _boss.to_local(_level.ball.global_position) * Vector3(1, 0, 1)
		if here.z < -6.0 and here.distance_to(middle) > 4.5 or _bot._stuck:
			break
		# A step further around, at arm's length.
		var out: Vector3 = (here - middle).normalized()
		var turn: float = clampf(out.signed_angle_to(Vector3(side * 0.6, 0.0, -1.0).normalized(), Vector3.UP), -0.7, 0.7)
		var next: Vector3 = (middle + out.rotated(Vector3.UP, turn if here.distance_to(middle) > 4.5 else 0.0) * 6.5).limit_length(13.0)
		await _bot.go(_hall(next.x, next.z))
	await _bot.go(_hall(side * 4.0, -11.0))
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

func _test_fight() -> void:
	print("  -- the fight")
	for from: Vector2 in [Vector2(0, 11), Vector2(-7, 7), Vector2(9, 2), Vector2(5, -9)]:
		await _open(true)
		await _put_ball(_hall(from.x, from.y))
		await _fight()
		_check(_boss.state == Warden.State.DEFEATED, "bot wins from %s in %.0f s" % [from, _level.level_timer.elapsed_time])
		_check(_strikes == 0, "dodging everything (struck %d time(s))" % _strikes)
		await _close()


func _fight() -> void:
	_bot.speed = 8.0
	for _i in 200:
		if _boss.is_beaten() or _bot.completed > 0 or _level.state != Level.State.PLAYING:
			break
		var state: Warden.State = _boss.state
		if _boss.is_open_to_attack():
			await _ram()
		elif _boss.is_heart_open():
			await _bounce()
		elif _boss.phase > 1:
			# In parts: the last attack is longer than the bot's patience.
			var frames: Array[int] = [0]
			await _bot.follow(_get_safe_place_from_worlds, func() -> bool:
				frames[0] += 1
				return _boss.state != state or frames[0] > 600)
		else:
			await _bot.follow(_get_safe_place, func() -> bool: return _boss.state != state)
	_bot.release()
	await _until(Warden.State.DEFEATED, 400)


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
	var worlds: WardenWorlds = _boss.get_worlds()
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
			cost += maxf(0.45 - worlds.get_distance_to_danger(place, (step + 1) * 0.1), 0.0) * (2.0 - step * 0.08)
			cost += maxf(out - (_boss.arena_radius - 1.8), 0.0) * 0.3 + maxf(4.6 - out, 0.0) * 0.4
		cost += absf(place.length() - 8.5) * 0.03 + (0.0 if way == _way_out else 0.02)
		if cost < least:
			least = cost
			_way_out = way
	return ball + _boss.global_basis * _way_out * 20.0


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


## Like someone who only sees the Warden: nothing happens until a moment after it has
## committed to a blow. Then out of its way.
func _get_safe_place() -> Vector3:
	var here: Vector3 = _boss.to_local(_level.ball.global_position) * Vector3(1, 0, 1)
	_seen_for = _seen_for + 1 if _boss.is_committed() or _boss.state == Warden.State.AIMING else 0
	var middle: Vector3 = _boss.to_local(_boss.get_body_position()) * Vector3(1, 0, 1)
	if _seen_for < REACTION:
		return _boss.to_global(here.limit_length(9.0))
	# Away from the rail, where there's only one way out.
	var best := here
	var best_distance: float = INF
	for x in range(-28, 29):
		for z in range(-28, 29):
			var place := Vector3(x, 0.0, z) * 0.5
			if place.length() > _boss.arena_radius - 1.3 or place.distance_to(middle) < 3.6 or _boss.get_distance_to_strike(_boss.to_global(place)) < 0.9:
				continue
			if place.distance_to(here) < best_distance:
				best_distance = place.distance_to(here)
				best = place
	return _boss.to_global(best)


func _test_second_fight() -> void:
	print("  -- the second phase")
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
		await _fight()
		_check(_boss.state == Warden.State.DEFEATED, "bot wins from %s in %.0f s" % [from, _level.level_timer.elapsed_time - before])
		_check(_level.damage_taken - damage_before <= 60, "with HP to spare: %d lost %s" % [_level.damage_taken - damage_before, damage])
		await _close()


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
	_level.max_health = 100
	_level.health = 100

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
	await _put_ball_quietly(_hall(0.0, 9.0))
	_boss._enter(Warden.State.SPENT)
	await _wait(60)
	_check(not _boss._blade.disabled, "the sword it leans on is solid")
	_check(await _until(Warden.State.CASTING, 900) and _boss.hits == 1 and worlds.attack == WardenWorlds.Attack.FIRE_AND_ICE and worlds.get_piece().phase == WardenArmorPiece.Phase.AWAY, "without a hit, it calls the same world again")

	# After a fall.
	await _wait(30)
	await _put_ball_quietly(_hall(20.0, 0.0))
	await _wait_until(func() -> bool: return _bot.falls == 1, 600)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(80)
	_check(_boss.phase == 2 and _boss.hits == 1 and _boss.state == Warden.State.WAITING and not worlds.is_running and not worlds._wheel.visible and worlds._shots.get_count() == 0, "after a fall it waits, with its hits, and its worlds are gone")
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
	_check(_boss.phase == 2 and _boss.hits == 0 and not _boss._greaves.has(true), "the next try starts with the second phase")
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

	# A ball that just stays there.
	_level.tilt_controller.input_enabled = false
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

	# Around: hits a ball at sword's length, but not one close to it.
	for is_close: bool in [false, true]:
		await _put_ball_quietly(_boss.get_body_position() + Vector3(0.0, 0.8, 7.0))
		_level.health = 100
		_boss._attack_index = 0
		_boss._enter(Warden.State.STALKING)
		await _until(Warden.State.WARNING)
		_check(_boss.get_attack() == Warden.Attack.SWEEP, "the sword goes around")
		_strikes = 0
		var middle: Vector3 = _boss.get_body_position()
		var out: Vector3 = ((_level.ball.global_position - middle) * Vector3(1, 0, 1)).normalized()
		await _put_ball_quietly(middle + out * (3.6 if is_close else 8.0) + Vector3.UP * 0.8)
		await _until(Warden.State.STUCK)
		_check(_strikes == int(not is_close), "and %s" % ("passes above a ball close to it" if is_close else "hits one at sword's length, once"))

	# Only the other leg counts now.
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
	_check(await _until(Warden.State.STUCK) and _boss.get_attack() == Warden.Attack.CHOP, "last round: a quick blow first")
	await _wait_until(func() -> bool: return _boss.is_open_to_attack(), 1500)
	_check(_boss.is_leg_weak(0) and _boss.is_leg_weak(1), "without greaves, both legs shine")
	_check(await _wait_until(func() -> bool: return _boss.get_attack() == Warden.Attack.CHOP, 900) and _boss.hits == 2, "without a hit, its round starts over")
	_level.health = 100

	# After a fall it goes on.
	_level.tilt_controller.input_enabled = true
	await _put_ball_quietly(_hall(20.0, 0.0))
	_check(await _wait_until(func() -> bool: return _bot.falls == 1, 600), "a ball that got out can fall")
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
	_level.health = 1000
	var clipping := Clipping.new(_boss.get_node("Body"), [_level.get_node("Stage/Throne")])
	var worst: Dictionary[String, Dictionary] = {}
	var plates: Dictionary[String, Dictionary] = {}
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
			var side: Vector3 = Vector3.UP if _boss.get_attack() == Warden.Attack.SWEEP else _boss._get_front().cross(Vector3.UP)
			askew[0] = maxf(askew[0], rad_to_deg(acos(minf(absf(flat.dot(side)), 1.0))))
		elif _boss.state != Warden.State.STRIKING and _boss._time > 0.3:
			trails[1] += 1 if is_trail_drawn else 0
		for side: int in 2:
			var foot: Vector3 = _boss.get_leg_position(side)
			var is_down: bool = _boss._step_shares[side] < 0.0 and not Warden.LOOSE_FEET.has(_boss.state)
			if is_down and was_down[side]:
				slid[0] = maxf(slid[0], foot.distance_to(last[side]))
			last[side] = foot
			was_down[side] = is_down
		if frames[0] % 3 != 0:
			return
		var found: Dictionary = clipping.measure()
		var key: String = Warden.State.find_key(_boss.state)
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
	_check(_boss.state == Warden.State.DEFEATED and worst.has("CASTING") and worst.has("SPENT"), "through both phases")
	for key: String in worst:
		_check(worst[key]["depth"] < 0.15, "%s: the sword is at most %.2f m inside it (%s, %s)" % [key.to_lower(), maxf(worst[key]["depth"], 0.0), worst[key]["in"], worst[key]["at"]])
	for name: String in plates:
		# When it's hit, its arms fly up past them in an instant.
		var is_flinching: bool = name.contains("arms") and (name.begins_with("hurt") or name.begins_with("falling"))
		_check(plates[name]["depth"] < (0.55 if is_flinching else 0.22), "%s, at most %.2f m (%s)" % [name, maxf(plates[name]["depth"], 0.0), plates[name]["in"]])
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
			_boss._attack_index = 0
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
	await _open(false)
	_level.game_over_menu = null
	_level.game_over_delay = 0.3
	(_level.get_node("Stage/CheckpointA") as Checkpoint).is_locked = false
	await _put_ball(_at("CheckpointA", 0.0) + Vector3.UP * 0.8)
	await _wait(4)
	await _put_ball(_hall(0.0, 11.0))
	await _until(Warden.State.STALKING)
	_boss.hits = 1
	_boss._greaves[0] = false
	_level.health = 10
	_level.tilt_controller.input_enabled = false
	_check(await _wait_until(func() -> bool: return _level.state == Level.State.GAME_OVER, 1200), "the last HP are gone")
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 900)
	await _wait(5)
	_check(_flat(_level.ball.global_position - _at("CheckpointA", 0.0)) < 1.0 and _level.health == _level.max_health, "a retry starts in front of the hall, with full health")
	_check(_boss.hits == 0 and not _boss._greaves.has(false), "the next try is a new fight")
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
	_boss._start_phase(2)
	_boss.hits = 2
	_boss._enter(Warden.State.SPENT)
	_boss._take_heart_hit()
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
