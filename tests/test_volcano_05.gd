extends SceneTree
## Headless check for World 3's last stage: the fight with the golem, then the
## escape from the lava. A bot beats it twice without being hit: with the coins,
## and in Time Attack. Also
## checks that every blow can be dodged from where it hurts most, what a hit and
## a fall do, that the core only counts while the fist is stuck, the opening
## scene, the music, and that the lava catches a ball that dawdles, comes again
## after a respawn, and stays behind the gorge.
## Run: godot --headless --path . --script res://tests/test_volcano_05.gd
## Add "-- coins", "-- time", "-- rules", "-- scene", "-- gate", "-- leaks", "-- escape", "-- shard", "-- flood" or
## "-- burst" to run just one of them.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/volcano_05.tscn"
## Where the bot waits for the next blow, seen from the golem.
const WAITING_PLACE := Vector3(0.0, 0.0, 16.5)

var _failures: int = 0
var _level: Level
var _bot: StageBot
var _golem: LavaGolem
var _strikes: int = 0
var _chase: Chase
## What to steer around in the tunnel.
var _obstacles: Array[Node3D] = []
var _least_lead: float = INF
var _edge_speed: float = 0.0


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"coins": _play.bind(false), "time": _play.bind(true), "rules": _test_rules, "gate": _test_gate, "leaks": _test_leaks, "scene": _test_scene,
		"escape": _test_escape, "shard": _test_shard, "curse": _test_curse, "flood": _test_flood, "burst": _test_burst,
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
		_check(_level.get_coins_total() == 10 and _level.has_shard() and not gate.is_open, "10 coins and a shard, 5 of them keep the gate closed")
		for i in 5:
			var coin: Node3D = _level.get_node("Coins/Section1/Coin%d" % (i + 1))
			if i == 4:
				await _bot.go(_at("CornerB", 0.0, 5.0))
			await _bot.go(coin.global_position)
		_check(gate.is_open, "and open it")
		var last_coins: Array = _level._coins.filter(func(coin: Coin) -> bool: return not gate.needs(coin))
		var gorge: float = (_level.get_node("LavaFlood") as Chase).get_edge().z
		_check(last_coins.size() == 5 and last_coins.all(func(coin: Coin) -> bool: return coin.global_position.z < gorge), "the others are past the gorge, none with the boss or in the escape")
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
	_check(not _chase.is_moving, "all quiet at the door")
	await _escape()
	_note("out")
	await _finish(is_time_attack)
	_note("goal")
	_check(_bot.falls == 0 and _bot.completed == 1, "across its back and down the tunnel to the goal")
	_check(_level.damage_taken == 0, "without a scratch (%d damage)" % _level.damage_taken)
	await _close()


## Down the path outside, to the goal.
func _finish(is_time_attack: bool) -> void:
	var places: Array[Vector3] = []
	if is_time_attack:
		places.assign([_at("RampC", 0.0, 0.0), _at("Turn", 0.0, 5.0), _at("RampD", 0.0, 0.0)])
	else:
		for i in 5:
			var coin: Node3D = _level.get_node("Coins/Section2/Coin%d" % (i + 1))
			places.append(coin.global_position)
		places.insert(1, _at("RampC", 0.0, 0.0))
		places.insert(4, _at("RampD", 0.0, 0.0))
	for place: Vector3 in places:
		await _bot.go(place)
	await _bot.go((_level.get_node("Goal") as Node3D).global_position)
	_bot.release()


## The way back under the tunnel, next to the lava, and out again.
func _test_shard() -> void:
	await _open(false)
	await _beat_golem()
	for i in 5:
		(_level.get_node("Coins/Section1/Coin%d" % (i + 1)) as Coin)._on_body_entered(_level.ball)
	await _put_ball(_level.get_node("Stage/HavenCheckpoint").global_position + Vector3.UP * 0.8)
	await _wait(20)
	_check(_level.has_reached_checkpoint(), "safe across the gorge")
	_chase.pour_from(5.0)
	await _bot.go(_at("Haven", -3.0, 16.0))
	var walk: Array[Vector3] = [_at("Haven", -10.0, 16.0), _at("Haven", -18.0, 16.0), _at("ShardRamp", 0.0, 1.0), _at("ShardLedge", -5.5, 2.9)]
	for place: Vector3 in walk:
		await _bot.go(place)
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "the shard is below the tunnel")
	await _wait(120)
	_check(_bot.falls == 0 and not _chase.has_caught, "where the lava doesn't get to it")
	walk.remove_at(2)  # straight up the ramp
	walk.reverse()
	for place: Vector3 in walk:
		await _bot.go(place)
	await _finish(false)
	_check(_bot.falls == 0 and _bot.completed == 1 and _level.is_shard_obtained(), "and back up to the path, to the goal")
	await _close()


## From the door to the far side of the gorge, or until it falls.
func _escape() -> void:
	var falls: int = _bot.falls
	var end: float = _chase.way.get_baked_length() - _chase.plunge
	var away: Vector3 = _chase.get_edge() + Vector3(0.0, 0.0, -14.0)
	var began: Array[float] = [-1.0]
	_least_lead = INF
	var steer := func() -> Vector3:
			if _chase.is_moving:
				_least_lead = minf(_least_lead, _chase.get_lead())
				if began[0] < 0.0:
					began[0] = _level.level_timer.elapsed_time
			return _look_ahead(end) if not _chase.has_escaped() else away
	var is_over := func() -> bool: return _bot.falls > falls or (_chase.has_escaped() and _level.ball.is_on_ground() and _level.ball.global_position.z < _chase.get_edge().z - 5.0)
	# In parts, as the bot gives up on anything that takes this long.
	var halfway: float = end * 0.55
	await _bot.follow(steer, func() -> bool: return is_over.call() or _chase._ball_at > halfway)
	await _bot.follow(steer, is_over)
	print("       at the edge with %.1f m/s, %.1f s after the lava set off, which came as close as %.1f m" % [_edge_speed, _level.level_timer.elapsed_time - began[0], _least_lead])
	_check(_bot.falls == falls and _chase.has_escaped(), "away from the lava and across the gorge")


## Where to steer: further ahead the faster it is, past the rocks.
func _look_ahead(end: float) -> Vector3:
	var way: Curve3D = _chase.way
	var ball: Vector3 = _level.ball.global_position
	var at: float = _chase._ball_at
	var pace: float = _flat(_level.ball.linear_velocity)
	_edge_speed = pace
	var next: float = minf(at + 3.0 + pace * 0.45, end)
	var place: Vector3 = way.sample_baked(next)
	var heading: Vector3 = way.sample_baked(minf(next + 1.0, end)) - way.sample_baked(maxf(next - 1.0, 0.0))
	var across: Vector3 = heading.cross(Vector3.UP).normalized()
	var turn: float = ((way.sample_baked(minf(at + 1.0, end)) - way.sample_baked(maxf(at - 1.0, 0.0))) * Vector3(1, 0, 1)).angle_to(heading * Vector3(1, 0, 1))
	_bot.speed = 12.0 if at > end - 22.0 else 10.5 - minf(turn * 3.0, 2.5)
	# Aside of the next rock, all the way there.
	for obstacle: Node3D in _obstacles:
		var rock_at: float = way.get_closest_offset(_foot(obstacle))
		if rock_at < at - 0.5 or rock_at > at + 5.0 + pace * 1.1:
			continue
		next = minf(maxf(next, rock_at), rock_at + 2.0)
		place = way.sample_baked(next)
		heading = way.sample_baked(minf(next + 1.0, end)) - way.sample_baked(maxf(next - 1.0, 0.0))
		across = heading.cross(Vector3.UP).normalized()
		break
	var best: Vector3 = place
	var least: float = INF
	var room: float = WindingTunnel.width_at((_chase as LavaFlood).widths, next) * 0.5 - 1.3
	for i in range(-10, 11):
		var side: float = i * 0.5
		if absf(side) > maxf(room, 0.0):
			continue
		var to: Vector3 = place + across * side
		var cost: float = absf(side) * 0.3 + _danger(ball, to) + _flat(to - ball - (place - ball).project(heading.normalized())) * 0.15
		if cost < least:
			least = cost
			best = to
	var offset: Vector3 = (best - ball) * Vector3(1, 0, 1)
	return ball + offset.normalized() * maxf(offset.length(), 8.0)


## Where it's in the way: a leak is up at the roof itself.
func _foot(obstacle: Node3D) -> Vector3:
	return obstacle.to_global(Vector3.UP * (obstacle as LavaLeak).length) if obstacle is LavaLeak else obstacle.global_position


## How close the straight line there comes to a rock.
func _danger(from: Vector3, to: Vector3) -> float:
	var cost: float = 0.0
	for obstacle: Node3D in _obstacles:
		var radius: float = obstacle.get("radius")
		var away: Vector3 = _foot(obstacle) - Geometry3D.get_closest_point_to_segment(_foot(obstacle), from, to + (to - from).normalized() * 3.0)
		cost += maxf(radius * 1.2 + 1.45 - _flat(away), 0.0) * 8.0
	return cost


## Just the run, as if the golem was beaten, a few times over. A rock or a leak may hit it
## once if it isn't at its best speed: that mustn't be the end.
func _test_escape() -> void:
	for pace: float in [1.0, 0.9, 1.1]:
		await _open(true)
		await _beat_golem()
		_bot.pace *= pace
		await _put_ball(_golem.to_global(Vector3(0.0, 0.8, -4.5)))
		_level.camera_rig.snap_to_target(0.0)
		await _escape()
		_check(_level.damage_taken <= (0 if pace == 1.0 else _level.fire_damage), "%.1f times as fast: %d damage" % [pace, _level.damage_taken])
		_bot.pace /= pace
		await _close()


func _beat_golem() -> void:
	_golem.hits = 2
	_golem.visible = true
	_golem._attack_index = 2
	_golem._enter(LavaGolem.State.PLANTED)
	_golem._take_hit()
	await _until(func() -> bool: return _golem.state == LavaGolem.State.DEFEATED)
	await _wait(110)


func _test_flood() -> void:
	await _open(false, false, true)
	for coin: Coin in _level._coins:
		coin._on_body_entered(_level.ball)
	await _wait(5)
	await _put_ball((_level.get_node("Stage/Checkpoint") as Node3D).global_position + Vector3.UP * 0.8)
	await _wait(10)
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
	await _wait(10)
	_check(not _chase.is_moving, "no lava while the golem is there")
	await _beat_golem()
	var start: Node3D = _level.get_node("Stage/TunnelCheckpoint")
	await _put_ball(start.global_position + Vector3(0.0, 0.8, 3.0))
	await _wait(5)
	_check(not _chase.is_moving, "nor at the door")
	_level.ball.linear_velocity = Vector3(0.0, 0.0, -8.0)
	await _until(func() -> bool: return _chase.is_moving)
	_check(_level.has_reached_checkpoint() and _get_music() == GameMusic.Track.DANGER, "it sets off past the checkpoint, with the music for danger")
	_check(_chase.get_lead() > 15.0, "%.0f m behind" % _chase.get_lead())
	await _until(func() -> bool: return _bot.falls == 1)
	_check(_chase.has_caught and _level.damage_taken == _level.fall_damage, "it catches a ball that dawdles")
	await _until(func() -> bool: return _level.state == Level.State.PLAYING)
	_check(_level.ball.global_position.distance_to(start.global_position) < 2.0 and not _chase.has_caught, "back at the checkpoint")
	_check(_golem.state == LavaGolem.State.DEFEATED, "without another fight")
	await _wait(5)
	_check(_chase.is_moving and _chase.get_lead() > 20.0, "and the lava comes again, %.0f m behind" % _chase.get_lead())
	# Over the gorge.
	var haven: Node3D = _level.get_node("Stage/HavenCheckpoint")
	await _put_ball(haven.global_position + Vector3(0.0, 0.8, 3.0))
	await _wait(5)
	_level.ball.linear_velocity = Vector3(0.0, 0.0, -8.0)
	var finale: ChaseFinale = _level.get_node("ChaseFinale")
	finale.duration = 5.2
	await _until(func() -> bool: return finale.dialogue.is_open)
	_check(paused, "a message on the far side")
	finale.dialogue.close()
	await _until(func() -> bool: return finale.is_playing)
	await _until(func() -> bool: return not finale.is_playing)
	await _wait(5)
	_check(not paused and _chase.front > _chase.way.get_baked_length() - _chase.plunge + 10.0, "then a look back at the lava as it pours into the gorge")
	await _wait(240)
	_check(_chase.is_moving and _bot.falls == 1 and _get_music() == GameMusic.Track.STAGE, "where it stays, with the usual music")
	await _put_ball(_chase.get_edge() + Vector3(0.0, 0.8, 2.0))
	_check(_get_music() == GameMusic.Track.DANGER or not _chase.has_escaped(), "going back isn't an escape")
	_level.restart_stage(100)
	await _until(func() -> bool: return _level.state == Level.State.PLAYING)
	await _wait(5)
	_check(not _chase.is_moving and _get_music() == GameMusic.Track.STAGE, "starting over calls it off")
	await _close()


func _test_burst() -> void:
	await _open(false)
	await _beat_golem()
	var intro: FloodIntro = _level.get_node("FloodIntro")
	intro._has_played = false
	var start: Node3D = _level.get_node("Stage/TunnelCheckpoint")
	await _put_ball(start.global_position + Vector3(0.0, 0.8, 2.0))
	_level.ball.linear_velocity = Vector3(0.0, 0.0, -8.0)
	await _until(func() -> bool: return intro.dialogue.is_open)
	_check(paused, "a message while the game holds still")
	var place: Vector3 = _level.ball.global_position
	intro.dialogue.close()
	await _until(func() -> bool: return intro.is_playing)
	await _until(func() -> bool: return not intro.is_playing)
	_check(not paused and _chase.is_moving and absf(_chase.front - intro.end_front) < 0.5, "the lava bursts in")
	_check(_level.ball.global_position.distance_to(place) < 0.3 and _chase.get_lead() > 12.0, "%.0f m behind the ball" % _chase.get_lead())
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


## The fight can't be sat out.
func _test_gate() -> void:
	await _open(false)
	var gate: ArenaGate = _level.get_node("Stage/ArenaGate")
	var outside: Vector3 = _golem.to_global(Vector3(0.0, 0.8, _golem.arena_distance + 13.0))
	_check(gate.is_open and not _is_blocked(outside), "the way in is open")
	await _put_ball(outside)
	await _bot.go(_golem.to_global(Vector3(0.0, 0.0, _golem.arena_distance + 4.0)))
	_bot.release()
	await _wait(40)
	_check(_golem.state != LavaGolem.State.DORMANT and not gate.is_open and _is_blocked(outside), "it closes behind the ball")
	await _wait_for_calm()
	for _i in 90:
		Input.action_press("tilt_back")
		await physics_frame
	_bot.release()
	_check(_golem._get_ball_distance() < _golem.arena_radius and _bot.falls == 0, "and holds it back")
	_golem.set_physics_process(true)
	_level.health = 100
	await _put_ball(_golem.to_global(Vector3(11.0, 0.8, 12.0)))
	await _until(func() -> bool: return _bot.falls == 1)
	_level.health = 100
	await _until(func() -> bool: return _level.state == Level.State.PLAYING)
	await _wait(70)
	_check(gate.is_open and not _is_blocked(outside), "after a fall it's open again")

	# Someone who flies out over it.
	_level._active_checkpoint = _level.get_node("Stage/Checkpoint")
	_golem.visible = true
	_golem.hits = 1
	_golem._attack_index = 0
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 16.5)))
	_golem._enter(LavaGolem.State.WAITING)
	await _until(func() -> bool: return _golem.state == LavaGolem.State.WARNING)
	_check(_golem.get_attack() == LavaGolem.Attack.WHEEL and not gate.is_open, "in again, with the flames to come")
	await _put_ball_quietly(outside)
	await _wait(80)
	_check(gate.is_open, "it lets a ball back in that got out")
	await _until(func() -> bool: return _golem.state == LavaGolem.State.WAITING)
	await _wait(60)
	_check(_golem.state == LavaGolem.State.WAITING, "the golem waits for it")
	await _put_ball_quietly(_golem.to_global(Vector3(0.0, 0.8, 16.5)))
	await _until(func() -> bool: return _golem.state == LavaGolem.State.WARNING)
	_check(_golem.get_attack() == LavaGolem.Attack.WHEEL, "and the flames come again")
	await _beat_golem()
	_check(gate.is_open, "it stays open once the golem is beaten")
	await _close()


## Run it with a character that has a power.
func _test_curse() -> void:
	await _open(false)
	var power: CharacterPower = CharacterHandling.find_power(_level.ball)
	var label: Label = _level.get_node("Hud/%PowerLabel")
	if power == null:
		await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
		await _wait(5)
		_check(_golem.state != LavaGolem.State.DORMANT and not label.is_visible_in_tree(), "no power, nothing to curse")
		await _close()
		return
	var notice: Label = _level.get_node("Hud/%NoticeLabel")
	var power_name: String = label.text
	_check(power.can_use() and not power.is_cursed, "%s works before the fight" % power_name)
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, _golem.arena_distance + _golem.arena_radius + 2.0)))
	await _press_power()
	_check(power.is_active, "also at the arena's entrance")
	await _put_ball_quietly(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
	await _wait(5)
	_check(power.is_cursed and not power.is_active and not power.can_use(), "cut off by the curse inside")
	_check(notice.visible and notice.text == (_level.get_node("Hud") as Hud).curse_text and label.text != power_name, "and it says so")
	_level.ball.linear_velocity = Vector3.ZERO
	power.energy = 1.0
	await _press_power()
	await _wait(20)
	_check(not power.is_active and _flat(_level.ball.linear_velocity) < 1.0 and _golem._get_ball_height() < 1.0, "pressing it does nothing")
	await _put_ball(_golem.to_global(Vector3(11.0, 0.8, 12.0)))
	await _until(func() -> bool: return _bot.falls == 1)
	_level.health = 100
	await _until(func() -> bool: return _level.state == Level.State.PLAYING)
	await _wait(5)
	_check(not power.is_cursed and power.can_use() and label.text == power_name, "back after a fall")
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
	await _wait(5)
	_check(power.is_cursed, "gone again in the arena")
	await _beat_golem()
	_check(not power.is_cursed and power.can_use() and label.text == power_name, "back for good once the golem is beaten")
	await _close()
	# Its page in the opening scene.
	await _open(false)
	var intro: GolemIntro = _level.get_node("GolemIntro")
	var pages: int = intro.dialogue.pages.size()
	intro._has_played = false
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
	await _until(func() -> bool: return intro.dialogue.is_open)
	_check(intro.dialogue.pages.size() == pages + 1 and intro.dialogue.pages[-1] == intro.curse_page and not intro.curse_page.is_empty(), "the opening scene explains it")
	paused = false
	await _close()


func _press_power() -> void:
	var event := InputEventAction.new()
	event.action = &"power"
	event.pressed = true
	Input.parse_input_event(event)
	await _wait(3)
	event = InputEventAction.new()
	event.action = &"power"
	Input.parse_input_event(event)


## Between its blows, without letting it hurt the ball too much.
func _wait_for_calm() -> void:
	_golem._enter(LavaGolem.State.WAITING)
	_golem.set_physics_process(false)
	await _wait(2)


func _is_blocked(outside: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(outside, outside + _golem.global_basis * Vector3(0.0, 0.0, -8.0), StagePiece.STAGE_LAYER)
	return not _level.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _test_leaks() -> void:
	await _open(true)
	await _beat_golem()
	_chase.set_physics_process(false)
	var leaks: Array = _obstacles.filter(func(o: Node3D) -> bool: return o is LavaLeak)
	var steady: LavaLeak = leaks.filter(func(leak: LavaLeak) -> bool: return leak.trigger_distance <= 0.0)[0]
	var bursting: LavaLeak = leaks.filter(func(leak: LavaLeak) -> bool: return leak.trigger_distance > 0.0)[0]
	_check(steady.phase == FireJet.Phase.BURNING and bursting.phase == FireJet.Phase.CALM and not bursting._flame.visible, "some pour all along, some are still dry")
	for leak: LavaLeak in leaks:
		_check(_get_gap(leak) < 0.0, "%s goes from rock to rock, %.2f m into it all around" % [leak.name, -_get_gap(leak)])
	var foot: Vector3 = bursting.to_global(Vector3.UP * bursting.length)
	var at: float = _chase.way.get_closest_offset(foot)
	await _put_ball(_chase.way.sample_baked(at - 14.0) + Vector3.UP * 0.8)
	await _wait(20)
	_check(bursting.phase == FireJet.Phase.WARNING, "it drips first")
	await _until(func() -> bool: return bursting.phase == FireJet.Phase.BURNING)
	await _wait(60 * 12)
	_check(bursting.phase == FireJet.Phase.BURNING, "then it pours, and goes on")
	var damage: int = _level.damage_taken
	_level.ball.global_position = foot + Vector3.UP * 0.8
	await _wait(10)
	_check(_level.damage_taken == damage + _level.fire_damage and _level.state == Level.State.PLAYING, "it burns the ball for %d HP" % (_level.damage_taken - damage))
	await _put_ball(_level.spawn_point.global_position)
	await _wait(5)
	_check(bursting.phase == FireJet.Phase.CALM, "dry again after a respawn")
	await _close()


## The most air between an end of the stream and the rock there, all around its rim.
func _get_gap(leak: LavaLeak) -> float:
	var box: AABB = leak._flame.mesh.get_aabb()
	var size: float = leak.length + LavaLeak.SUNK * 2.0
	var ends: Array[float] = [leak._flame.position.y + box.position.y * size, leak._flame.position.y + box.end.y * size]
	var gap: float = -INF
	for i in 16:
		var rim: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0) * box.size.x * 0.5 * leak.radius
		var middle: Vector3 = rim + Vector3.UP * leak.length * 0.5
		var down: Dictionary = leak._find_rock(middle, middle + Vector3.UP * 20.0)
		var up: Dictionary = leak._find_rock(middle, middle + Vector3.DOWN * 20.0)
		if down.is_empty() or up.is_empty():
			return INF
		gap = maxf(gap, maxf(leak.to_local(down["position"]).y - ends[1], ends[0] - leak.to_local(up["position"]).y))
	return gap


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


func _open(time_attack: bool, with_scene: bool = false, with_finale: bool = false) -> void:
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
	(_level.get_node("FloodIntro") as FloodIntro)._has_played = true
	var finale: ChaseFinale = _level.get_node("ChaseFinale")
	finale.duration = 0.5
	if not with_finale:
		finale.dialogue = null
	root.add_child(_level)
	_golem = _level.get_node("Stage/Golem")
	_chase = _level.get_node("LavaFlood")
	_obstacles.assign(_level.find_children("*", "RockPillar", true, false) + _level.find_children("*", "FallingRock", true, false) + _level.find_children("*", "LavaLeak", true, false))
	_obstacles.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _chase.way.get_closest_offset(_foot(a)) < _chase.way.get_closest_offset(_foot(b)))
	for leak: Node3D in _obstacles:
		if leak is LavaLeak:
			(leak as LavaLeak).burned.connect(func(ball: Ball) -> void: print("       burned by %s at %s" % [leak.name, ball.global_position - leak.global_position]))
	for rock: Node3D in _obstacles:
		if rock is Bumper:
			(rock as Bumper).bumped.connect(func(ball: Ball) -> void: print("       bumped by %s at %s" % [rock.name, ball.global_position - rock.global_position]))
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
