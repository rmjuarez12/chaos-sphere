extends SceneTree
## Headless check for World 2's last stage: an avalanche to escape from, then
## the way down with the coins. A bot plays all of it three times: for the coins,
## with the shard, and in Time Attack. It may fall now and then and try again
## from the checkpoint, like a player, but not run out of HP. Also checks the
## opening scene, the music, and that waiting around gets the ball caught.
## Run: godot --headless --path . --script res://tests/test_ice_05.gd
## Also that the shard can't be seen from the way, and that Pip can't fly across
## the bends.
## Add "-- main", "-- shard" or "-- time" to play just one of them, or "-- chase",
## "-- wreck", "-- hidden", "-- fly_escape", "-- fly_slide" or "-- fly_calm" for the rest.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/ice_05.tscn"
const MOST_FALLS: int = 2
## New starts for a bot that got stuck or fell, before the run counts as failed.
const MOST_TRIES: int = 25

## Where Pip takes off, and the floors past the bend that he must not reach.
const FLY_FROM: Dictionary[String, Array] = {
	"fly_escape": [["JumpOne", ["BendOneEnd", "RunThree", "RunFour"]], ["LandOne", ["RunFour", "BigRun"]]],
	"fly_slide": [["RunFour", ["BendTwoOut", "BendTwoEnd", "LastSlide", "Kicker", "Haven", "CornerOne"]], ["BendOneEnd", ["BendTwoOut", "BendTwoEnd", "LastSlide"]]],
	"fly_calm": [["Overlook", ["Ridge", "Shelf", "ShelfEnd"]], ["CornerTwo", ["NeedleEnd", "LastFoot"]], ["FootThree", ["GoalPad"]]],
}

enum Way { MAIN, SHARD, TIME_ATTACK }

## Where the bot goes on the way down: piece, how far to the right and ahead on
## it, and how fast to roll through (0 = stop there first).
const FIRST_LEG: Array[Array] = [
	["Haven", 0.0, 16.0, 0.0], ["CornerOne", 0.0, 5.0, 0.0], ["SnowSteps", 0.0, 5.0, 4.0], ["IceField", 0.0, 4.0, 3.0],
	["IceField", -3.6, 8.0, 0.0], ["IceField", 0.0, 7.0, 0.0], ["IceField", 3.6, 8.0, 0.0], ["IceField", 3.0, 11.0, 0.0],
	["IceField", 1.0, 14.0, 3.5], ["ThinBA", 0.5, 0.0, 3.5], ["ThinBB", 0.0, 0.0, 3.5], ["ThinBC", 0.0, 0.0, 4.0],
	["Overlook", 0.0, 7.0, 4.0], ["RestTwo", 0.0, 4.0, 4.0], ["RestTwo", 0.0, 10.0, 0.0]]
const RIDGE: Array[Array] = [["CornerTwo", 0.0, 6.0, 0.0], ["Ridge", 0.0, 13.0, 4.0], ["Ridge", 0.0, 22.0, 4.0]]
## Down into the crevasse below the shelf, and back up.
const CREVASSE: Array[Array] = [
	["FootThree", 3.0, 2.0, 0.0], ["CaveCorner", 0.0, 2.2, 0.0], ["CaveRamp", 0.0, 5.0, 3.0], ["CaveTurn", 0.0, 2.3, 0.0],
	["ThinDA", 0.0, 0.0, 4.0], ["ThinDB", 0.0, 0.0, 4.0], ["CrevasseFloor", 0.0, 1.5, 0.0], ["CrevasseFloor", 0.0, 7.8, 0.0], ["CrevasseFloor", 0.0, 2.5, 0.0],
	["ThinDB", 0.0, 0.0, 4.0], ["ThinDA", 0.0, 0.0, 4.0], ["CaveTurn", 0.0, 2.3, 0.0], ["CaveRamp", 0.0, 4.0, 4.0], ["CaveCorner", 0.0, 2.2, 0.0],
	["FootThree", 3.0, 2.0, 0.0]]
const SECOND_LEG: Array[Array] = [
	["Shelf", -1.5, 3.5, 0.0], ["Shelf", -4.6, 7.0, 0.0], ["Shelf", 0.0, 7.0, 0.0], ["Shelf", 4.6, 9.0, 0.0],
	["Shelf", 1.0, 11.0, 0.0], ["Shelf", 1.2, 14.0, 0.0], ["ShelfEnd", 0.0, 2.0, 0.0], ["ShelfEnd", 0.0, 7.0, 4.0],
	["FootThree", 0.0, 5.0, 0.0]]
const LAST_LEG: Array[Array] = [
	["FootThree", 0.0, 5.0, 0.0], ["ThinCA", 0.2, 0.0, 4.0], ["ThinCB", 0.0, 0.0, 4.0], ["ThinCC", 0.0, 0.0, 4.0],
	["ThinCD", -0.6, 0.0, 4.0], ["Needle", 0.0, 2.0, 3.0], ["Needle", 0.0, 8.0, 3.0], ["Needle", 0.0, 14.0, 3.0],
	["NeedleEnd", 0.0, 7.0, 4.0], ["LastFoot", 0.0, 4.0, 5.0], ["LastFoot", 0.0, 9.0, 8.0], ["LastRun", 0.6, 7.0, 11.0],
	["LastRun", -0.6, 13.0, 13.0], ["LastKicker", 0.0, 4.9, 14.0], ["GoalPad", 0.0, 6.0, 12.0], ["GoalPad", -4.0, 17.0, 0.0], ["GoalPad", 4.0, 17.0, 0.0]]

var _failures: int = 0
var _level: Level
var _bot: StageBot
var _falls: int = 0
var _completed: int = 0
var _obstacles: Array[Node3D] = []
## Where it got to on the way down, to go on from there when a step took too long.
var _next_stop: int = 0
var _falls_before: int = -1


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var names: Array[String] = ["main", "shard", "time"]
	var chosen: Array[String] = names.filter(func(n: String) -> bool: return only.has(n))
	var only_chase: bool = only.has("chase")
	for way: String in names if only.is_empty() else chosen:
		# One bad bounce can cost a run here, so it gets a second try.
		if not await _play(names.find(way) as Way):
			print("       once more")
			_check(await _play(names.find(way) as Way), "clears it at the second try")
	if only.is_empty() or only_chase:
		await _test_opening()
		await _test_chase()
		await _test_camp()
	if only.is_empty() or only.has("wreck"):
		await _test_wreckage()
		await _test_flying_past()
	if only.is_empty() or only.has("hidden"):
		await _test_hidden()
	for part: String in FLY_FROM:
		if only.is_empty() or only.has(part):
			await _test_flying(FLY_FROM[part])
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(way: Way) -> bool:
	print("  -- %s" % ["the main way", "with the shard", "Time Attack"][way])
	await _open(way == Way.TIME_ATTACK)
	if way == Way.TIME_ATTACK:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
	else:
		_check(_level.get_coins_total() == 12 and _level.has_shard(), "12 coins and a shard")
	var avalanche: Avalanche = _level.get_node("Avalanche")
	var tries: int = 0
	while _completed == 0 and _falls <= 8 and tries < MOST_TRIES:
		tries += 1
		if _level.state != Level.State.PLAYING:
			await _wait_until(func() -> bool: return _level.state in [Level.State.PLAYING, Level.State.GAME_OVER], 900)
			if _level.state != Level.State.PLAYING:
				break
			await _wait(2)  # the avalanche looks where the ball is now
		_bot = StageBot.new(_level, self)
		if not avalanche.has_escaped():
			await _escape(avalanche)
			if avalanche.has_escaped() and _level.state == Level.State.PLAYING:
				print("       escaped at %.1f s, %d falls" % [_level.level_timer.elapsed_time, _falls])
		else:
			await _climb_down(way)
	_bot.release()
	var has_cleared: bool = _completed == 1 and _level.coins_collected == _level.get_coins_total() and _falls <= MOST_FALLS
	var timer: LevelTimer = _level.level_timer
	if way != Way.TIME_ATTACK and _completed > 0:
		print("       with %.1f s of %.0f s left" % [timer.time_remaining, timer.time_limit])
	if way == Way.SHARD:
		has_cleared = has_cleared and _level.is_shard_obtained()
	print("  %s cleared with %d coins, %d falls, %d damage, at %.1f s" % ["ok  " if has_cleared else "not", _level.coins_collected, _falls, _level.damage_taken, _level.level_timer.elapsed_time])
	await _close()
	return has_cleared


func _open(time_attack: bool, with_opening: bool = false, with_finale: bool = false) -> void:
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
	if not with_finale:
		var finale: ChaseFinale = _level.get_node("ChaseFinale")
		finale.dialogue = null
		finale.duration = 0.1
	_falls = 0
	_falls_before = -1
	_completed = 0
	_level.ball_fell_out.connect(func() -> void: _falls += 1)
	_level.level_completed.connect(func() -> void: _completed += 1)
	root.add_child(_level)
	_obstacles.assign(_level.find_children("*", "Bumper", true, false))
	if not with_opening:
		await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 200)


func _close() -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


## Down to the far side of the crevasse, or until it falls.
func _escape(avalanche: Avalanche) -> void:
	var falls: int = _falls
	var way: Curve3D = avalanche.way
	var end: float = way.get_baked_length() - avalanche.plunge
	await _bot.follow(func() -> Vector3: return _look_ahead(way, end), func() -> bool: return _falls > falls or avalanche.has_escaped())
	if _falls == falls:
		await _bot.dash(_at("Haven", 0.0, 6.0), 12.0)
	_bot.release()


## From the last checkpoint to the goal, or until it falls.
func _climb_down(way: Way) -> void:
	var stops: Array[Array] = []
	var is_past_first: bool = _level.ball.global_position.y < _at("Overlook", 0.0, 0.0).y - 4.0
	if not is_past_first:
		stops.append_array(FIRST_LEG)
	stops.append_array(RIDGE)
	stops.append_array(SECOND_LEG)
	if way == Way.SHARD and not _is_shard_taken():
		stops.append_array(CREVASSE)
	stops.append_array(LAST_LEG)
	var falls: int = _falls
	if falls != _falls_before:
		_next_stop = 0
		_falls_before = falls
	for i in range(_next_stop, stops.size()):
		var stop: Array = stops[i]
		_next_stop = i
		if _falls > falls or _completed > 0 or _level.state != Level.State.PLAYING:
			return
		var point: Vector3 = _at(stop[0], stop[1], stop[2])
		if stop[0] in ["Overlook", "ShelfEnd", "NeedleEnd"]:
			await _go_back_for_coins({"Overlook": 1, "ShelfEnd": 2, "NeedleEnd": 3}[stop[0]])
		if stop[3] > 0.0:
			await _bot.dash(point, stop[3])
		else:
			await _walk(point)
		if _bot._stuck:
			# Once more from the place before, instead of leaving out all that follows.
			_next_stop = maxi(i - 1, 0)
			return
	await _bot.go((_level.get_node("Goal") as Node3D).global_position)
	_bot.release()


## To a point and stop there, round whatever hurts in between.
func _walk(point: Vector3) -> void:
	var falls: int = _falls
	await _bot.follow(func() -> Vector3: return _way_round(point),
		func() -> bool: return _falls > falls or ((point - _level.ball.global_position) * Vector3(1, 0, 1)).length() < 0.7)


func _way_round(point: Vector3) -> Vector3:
	var ball: Vector3 = _level.ball.global_position
	var nearest: float = INF
	var aim: Vector3 = point
	for obstacle: Node3D in _obstacles:
		var offset: Vector3 = (obstacle.global_position - ball) * Vector3(1, 0, 1)
		var on_line: Vector3 = Geometry3D.get_closest_point_to_segment(obstacle.global_position, ball, point)
		var aside: Vector3 = (on_line - obstacle.global_position) * Vector3(1, 0, 1)
		if absf(obstacle.global_position.y - ball.y) > 2.0 or aside.length() > 1.7 or offset.length() > nearest or offset.length() > 6.0:
			continue
		nearest = offset.length()
		var across: Vector3 = offset.cross(Vector3.UP).normalized()
		var side: float = -1.0 if across.dot(aside) < 0.0 else 1.0
		if not _has_floor(obstacle.global_position + across * side * 2.4):
			side = -side
		aim = obstacle.global_position + across * side * 2.3
	return aim


## The gate here stays closed until every coin of the section is there.
func _go_back_for_coins(section: int) -> void:
	for coin: Node in _level.get_node("Coins/Section%d" % section).get_children():
		if _level.get_coins_total() == 0 or coin.is_queued_for_deletion() or (coin as Coin).is_collected:
			continue
		var from: Vector3 = _level.ball.global_position
		print("       back for %s" % coin.name)
		await _bot.settle(from)
		for _i in 200:  # thin ice needs a moment to freeze over
			await physics_frame
		await _walk((coin as Coin).global_position)
		await _walk(from)


## On a stage piece: metres to the right, metres ahead.
func _at(piece: String, right: float, ahead: float) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).to_global(Vector3(right, 0.0, -ahead))


## Where to steer in the escape: further ahead the faster it is, past what hurts.
func _look_ahead(way: Curve3D, end: float) -> Vector3:
	var ball: Vector3 = _level.ball.global_position
	var at: float = way.get_closest_offset(ball)
	var pace: float = (_level.ball.linear_velocity * Vector3(1, 0, 1)).length()
	var next: float = minf(at + 4.0 + pace * 0.5, end)
	var place: Vector3 = way.sample_baked(next)
	var heading: Vector3 = way.sample_baked(minf(next + 1.0, end)) - way.sample_baked(maxf(next - 1.0, 0.0))
	var across: Vector3 = heading.cross(Vector3.UP).normalized()
	var turn: float = ((way.sample_baked(minf(at + 1.0, end)) - way.sample_baked(maxf(at - 1.0, 0.0))) * Vector3(1, 0, 1)).angle_to(heading * Vector3(1, 0, 1))
	_bot.speed = (13.0 if at > end - 26.0 else 9.5) - minf(turn * 3.0, 2.0)
	var best: Vector3 = place
	var least: float = INF
	var has_floor: bool = _has_floor(place)
	for side: float in [0.0, -1.0, 1.0, -2.0, 2.0, -3.0, 3.0]:
		var to: Vector3 = place + across * side
		if has_floor and not _has_floor(to + across * signf(side) * 0.7):
			continue
		var cost: float = absf(side) * 0.3 + _danger(ball, to)
		if cost < least:
			least = cost
			best = to
	# Never slower for being close to it.
	var offset: Vector3 = (best - ball) * Vector3(1, 0, 1)
	return ball + offset.normalized() * maxf(offset.length(), 7.0)


func _has_floor(place: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 1.5, place + Vector3.DOWN * 2.0, StagePiece.STAGE_LAYER)
	return not _level.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## How close the straight line there comes to a bumper or an icicle.
func _danger(from: Vector3, to: Vector3) -> float:
	var cost: float = 0.0
	for obstacle: Node3D in _obstacles:
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(obstacle.global_position, from, to + (to - from).normalized() * 2.0)
		var away: Vector3 = obstacle.global_position - near
		if absf(away.y) < 3.0:
			cost += maxf(1.7 - (away * Vector3(1, 0, 1)).length(), 0.0) * 8.0
	return cost


func _test_opening() -> void:
	print("  -- the opening scene")
	var music: GameMusic = root.get_node("MusicAudio")
	await _open(false, true)
	var opening: AvalancheIntro = _level.start_sequence
	var avalanche: Avalanche = _level.get_node("Avalanche")
	var box: DialogueBox = opening.dialogue
	_check(await _wait_until(func() -> bool: return box.is_open, 300), "a message at the summit")
	_check(not avalanche.is_moving and music.current_track == GameMusic.Track.NONE and _level.ball.visible, "all quiet")
	box.close()
	_check(await _wait_until(func() -> bool: return avalanche.is_moving, 200), "then the snow breaks loose")
	_check(_level.state == Level.State.STARTING and music.current_track == GameMusic.Track.CHASE, "with the chase music")
	_check(await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 400), "and play begins")
	_check(avalanche.get_lead() > 15.0 and avalanche.get_lead() < 45.0 and _falls == 0, "with the avalanche %.0f m behind" % avalanche.get_lead())
	await _close()

	await _open(false, true)
	opening = _level.start_sequence
	box = opening.dialogue
	await _wait_until(func() -> bool: return box.is_open, 300)
	box.close()
	await _wait(5)
	opening.skip()
	_check(await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 10), "it can be skipped")
	await _wait(5)
	_check((_level.get_node("Avalanche") as Avalanche).is_moving and music.current_track == GameMusic.Track.CHASE, "and the avalanche still comes")
	await _close()


func _test_chase() -> void:
	print("  -- the avalanche")
	var music: GameMusic = root.get_node("MusicAudio")
	await _open(false, false, true)
	var avalanche: Avalanche = _level.get_node("Avalanche")
	await _wait(5)
	_check(avalanche.is_moving, "sets off when play begins")
	var icicle: FallingIcicle = _level.get_node("Stage/Icicle1")
	icicle.come_loose()
	await _wait(20)
	_check(not icicle.has_landed, "an icicle's shadow warns first")
	_check(await _wait_until(func() -> bool: return icicle.has_landed, 60), "then it crashes down")
	var thin: ThinIce = _level.get_node("Stage/ThinAA")
	thin.call("_break")
	_check(await _wait_until(func() -> bool: return _falls == 1, 1800) and avalanche.has_caught, "catches a ball that dawdles")
	_check(_get_message() == "CAUGHT!", "the message says so")
	await _wait_until(func() -> bool: return _level.state in [Level.State.STARTING, Level.State.PLAYING] and not avalanche.is_moving, 600)
	_check(avalanche.front == avalanche.start_front and not avalanche.has_caught, "back at the top for the respawn")
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 600)
	_check(not icicle.has_landed and not thin.is_broken and thin.get_crack_step() == 0, "the icicle is up there again, the thin ice whole")
	await _wait(5)
	_check(avalanche.is_moving and music.current_track == GameMusic.Track.CHASE, "and here it comes again")
	# Across the crevasse.
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, _at("Haven", 0.0, 13.0) + Vector3.UP * 0.6))
	await _level.ball.teleported
	await _wait(30)
	_level.ball.linear_velocity = Vector3(0.0, 0.0, -4.0)
	await _wait_until(_level.has_reached_checkpoint, 120)
	await _test_finale(avalanche)
	await _wait(300)
	_check(_falls == 1 and _level.has_reached_checkpoint(), "the far side is safe")
	_check(not avalanche.has_caught and music.current_track == GameMusic.Track.STAGE, "with the stage's own music again")
	await _close()


## How many wrecks are (not) as they should be, for those between two places along the way.
func _count_wrecks(wreckage: Wreckage, from: float, to: float, should_be_wrecked: bool) -> Vector2i:
	var right: int = 0
	var wrong: int = 0
	for wreck: Wreckage.Wreck in wreckage._wrecks:
		if wreck.place < from or wreck.place >= to:
			continue
		var is_wrecked: bool
		if wreck.is_debris:
			is_wrecked = wreck.thing.visible
		elif wreck.is_gone:
			is_wrecked = not wreck.thing.visible
		else:
			is_wrecked = not wreck.thing.transform.is_equal_approx(wreck.home)
		if wreck.thing is CollisionObject3D and wreck.layer > 0:
			# What is there is solid, what isn't there isn't.
			is_wrecked = is_wrecked and ((wreck.thing as CollisionObject3D).collision_layer > 0) != wreck.is_gone
		if is_wrecked == should_be_wrecked:
			right += 1
		else:
			wrong += 1
	return Vector2i(right, wrong)


func _test_wreckage() -> void:
	print("  -- what it leaves behind")
	await _open(false)
	var avalanche: Avalanche = _level.get_node("Avalanche")
	var wreckage: Wreckage = _level.get_node("Wreckage")
	await _wait(5)
	var counts: Vector2i = _count_wrecks(wreckage, avalanche.front, INF, false)
	_check(counts.x > 150 and counts.y == 0, "all whole at first (%d, not %d)" % [counts.x, counts.y])
	# The ball waits far ahead, where it's not caught for a while.
	_check(await _wait_until(func() -> bool: return avalanche.front > 56.0, 900), "the avalanche comes down")
	await _wait(2)
	var ahead: Vector2i = _count_wrecks(wreckage, avalanche.front + 0.5, INF, false)
	var behind: Vector2i = _count_wrecks(wreckage, 0.0, avalanche.front - Wreckage.FALL_WAY - 0.5, true)
	_check(ahead.x > 100 and ahead.y == 0, "nothing ahead of it changes (%d, not %d)" % [ahead.x, ahead.y])
	_check(behind.x > 10 and behind.y == 0, "all behind it is wrecked (%d, not %d)" % [behind.x, behind.y])
	_check(await _wait_until(func() -> bool: return _falls == 1, 1800), "(caught)")
	await _wait_until(func() -> bool: return not avalanche.is_moving, 600)
	await _wait(3)
	counts = _count_wrecks(wreckage, avalanche.front, INF, false)
	_check(counts.y == 0, "whole again for the respawn (not %d)" % counts.y)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 600)
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, _at("Haven", 0.0, 13.0) + Vector3.UP * 0.6))
	await _level.ball.teleported
	await _wait(30)
	_level.ball.linear_velocity = Vector3(0.0, 0.0, -4.0)
	await _wait_until(_level.has_reached_checkpoint, 120)
	_check(await _wait_until(func() -> bool: return avalanche.has_escaped() and not avalanche.is_moving, 1800), "escaped")
	await _wait(3)
	counts = _count_wrecks(wreckage, 0.0, INF, true)
	_check(counts.x > 150 and counts.y == 0, "everything is wrecked (%d, not %d)" % [counts.x, counts.y])
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, _at("Haven", 0.0, 13.0) + Vector3(20.0, -25.0, 0.0)))
	_check(await _wait_until(func() -> bool: return _falls == 2, 900), "(a fall after the checkpoint)")
	_check(_get_message() == "FALL OUT", "the message says so")
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 600)
	await _wait(5)
	counts = _count_wrecks(wreckage, 0.0, INF, true)
	_check(counts.y == 0, "and it stays that way (not %d)" % counts.y)
	await _close()


## A ball that is fast enough flies high over the checkpoint's line.
func _test_flying_past() -> void:
	print("  -- flying past the checkpoint")
	await _open(false, false, true)
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, _at("Haven", 0.0, 4.0) + Vector3.UP * 14.0))
	await _level.ball.teleported
	_level.ball.linear_velocity = Vector3(0.0, 0.0, -30.0)
	var finale: ChaseFinale = _level.get_node("ChaseFinale")
	_check(await _wait_until(func() -> bool: return finale.dialogue.is_open, 90), "it still counts, and the look back begins")
	finale.dialogue.close()
	_check(await _wait_until(func() -> bool: return finale.is_playing, 10), "with the avalanche")
	_check(await _wait_until(func() -> bool: return not finale.is_playing, 600) and not paused, "and play goes on")
	await _close()


func _test_finale(avalanche: Avalanche) -> void:
	var finale: ChaseFinale = _level.get_node("ChaseFinale")
	var heading: float = _level.camera_rig.global_rotation.y
	_check(await _wait_until(func() -> bool: return finale.dialogue.is_open, 10) and paused, "a message at the checkpoint, game paused")
	var place: Vector3 = _level.ball.global_position
	finale.dialogue.close()
	_check(await _wait_until(func() -> bool: return finale.is_playing, 10), "then a look back")
	var edge: float = avalanche.way.get_baked_length() - avalanche.plunge
	_check(avalanche.is_moving and avalanche.front < edge and not (_level.get_node("Hud") as CanvasLayer).visible, "at the snow coming to the edge")
	_check(await _wait_until(func() -> bool: return not finale.is_playing, 600) and avalanche.front > edge + 10.0, "until it has poured into the abyss")
	_check(not paused and _level.ball.global_position.distance_to(place) < 0.3, "and play goes on from the same place")
	_check(_level.camera_rig.get_view().origin.distance_to(_level.ball.global_position) < 8.0 and absf(angle_difference(_level.camera_rig.global_rotation.y, heading)) < 0.1, "with the camera back behind the ball")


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


func _is_shard_taken() -> bool:
	var shard: Node = _level.get_node_or_null("StarShard")
	return _level.shard_held or shard == null or shard.is_queued_for_deletion()


## The avalanche takes the last camp along, and a respawn puts it back.
func _test_camp() -> void:
	print("  -- the camp at the top")
	await _open(false)
	var avalanche: Avalanche = _level.get_node("Avalanche")
	var camp: SweptAway = _level.get_node("LastCamp")
	var tents: Array[Node3D] = []
	var homes: Array[Transform3D] = []
	for thing: Node3D in camp.get_children():
		if thing.global_position.z > 20.0:
			tents.append(thing)
			homes.append(thing.global_transform)
	_check(tents.size() > 15 and tents.all(func(t: Node3D) -> bool: return t.visible and (t as CollisionObject3D).collision_layer > 0), "%d things stand there" % tents.size())
	_check(await _wait_until(func() -> bool: return avalanche.front > 62.0, 900), "the avalanche comes through")
	_check(tents.all(func(t: Node3D) -> bool: return not t.visible and (t as CollisionObject3D).collision_layer == 0), "and takes it all along")
	_check(await _wait_until(func() -> bool: return _falls == 1, 1800), "(caught)")
	await _wait_until(func() -> bool: return not avalanche.is_moving, 600)
	await _wait(3)
	var are_back: bool = true
	for i: int in tents.size():
		are_back = are_back and tents[i].visible and tents[i].global_transform.is_equal_approx(homes[i])
	_check(are_back, "back in its place for the respawn")
	await _close()


## Neither from the floors before it nor from the ones after it.
func _test_hidden() -> void:
	print("  -- the shard's hiding place")
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for piece: String in ["Haven", "CornerOne", "IceField", "Overlook", "RestTwo", "CornerTwo", "Ridge", "Shelf", "ShelfEnd", "FootThree", "CaveOut", "CaveCorner", "Needle", "NeedleEnd", "LastFoot", "GoalPad"]:
		var floor_piece: Node3D = _level.get_node("Stage/" + piece)
		var is_hidden: bool = true
		for across: float in [-0.4, 0.0, 0.4]:
			for along: float in [0.1, 0.5, 0.9]:
				for height: float in [0.5, 3.3]:
					var from: Vector3 = floor_piece.to_global(Vector3(across * floor_piece.get("width"), height, -along * floor_piece.get("length")))
					var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
					if _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
						is_hidden = false
						print("       seen from %s" % from)
		_check(is_hidden, "no shard to be seen from %s" % piece)
	await _close()


func _test_flying(routes: Array) -> void:
	print("  -- Pip")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	var avalanche: Avalanche = _level.get_node("Avalanche")
	avalanche.process_mode = Node.PROCESS_MODE_DISABLED
	var bot := StageBot.new(_level, self)
	for route: Array in routes:
		var pad: Node3D = _level.get_node("Stage/" + route[0])
		var from: Vector3 = pad.to_global(Vector3(0.0, 0.0, -float(pad.get("length")) * 0.5))
		var reached: PackedStringArray = []
		for piece: String in route[1]:
			var target: Node3D = _level.get_node("Stage/" + piece)
			for share: float in [0.1, 0.5, 0.9]:
				for start: Vector3 in [from, pad.to_global(Vector3(0.0, 0.0, -float(pad.get("length")) * 0.85))]:
					var landed: Vector3 = await bot.fly(start, target.to_global(Vector3(0.0, 0.0, -float(target.get("length")) * share)), 0.0, 45.0)
					if landed != Vector3.INF and _is_above_any(landed, route[1]):
						reached.append("%s towards %s (%s)" % [landed, piece, start])
		for place: String in reached:
			print("       from %s he lands at %s" % [route[0], place])
		_check(reached.is_empty(), "Pip can't fly from %s to %s" % [route[0], ", ".join(route[1])])
	progress.selected_character = chosen
	bot.release()
	await _close()


func _is_above_any(place: Vector3, pieces: Array) -> bool:
	return pieces.any(func(piece: String) -> bool:
		var target: Node3D = _level.get_node("Stage/" + piece)
		var local: Vector3 = target.to_local(place)
		var length: float = target.get("length")
		return local.y > -length * 0.35 and local.y < 3.0 and absf(local.x) < float(target.get("width")) * 0.5 + 0.6 and local.z < 0.6 and local.z > -length - 0.6)

## The big message on the screen; empty while there is none.
func _get_message() -> String:
	var label: Label = _level.get_node("Hud").get_node("%MessageLabel")
	return label.text if label.visible else ""
