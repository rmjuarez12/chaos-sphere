extends SceneTree
## Headless check for World 4's last stage: the fight with the golem, then the
## escape from the lava. A bot beats it twice without being hit: with the coins,
## and in Time Attack. Also
## checks that every blow can be dodged from where it hurts most, what a hit and
## a fall do, that the core only counts while the fist is stuck, the opening
## scene, the music, and that the lava catches a ball that dawdles, comes again
## after a respawn, and stays behind the gorge.
## Run: godot --headless --path . --script res://tests/test_volcano_05.gd
## Add "-- coins", "-- time", "-- rules", "-- scene", "-- gate", "-- leaks", "-- escape", "-- shard", "-- locked", "-- view", "-- hidden", "-- columns", "-- flood" or
## "-- burst", "-- rift", "-- walls", "-- mouth" or "-- hub" to run just one of them.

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
		"coins": _play.bind(false), "time": _play.bind(true), "rules": _test_rules, "locked": _test_locked, "view": _test_view, "gate": _test_gate, "leaks": _test_leaks, "scene": _test_scene,
		"escape": _test_escape, "shard": _test_shard, "hidden": _test_hidden, "columns": _test_columns, "curse": _test_curse, "flood": _test_flood, "burst": _test_burst, "rift": _test_rift, "walls": _test_walls, "mouth": _test_mouth, "hub": _test_hub,
	}
	var chosen: Array = tests.keys().filter(func(test: String) -> bool: return only.has(test))
	for test: String in tests.keys() if chosen.is_empty() else chosen:
		print("  -- %s" % test)
		await tests[test].call()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(is_time_attack: bool) -> void:
	await _open(is_time_attack, false, false, true)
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


## The way back under the tunnel, through the smiths' workshop and up the arm of the
## unfinished golem, and out again.
func _test_shard() -> void:
	await _open(false)
	await _beat_golem()
	for i in 5:
		(_level.get_node("Coins/Section1/Coin%d" % (i + 1)) as Coin)._on_body_entered(_level.ball)
	await _put_ball(_level.get_node("Stage/HavenCheckpoint").global_position + Vector3.UP * 0.8)
	await _wait(20)
	_check(_level.has_reached_checkpoint(), "safe across the gorge")
	_chase.pour_from(5.0)
	var began: float = _level.level_timer.elapsed_time
	await _bot.go(_at("Haven", -3.0, 16.0))
	for place: Vector3 in [_at("Haven", -10.0, 16.0), _at("Haven", -18.0, 16.0), _at("ShardRamp", 0.0, 1.0), _at("ShardPath", 0.0, 0.0), _at("ShopStep", 0.0, 1.8)] as Array[Vector3]:
		await _bot.go(place)
	_note("in the workshop")
	await _pass_jets(["JetA", "JetB"], _at("ShopPad", 0.0, 3.1))
	var golem: Node3D = _level.get_node("Village/UnfinishedGolem")
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	# From the floor right up the arm, as soon as the fire across it goes out.
	var foot: Vector3 = golem.to_global(Vector3(0.0, 0.0, GolemWreck.RAMP_START + 1.6))
	await _bot.go(foot)
	await _wait_for_calm_jet("JetC", foot)
	await _bot.dash(shard, 7.0)
	_check(_level.shard_held, "the shard is where the unfinished golem's core would be")
	_check(_level.ball.global_position.y > golem.global_position.y + GolemWreck.RAMP_TOP.y, "at the top of its arm")
	await _wait_for_calm_jet("JetC", shard)
	await _bot.go(foot)
	await _bot.go(_at("ShopPad", -0.4, 3.1))
	await _bot.go(_at("ShopPad", -0.4, 5.4))
	await _pass_jets(["JetB", "JetA"], _at("ShopStep", 0.0, 1.8))
	_note("out of the workshop, %.0f s for the detour so far" % (_level.level_timer.elapsed_time - began))
	_check(_bot.falls == 0 and not _chase.has_caught, "where the lava doesn't get to it")
	for place: Vector3 in [_at("ShardPath", 0.0, 0.0), _at("ShardPath", 0.0, 12.0), _at("Haven", -18.0, 16.0), _at("Haven", -10.0, 16.0), _at("Haven", -3.0, 16.0)] as Array[Vector3]:
		await _bot.go(place)
	await _finish(false)
	_check(_bot.falls == 0 and _bot.completed == 1 and _level.is_shard_obtained(), "and back up to the path, to the goal")
	_check(_level.damage_taken == 0, "without a burn (%d damage)" % _level.damage_taken)
	await _close()


## Waits before each jet until it has just gone out, then on to the place behind them.
func _pass_jets(names: Array[String], to: Vector3) -> void:
	for jet_name: String in names:
		var jet: FireJet = _level.get_node("Stage/" + jet_name)
		var from: Vector3 = _level.ball.global_position
		var along: Vector3 = ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized()
		var before: Vector3 = from + along * ((jet.global_position - from).dot(along) - 2.6)
		await _wait_for_calm_jet(jet_name, before if (before - from).dot(along) > 0.3 else from)
	await _bot.go(to)


## At this place, until it has burned once more and gone out.
func _wait_for_calm_jet(jet_name: String, at: Vector3) -> void:
	var jet: FireJet = _level.get_node("Stage/" + jet_name)
	await _bot.go(at)
	await _bot.wait_at(at, func() -> bool: return jet.phase == FireJet.Phase.BURNING)
	await _bot.wait_at(at, func() -> bool: return jet.phase == FireJet.Phase.CALM)


## The shard can't be seen from the way to the goal.
func _test_hidden() -> void:
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	var seen: PackedStringArray = []
	for piece: String in ["Lip", "Haven", "RampC", "Turn", "RampD", "Plaza"]:
		for along: float in [1.0, 5.0, 10.0, 15.0, 20.0]:
			for height: float in [1.0, 4.0]:
				var query := PhysicsRayQueryParameters3D.create(_at(piece, 0.0, along) + Vector3.UP * height, shard, StagePiece.STAGE_LAYER)
				if _level.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
					seen.append("%s %.0f" % [piece, along])
	_check(seen.is_empty(), "the shard is out of sight from the way to the goal %s" % seen)
	await _close()


## They come down ahead of the ball, leave room on one side, and stand again after a respawn.
func _test_columns() -> void:
	await _open(true)
	await _beat_golem()
	_chase.set_physics_process(false)
	var columns: Array[Node] = _level.find_children("*", "CollapsingColumn", true, false)
	_check(columns.size() == 4 and columns.all(func(c: CollapsingColumn) -> bool: return not c.has_fallen and not c.is_falling), "all of them still stand")
	var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
	for column: CollapsingColumn in columns:
		var at: float = _chase.way.get_closest_offset(column.global_position)
		await _put_ball(_chase.way.sample_baked(at - column.trigger_distance + 2.0) + Vector3.UP * 0.8)
		await _wait(3)
		_check(column.is_falling, "%s begins to fall" % column.name)
		await _until(func() -> bool: return column.has_fallen)
		await _wait(2)
		_check(_level.damage_taken == 0 and _bot.falls == 0, "it comes down ahead of the ball")
		# A ball fits under it, all across the free side.
		var ball_shape := PhysicsShapeQueryParameters3D.new()
		ball_shape.shape = SphereShape3D.new()
		(ball_shape.shape as SphereShape3D).radius = _level.ball.ball_radius
		ball_shape.collision_mask = StagePiece.STAGE_LAYER
		var free: int = 0
		var steps: int = 24
		for i in steps:
			var place: Vector3 = column.to_global(Vector3(i * 0.3, 0.0, 0.0))
			var down := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 0.6, place + Vector3.DOWN * 3.0, StagePiece.STAGE_LAYER)
			var floor_hit: Dictionary = space.intersect_ray(down)
			if floor_hit.is_empty() or not (floor_hit["collider"] is WindingTunnel):
				continue
			ball_shape.transform = Transform3D(Basis.IDENTITY, (floor_hit["position"] as Vector3) + (floor_hit["normal"] as Vector3) * (_level.ball.ball_radius + 0.08))
			if space.intersect_shape(ball_shape, 1).is_empty():
				free += 1
		_check(free * 0.3 > 3.0, "and leaves %.1f m to roll under it" % (free * 0.3))
	await _put_ball(_level.spawn_point.global_position)
	await _wait(5)
	_check(columns.all(func(c: CollapsingColumn) -> bool: return not c.has_fallen and not c.is_falling), "they stand again after a respawn")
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
	if obstacle is CollapsingColumn:
		return obstacle.to_global(Vector3.RIGHT * (obstacle as CollapsingColumn).blocked_width * 0.5)
	return obstacle.to_global(Vector3.UP * (obstacle as LavaLeak).length) if obstacle is LavaLeak else obstacle.global_position


## How close the straight line there comes to a rock.
func _danger(from: Vector3, to: Vector3) -> float:
	var cost: float = 0.0
	for obstacle: Node3D in _obstacles:
		var radius: float = (obstacle as CollapsingColumn).blocked_width * 0.5 if obstacle is CollapsingColumn else obstacle.get("radius")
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
	await _open(false, false, true, true)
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
	_check(_level.has_reached_checkpoint() and _get_music() == GameMusic.Track.CHASE, "it sets off past the checkpoint, with the music for a chase")
	_check(_chase.get_lead() > 15.0, "%.0f m behind" % _chase.get_lead())
	await _until(func() -> bool: return _bot.falls == 1)
	_check(_chase.has_caught and _level.damage_taken == _level.fall_damage, "it catches a ball that dawdles")
	_check(_get_message() == "CAUGHT!", "the message says so")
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
	_check(_get_music() == GameMusic.Track.CHASE or not _chase.has_escaped(), "going back isn't an escape")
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
	for _i in 120:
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


## The nearest place out of the danger and away from the edge. With a shockwave coming: in
## a gap of it.
func _get_safe_place() -> Vector3:
	var here: Vector3 = _golem.to_local(_level.ball.global_position)
	var middle := Vector3(0.0, 0.0, _golem.arena_distance)
	var is_warned: bool = _golem.state in [LavaGolem.State.WARNING, LavaGolem.State.SLAMMING, LavaGolem.State.PLANTED]
	var waves: Array[GolemWave] = _golem.get_waves().filter(func(wave: GolemWave) -> bool: return not wave.has_passed(wave.to_local(_level.ball.global_position)))
	var goal: Vector3 = here if is_warned or not waves.is_empty() else WAITING_PLACE
	var best := WAITING_PLACE
	var best_distance: float = INF
	for x in range(-16, 17):
		for z in range(8, 43):
			var place := Vector3(x, 0.0, z) * 0.5
			if _golem.arena.get_margin(place - middle, _golem.get_attack() == LavaGolem.Attack.RAGE) < 1.3:
				continue
			if _golem.get_attack() == LavaGolem.Attack.WHEEL and _flat(place - middle) < 6.0:
				continue
			if is_warned and _golem.get_distance_to_blow(_golem.to_global(place)) < 0.9:
				continue
			if waves.any(func(wave: GolemWave) -> bool: return not wave.is_in_gap(wave.to_local(_golem.to_global(place)), 0.8)):
				continue
			var distance: float = _flat(place - goal)
			if distance < best_distance:
				best_distance = distance
				best = place
	return _golem.to_global(best)


## Around with the flames, halfway between them, and out of the way of the rocks.
func _lead() -> Vector3:
	var hub: Vector3 = (_golem.get_node("Wheel") as Node3D).global_position
	var from_hub: Vector3 = _level.ball.global_position - hub
	var place: float = atan2(from_hub.x, from_hub.z)
	var between: Vector3 = (_golem.get_node("Wheel") as Node3D).global_basis.z
	var off: float = wrapf(rad_to_deg(atan2(between.x, between.z) - place), -90.0, 90.0)
	var pace: float = _golem._get_wheel_speed(maxf(_golem._time - 1.0, 0.0)) / deg_to_rad(_golem.wheel_speed)
	place += deg_to_rad(clampf(20.0 * pace + off * 0.8, -50.0, 50.0))
	var here: float = _flat(from_hub)
	var best := Vector3.ZERO
	var best_score: float = -INF
	for out: float in [6.4, 5.5, 5.9, 7.0, 7.6, 8.2]:
		var spot: Vector3 = hub + Vector3(sin(place), 0.0, cos(place)) * out
		# Also on its way around to there.
		var room: float = 1.0
		for share: float in [0.0, 0.5, 1.0, 1.7]:
			var at: float = atan2(from_hub.x, from_hub.z) + angle_difference(atan2(from_hub.x, from_hub.z), place) * share
			room = minf(room, _golem.get_distance_to_rock(hub + Vector3(sin(at), 0.0, cos(at)) * out))
		var score: float = room - absf(out - 6.4) * 0.1 - absf(out - here) * 0.05
		if score > best_score:
			best_score = score
			best = spot + (spot - hub).normalized() * maxf(out - here, 0.0)
	return best


## No fight before the checkpoint, however the ball got there.
func _test_locked() -> void:
	await _open(false, false, false, true)
	var gate: ArenaGate = _level.get_node("Stage/ArenaGate")
	var outside: Vector3 = _golem.to_global(Vector3(0.0, 0.8, _golem.arena_distance + 13.0))
	await _put_ball(outside)
	await _wait(90)
	_check(not gate.is_open and _is_blocked(outside), "no way into the arena without the checkpoint")
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
	await _wait(180)
	_check(_golem.state == LavaGolem.State.DORMANT and not _golem.is_ball_shut_in(), "the golem doesn't mind a ball that got in anyway")
	_check(gate.is_open and not _is_blocked(outside), "which can go back")
	for coin: Coin in _level._coins:
		coin._on_body_entered(_level.ball)
	await _wait(5)
	await _put_ball((_level.get_node("Stage/Checkpoint") as Node3D).global_position + Vector3.UP * 0.8)
	await _wait(90)
	_check(_level.has_reached_checkpoint() and gate.is_open and not _is_blocked(outside), "open with the checkpoint")
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
	await _wait(5)
	_check(_golem.state != LavaGolem.State.DORMANT and _golem.is_ball_shut_in(), "and it wakes")
	await _close()


## Only its body tells what comes: it has to be in the picture, and to mean it.
func _test_view() -> void:
	await _open(false)
	var camera: Camera3D = _level.get_viewport().get_camera_3d()
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
	await _wait(5)
	_golem.finish_rise()
	for hits: int in 2:
		for place: Vector3 in [Vector3(0, 0.5, 6), Vector3(0, 0.5, 18.5), Vector3(-7, 0.5, 12), Vector3(7, 0.5, 12), Vector3(4, 0.5, 18), Vector3(0, 0.5, 13)] as Array[Vector3]:
			_golem.hits = hits
			_golem._attack_index = 0
			_golem._clear_floor()
			_golem._enter(LavaGolem.State.WAITING)
			await _hold_ball(place, func() -> bool: return _golem._time > 0.4)
			var is_warning := func() -> bool: return _golem.state == LavaGolem.State.WARNING
			await _hold_ball(place, func() -> bool: return is_warning.call())
			await _hold_ball(place, func() -> bool: return _golem._time > (0.5 if hits == 0 else 1.2))
			var arm: GolemArm = _golem._arms[_golem._striking]
			# The fist, or next to the middle at least the arm that comes from above.
			var parts: Array = range(2, 15) if place.z < 10.0 else [11, 12, 13]
			var is_arm_seen: bool = parts.any(func(along: int) -> bool: return camera.is_position_in_frustum(arm.to_global(Vector3(0.0, -0.7, along))) \
					or camera.is_position_in_frustum(arm.to_global(Vector3(0.0, -2.4, along))))
			var aimed_at: float = _golem.get_distance_to_blow(_level.ball.global_position)
			if hits == 0 or place.z == 13.0:
				_check(aimed_at < 0.0, "at %s: it means the ball" % place)
			var is_face_seen: bool = camera.is_position_in_frustum(_golem._head.to_global(Vector3.UP * 1.5))
			_check(is_arm_seen and (is_face_seen or hits == 1) \
					and camera.is_position_in_frustum(_level.ball.global_position), "fist, face and ball are in the picture")
			var yaw: float = _golem._yaw
			await _hold_ball(Vector3(-place.x, 0.5, 14.0), func() -> bool: return not is_warning.call())
			_check(is_equal_approx(yaw, _golem._yaw), "it doesn't turn any more, wherever the ball goes")
	await _close()


func _hold_ball(place: Vector3, until: Callable) -> void:
	await _until(func() -> bool:
		_level.health = 100
		_level.ball.global_position = _golem.to_global(place)
		_level.ball.linear_velocity = Vector3.ZERO
		return until.call())


func _test_rules() -> void:
	await _open(false, false, false, true)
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
	_check(_golem.get_distance_to_blow(_level.ball.global_position) < 0.0, "it aims at the ball")
	await _until(func() -> bool: return _golem.state == LavaGolem.State.PLANTED)
	await _wait(3)
	_check(_strikes == 1 and _level.damage_taken == _level.fire_damage, "a ball that stays loses %d HP" % _level.damage_taken)
	await _hold_ball(Vector3(6.5, 0.8, 14.0), func() -> bool: return _golem.is_core_open())
	await _hold_ball(Vector3(-6.5, 0.8, 12.0), func() -> bool: return _golem._time > 0.3)
	_check((_golem._arms[_golem._striking] as GolemArm).is_solid(), "next to a solid arm")
	await _wait(60)
	_check(_level.state == Level.State.PLAYING and _is_in_arena(), "and is still in the arena")
	await _test_waves()
	await _until(func() -> bool: return _golem.state == LavaGolem.State.AIMING)
	await _put_ball(_golem.to_global(Vector3(0.0, 4.9, 6.0)))
	await _wait(20)
	_check(_golem.hits == 0, "the core doesn't count while it's covered")

	for round_index in 3:
		if round_index == 2:
			await _test_edge()
		await _put_ball(_golem.to_global(Vector3(4.0, 0.8, 15.0)))
		await _hold_ball(Vector3(4.0, 0.8, 15.0), func() -> bool: return _golem.is_core_open())
		await _wait(5)
		await _put_ball_quietly(_golem.get_ramp_end() + _golem._torso.global_basis.z * 2.2 + Vector3.UP * 0.6)
		await _until(func() -> bool: return _golem.hits == round_index + 1)
		_check(_golem.hits == round_index + 1, "hit %d" % (round_index + 1))
		if round_index < 2:
			await _wait(100)
			_check(_level.state == Level.State.PLAYING and _is_in_arena(), "throws the ball back into the arena (%s)" % _golem.to_local(_level.ball.global_position).round())
		if round_index == 0:
			await _test_wheel()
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
	_check(not _golem.arena.is_broken, "the arena is whole again")
	var door: BossDoor = _level.get_node("Stage/Door")
	_check(_golem.state == LavaGolem.State.DORMANT and _golem.hits == 0 and not door.is_open, "starting over brings it all back")
	await _close()


## The fight can't be sat out.
func _test_gate() -> void:
	await _open(false)
	var gate: ArenaGate = _level.get_node("Stage/ArenaGate")
	var outside: Vector3 = _golem.to_global(Vector3(0.0, 0.8, _golem.arena_distance + 13.0))
	await _wait(80)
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
	await _wait(5)
	await process_frame
	await process_frame  # the HUD writes the power's name there
	var power_name: String = label.text
	_check(power.can_use() and not power.is_cursed, "%s works before the fight" % power_name)
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, _golem.arena_distance + _golem.arena_radius + 2.0)))
	var used: Array[bool] = [false]
	await _press_power(func() -> void: used[0] = power.is_active)
	_check(used[0], "also at the arena's entrance")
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


## `while_held`: called just before the button is let go of.
func _press_power(while_held := Callable()) -> void:
	var event := InputEventAction.new()
	event.action = &"power"
	event.pressed = true
	Input.parse_input_event(event)
	await _wait(3)
	if while_held.is_valid():
		while_held.call()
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
## A shockwave hurts a ball in its way once, and not one in a gap.
func _test_waves() -> void:
	var wave: GolemWave = _golem._waves[0]
	for is_in_gap: bool in [true, false]:
		await _until(func() -> bool:
			_level.health = 100
			return _golem.state == LavaGolem.State.WAITING or _golem.state == LavaGolem.State.AIMING)
		_golem.set_physics_process(false)
		_golem._clear_floor()
		await _put_ball(_golem.to_global(Vector3(-5.0, 0.6, 9.0)))
		var target: Vector3 = Vector3(-5.0, 0.0, 9.0) - Vector3(0.0, 0.0, 15.6)
		wave.position = Vector3(0.0, 0.0, 15.6)
		wave.start(target, 1.0, Vector3(0.0, 0.0, -3.2), 9.2, 9.2)
		if is_in_gap:
			var turned: float = wave.get_gap(target, 1.0) - atan2(target.x, target.z)
			wave.start(Basis(Vector3.UP, -turned) * target, 1.0, Vector3(0.0, 0.0, -3.2), 9.2, 9.2)
		var before: int = _strikes
		for _i in 240:
			_golem._run_waves(1.0 / 60.0)
			_level.ball.linear_velocity *= Vector3(0.0, 1.0, 0.0)
			await physics_frame
		_check(wave.is_over, "a shockwave runs out")
		_check(_strikes == before + (0 if is_in_gap else 1), "%s: %d hits" % ["in its gap" if is_in_gap else "in its way", _strikes - before])
		_golem.set_physics_process(true)


## The edge breaks off in the last round, and comes back after a fall.
func _test_edge() -> void:
	var out := Vector3(8.0, 0.8, _golem.arena_distance)
	_check(not _golem.arena.is_broken and _golem.get_attack() == LavaGolem.Attack.RAGE, "the last round starts with a rage")
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 19.0)))
	await _hold_ball(Vector3(0.0, 0.8, 19.0), func() -> bool: return _golem.arena.is_broken)
	_check(_golem.arena.is_broken and _level.state == Level.State.PLAYING, "the edge breaks off, and a ball in front stays")
	_check(_get_wrong_floor() == 0, "what you see of the broken floor is what holds")
	await _wait(3)
	var falls: int = _bot.falls
	await _put_ball(_golem.to_global(out))
	await _until(func() -> bool: return _bot.falls > falls, 5.0)
	_check(_bot.falls > falls, "there's no floor on the side any more")
	_level.health = 100
	await _until(func() -> bool: return _level.state == Level.State.PLAYING)
	await _wait(5)
	_check(not _golem.arena.is_broken and _golem.hits == 2 and _golem.get_attack() == LavaGolem.Attack.RAGE, "after a fall it's back, and so is the rage")


## Places around the break where the floor looks solid but isn't, or the other way around.
func _get_wrong_floor() -> int:
	var arena: GolemArena = _golem.arena
	var count: int = 0
	var seen: int = 0
	for x in range(-98, 99, 2):
		for z in range(-98, 99, 2):
			var place := Vector2(x, z) * 0.1
			var is_near_edge: bool = false
			for corner: int in arena._outline.size():
				var next: Vector2 = arena._outline[(corner + 1) % arena._outline.size()]
				if Geometry2D.get_closest_point_to_segment(place, arena._outline[corner], next).distance_to(place) < 0.06:
					is_near_edge = true
			if is_near_edge or absf(place.x) < 5.0:
				continue
			var from: Vector3 = arena.to_global(Vector3(place.x, 1.0, place.y))
			var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.5, StagePiece.STAGE_LAYER)
			var hit: Dictionary = arena.get_world_3d().direct_space_state.intersect_ray(query)
			var holds: bool = not hit.is_empty() and hit.collider == arena
			if not hit.is_empty() and not holds:
				continue  # an arm is in the way
			seen += 1
			if holds != Geometry2D.is_point_in_polygon(place, arena._outline):
				count += 1
				print("       %s at %s" % ["nothing to see" if holds else "no floor", place])
	return count if seen > 1000 else -1


## All it does in each round, aiming at different places, until it's beaten.
func _go_through_moves() -> void:
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
	await _wait(5)
	_golem.finish_rise()
	await _wait(2)
	_check(_golem.visible and is_zero_approx(_golem._height), "it stands there")
	for round_index in 3:
		for place: Vector3 in [Vector3(-7.0, 0.8, 9.0), Vector3(7.0, 0.8, 9.0), Vector3(0.0, 0.8, 20.0)] as Array[Vector3]:
			if round_index == 2 and absf(place.x) > 1.0:
				place = Vector3(signf(place.x) * 5.5, 0.8, 11.0)  # where there is still floor
			_golem.hits = round_index
			_golem._clear_floor()
			_golem._go_on_to(0)
			_golem._enter(LavaGolem.State.WAITING)
			await _hold_ball(place, func() -> bool:
				if _golem.state == LavaGolem.State.PLANTED and _golem.get_attack() == LavaGolem.Attack.WHEEL and _golem._time > 1.0:
					_golem._time = 100.0
				return _golem.is_core_open() and _golem._time > 1.6)
			_golem.hits = round_index if round_index == 2 and place.x == 0.0 else 0
			_golem._take_hit()
			await _hold_ball(place, func() -> bool: return _golem.state in [LavaGolem.State.WAITING, LavaGolem.State.DEFEATED] and _golem._time > 0.4)


## The flames turn around its arm, never through it, whichever arm it is.
func _test_hub() -> void:
	await _open(true)
	await _put_ball(_golem.to_global(Vector3(0.0, 0.8, 15.0)))
	await _wait(5)
	_golem.finish_rise()
	for side: float in [-1.0, 1.0]:
		_golem.hits = 1
		_golem._clear_floor()
		_golem._go_on_to(0)
		_golem._enter(LavaGolem.State.WAITING)
		await _hold_ball(Vector3(6.5 * side, 0.8, 14.0), func() -> bool: return _golem.state == LavaGolem.State.PLANTED and _golem._time > 1.5)
		var flame: FireJet = _golem._wheel_flames[0]
		var start: float = flame.position.length()
		var hub: Transform3D = _golem._wheel.global_transform
		var bounds := Rect2()
		var farthest: float = 0.0
		for part: MeshInstance3D in _golem._arms[_golem._striking]._meshes:
			var into: Transform3D = hub.affine_inverse() * part.global_transform
			var corners: PackedVector3Array = part.mesh.get_faces()
			for index: int in range(0, corners.size(), 3):
				# All over each face, as some are large.
				for a in 13:
					for b in 13 - a:
						var at: Vector3 = into * (corners[index] * (a / 12.0) + corners[index + 1] * (b / 12.0) + corners[index + 2] * (1.0 - (a + b) / 12.0))
						if absf(at.y) > flame.radius * 1.3:  # so is the ring it comes out of
							continue
						var flat := Vector2(at.x, at.z)
						bounds = Rect2(flat, Vector2.ZERO) if farthest == 0.0 else bounds.expand(flat)
						farthest = maxf(farthest, flat.length())
		print("       its arm reaches %.2f m from the middle, the flames start at %.2f m; off by %s" % [farthest, start, bounds.get_center().snapped(Vector2.ONE * 0.01)])
		_check(farthest > 1.0 and farthest < start - 0.1, "the flames go around its arm")
		_check(bounds.get_center().length() < 0.4, "which stands in the middle")
	await _close()


## Its mouth, open or not, stays out of its chest, wherever it looks.
func _test_mouth() -> void:
	await _open(true)
	var jaw := _golem._jaw as MeshInstance3D
	var points := PackedVector3Array()
	for surface in jaw.mesh.get_surface_count():
		points.append_array(jaw.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
	var deepest: Dictionary[String, float] = {}
	var widest: Array[float] = [0.0]
	var look := func() -> void:
		if not _golem.visible or _golem.state in [LavaGolem.State.COLLAPSING, LavaGolem.State.DEFEATED]:
			return  # then its head sinks into its body
		widest[0] = maxf(widest[0], _golem._motion.jaw.value)
		var into_torso: Transform3D = _golem._torso.global_transform.affine_inverse() * jaw.global_transform
		for point: Vector3 in points:
			var at: Vector3 = into_torso * point
			# The front of its chest, and the top.
			var depth: float = minf(LavaGolem.TORSO_TOP - at.y, 3.1 - at.z)
			var what: String = "%s %s" % [LavaGolem.Attack.keys()[_golem.get_attack()], LavaGolem.State.keys()[_golem.state]]
			if at.z > 0.5 and absf(at.x) < 4.0 and depth > (deepest[what] if deepest.has(what) else 0.0):
				deepest[what] = depth
	process_frame.connect(look)
	await _go_through_moves()
	process_frame.disconnect(look)
	for what: String in deepest:
		if deepest[what] > 0.25:
			print("       %.2f m deep: %s" % [deepest[what], what])
	_check(widest[0] > 0.9, "it roars with its mouth wide open")
	_check(deepest.values().all(func(depth: float) -> bool: return depth <= 0.25), "its mouth stays out of its chest")
	await _close()


## Whatever it does, no part of the golem gets into the walls, its throne or the columns
## around it, wherever it aims.
func _test_walls() -> void:
	await _open(true)
	var query := PhysicsPointQueryParameters3D.new()
	query.collision_mask = StagePiece.STAGE_LAYER
	var ignored: Array[RID] = []
	for body: Node in [_golem._torso, _golem.arena, _level.get_node("Stage/Ledge")] + _golem._arms + _golem._upper_arms:
		ignored.append((body as CollisionObject3D).get_rid())
	query.exclude = ignored
	var parts: Dictionary[MeshInstance3D, PackedVector3Array] = {}
	for part: MeshInstance3D in _golem._torso.find_children("*", "MeshInstance3D", true, false):
		var points := PackedVector3Array()
		for surface in part.mesh.get_surface_count():
			var all: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for i in range(0, all.size(), maxi(all.size() / 30, 1)):
				points.append(all[i])
		parts[part] = points
	var found: Dictionary[String, String] = {}
	var looks: Array[int] = [0]
	var look := func() -> void:
		looks[0] += 1
		if looks[0] % 5 != 0 or not _golem.visible:
			return
		for part: MeshInstance3D in parts:
			if not part.is_visible_in_tree():
				continue
			for point: Vector3 in parts[part]:
				query.position = part.global_transform * point
				if query.position.y < _golem.global_position.y - 0.9:
					continue  # in the lava
				for hit: Dictionary in _golem.get_world_3d().direct_space_state.intersect_point(query, 1):
					var what: String = "%s in %s, round %d %s %s" % [part.name, (hit.collider as Node).name, _golem.hits + 1,
							LavaGolem.Attack.keys()[_golem.get_attack()], LavaGolem.State.keys()[_golem.state]]
					found[what] = str(_golem.to_local(query.position).snapped(Vector3.ONE * 0.1))
	physics_frame.connect(look)
	await _go_through_moves()
	physics_frame.disconnect(look)
	for what: String in found:
		print("       %s at %s" % [what, found[what]])
	_check(_golem.state == LavaGolem.State.DEFEATED, "through all its moves")
	_check(found.is_empty(), "the golem stays out of the walls")
	await _close()


func _test_wheel() -> void:
	for distance: float in [6.4, 4.0]:
		await _put_ball(_golem.to_global(Vector3(0.0, 0.8, _golem.arena_distance + 7.0)))
		await _until(func() -> bool: return _golem.state == LavaGolem.State.PLANTED)
		var before: int = _level.damage_taken
		var hub: Vector3 = (_golem.get_node("Wheel") as Node3D).global_position
		while _golem.state == LavaGolem.State.PLANTED:
			_level.health = 100
			_golem._rocks.clear()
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


## The goal opens the sky, where the fortress waits: with words the first time, without
## them on a replay, and not at all in Time Attack.
func _test_rift() -> void:
	for is_time_attack: bool in [false, true]:
		await _open(is_time_attack)
		var sequence := _level.goal_sequence as RiftGoalSequence
		sequence.dialogue = _level.get_node("RiftDialogue")
		sequence.tear_duration = 3.9
		sequence.fly_duration = 1.9
		_check(not sequence.rift.visible, "no hole in the sky at first")
		for clear: int in 1 if is_time_attack else 2:
			for coin: Coin in _level._coins:
				coin._on_body_entered(_level.ball)
			var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position + Vector3.UP * 0.76
			_put_ball(goal)
			_check(await _until(func() -> bool: return _level.state == Level.State.GOAL_REACHED, 2.0), "the goal")
			if is_time_attack:
				await _until(func() -> bool: return _level.state != Level.State.GOAL_REACHED, 3.0)
				_check(not sequence._has_spoken and not sequence.rift.visible, "Time Attack goes without it")
				break
			await _until(func() -> bool: return sequence._is_shot, 2.0)
			_check(not (_level.get_node("Hud") as CanvasLayer).visible, "the display is out of the way")
			if clear == 0:
				_check(await _until(func() -> bool: return sequence.dialogue.is_open, 6.0), "a few words")
			else:
				sequence.skip()
			await _wait(3)
			_check(sequence.rift.visible and sequence.rift._parts.scale.is_equal_approx(Vector3.ONE), "with the sky wide open")
			_check(_is_rift_in_sight(sequence.rift), "nothing stands in front of the fortress")
			if clear == 0:
				sequence.dialogue.close()
				_check(await _until(func() -> bool: return sequence._is_shot and sequence._last_time > 1.7, 4.0) and _level.ball.global_position.distance_to(goal) > 50.0, "the ball flies in")
			else:
				_check(not sequence.dialogue.is_open, "no words this time")
			_check(await _until(func() -> bool: return _level.state == Level.State.PLAYING, 6.0), "and it goes on")
			_check(not sequence.rift.visible and (_level.get_node("Hud") as CanvasLayer).visible and _level.ball.global_position.distance_to(_level.spawn_point.global_position) < 2.0, "with everything back as it was")
		await _close()


func _is_rift_in_sight(rift: SkyRift) -> bool:
	var eye: Vector3 = root.get_camera_3d().global_position
	for aside: float in [-0.35, 0.0, 0.35]:
		var place: Vector3 = rift.to_global(Vector3(rift.size.x * aside, 0.0, 0.0))
		if not root.get_camera_3d().is_position_in_frustum(place):
			return false
		if not _level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, place, StagePiece.STAGE_LAYER)).is_empty():
			return false
	return true


func _open(time_attack: bool, with_scene: bool = false, with_finale: bool = false, is_locked: bool = false) -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = time_attack
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	(_level.goal_sequence as RiftGoalSequence).tear_duration = 0.2
	(_level.goal_sequence as RiftGoalSequence).fly_duration = 0.2
	(_level.goal_sequence as RiftGoalSequence).dialogue = null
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
	_obstacles.assign(_level.find_children("*", "RockPillar", true, false) + _level.find_children("*", "FallingRock", true, false) + _level.find_children("*", "LavaLeak", true, false) + _level.find_children("*", "CollapsingColumn", true, false))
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
		print("       struck at %s, round %d, %s %s %.1f s, %d waves" % [_golem.to_local(ball.global_position).snapped(Vector3.ONE * 0.1),
				_golem.hits + 1, LavaGolem.Attack.keys()[_golem.get_attack()], LavaGolem.State.keys()[_golem.state], _golem._time, _golem.get_waves().size()]))
	for jet: Node in _golem.find_children("*", "Area3D", true, false):
		if jet is FireJet:
			(jet as FireJet).burned.connect(func(ball: Ball) -> void: print("       burned by %s at %s" % [jet.name, _golem.to_local(ball.global_position)]))
	for _i in 200:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	if not is_locked and is_instance_valid(_golem.checkpoint):
		_golem.checkpoint.is_reached = true  # as if the ball had been there
		_level._active_checkpoint = _golem.checkpoint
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


func _until(condition: Callable, seconds: float = 30.0) -> bool:
	for _i in roundi(60 * seconds):
		if condition.call():
			return true
		await physics_frame
	print("       waited in vain")
	return false


func _note(where: String) -> void:
	print("       %s at %.1f s" % [where, _level.level_timer.elapsed_time])


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1

## The big message on the screen; empty while there is none.
func _get_message() -> String:
	var label: Label = _level.get_node("Hud").get_node("%MessageLabel")
	return label.text if label.visible else ""
