extends SceneTree
## Headless check for World 4's fourth stage: up the inside of a chimney, on lifts
## of lava, past a wheel of fire. A bot clears it three times without falling into
## the lava or getting burned: with every coin, by way of the shard, and in Time
## Attack. Also checks the ways back for a coin left behind, and that Pip can't
## fly past the next floor.
## Run: godot --headless --path . --script res://tests/test_volcano_04.gd
## Add "-- coins", "-- shard", "-- time", "-- back", "-- hidden", "-- fly" or
## "-- geysers" to run just one of them, and a name after the last two to try just
## that place ("-- fly LedgeA").

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/volcano_04.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

var _failures: int = 0
var _level: Level
var _bot: StageBot


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var names: Array[String] = ["coins", "shard", "time"]
	var chosen: Array[String] = names.filter(func(n: String) -> bool: return only.has(n))
	var plays_all: bool = chosen.is_empty() and not only.has("back") and not only.has("hidden") and not only.has("fly") and not only.has("geysers")
	for way: String in names if plays_all else chosen:
		await _play(names.find(way) as Way)
	if plays_all or only.has("back"):
		await _test_way_back()
	if plays_all or only.has("hidden"):
		await _test_hidden()
	if plays_all or only.has("fly"):
		await _test_flying()
	if plays_all or only.has("geysers"):
		await _test_flying_from_geysers()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(way: Way) -> void:
	print("  -- %s" % ["every coin", "with the shard", "Time Attack"][way])
	var is_time_attack: bool = way == Way.TIME_ATTACK
	await _open(is_time_attack)
	if is_time_attack:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
	else:
		var gate: SectionGate = _level.get_node("Stage/Gate")
		_check(_level.get_coins_total() == 15 and _level.has_shard(), "15 coins and a shard")
		_check(not gate.is_open and gate.section.get_child_count() == 8 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "8 coins open the gate before the checkpoint")
	if way == Way.COINS:
		_check_columns()
	await _over_the_lava(way)
	_note("wheel")
	await _around_the_wheel(way)
	_note("gate")
	if not is_time_attack:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	await _up_the_stairs(way)
	_note("rim")
	await _to_the_goal(way)
	_bot.release()
	_note("goal")
	_check(_bot.falls == 0, "bot never falls out")
	_check(_level.damage_taken == 0, "or gets hurt (%d damage)" % _level.damage_taken)
	_check(_bot.completed == 1 and _level.coins_collected == _level.get_coins_total(), "bot clears the stage (%d coins)%s" % [_level.coins_collected, _missed_coins()])
	if way == Way.SHARD:
		_check(_level.is_shard_obtained(), "shard secured")
	if not is_time_attack:
		var timer: LevelTimer = _level.level_timer
		_check(timer.time_remaining > timer.time_limit * 0.35, "with time to spare (%.0f of %.0f s)" % [timer.time_remaining, timer.time_limit])
	await _close()


## The lava under each lift has to come out of a pool or a floor, not out of thin air.
func _check_columns() -> void:
	var loose: Array[StringName] = []
	for lift: Node in _level.get_node("Stage").find_children("Lift*", "AnimatableBody3D", true, false):
		var from: Vector3 = (lift as LavaLift).rest_transform.origin + Vector3.DOWN * (lift as LavaLift).depth
		var is_rooted: bool = false
		for pool: Node in _level.get_node("Stage").find_children("*", "Node3D", true, false):
			if pool is LavaPool:
				var offset: Vector3 = ((pool as LavaPool).global_position - from).abs()
				var above: float = (pool as LavaPool).global_position.y - from.y
				var is_inside: bool = offset.x < (pool as LavaPool).size.x * 0.5 and offset.z < (pool as LavaPool).size.y * 0.5
				is_rooted = is_rooted or (is_inside and above > 0.0 and above < 2.0)
		var floor_below := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.1, from + Vector3.DOWN * 0.1, StagePiece.STAGE_LAYER, [(lift as LavaLift).get_rid()])
		floor_below.hit_from_inside = true
		if not is_rooted and _level.get_world_3d().direct_space_state.intersect_ray(floor_below).is_empty():
			loose.append(lift.name)
	_check(loose.is_empty(), "every lift's column comes out of the lava or the floor %s" % [loose])


func _over_the_lava(way: Way) -> void:
	await _ride_lift("LiftA", _at("StartPad", -3.0, 18.4))
	await _bot.go(_coin(1, _at("LedgeA", 0.0, 2.6)))
	await _past_wall_jet("LedgeA", "JetA", _at("LedgeA", 0.0, 3.6))
	await _past_wall_jet("LedgeA", "JetB", _at("LedgeA", 0.0, 8.0))
	if way != Way.TIME_ATTACK:
		await _bot.go(_coin(2, _at("LedgeA", 0.0, 12.5)))
		await _bot.go(_coin(3, _at("LedgeB", -3.0, 4.0)))
	await _ride_stairs("LiftB", "LiftC", _at("LedgeB", 5.2, 3.0))
	await _bot.go(_at("LedgeCFar", -0.3, 2.6))
	var before: Vector3 = _at("LedgeCFar", 0.0, 0.6)
	await _bot.go(before)
	await _bot.wait_at(before, func() -> bool: return _jet("JetC").get_time_to_fire() > 2.0)
	await _bot.go(_coin(4, _at("LedgeC", 0.0, 6.4)))
	await _bot.wait_at(_level.ball.global_position, func() -> bool: return _jet("JetD").get_time_to_fire() > 2.0)
	await _bot.go(_coin(5, _at("LedgeC", 0.0, 1.1)))
	await _ride_geyser("GeyserA", "WheelFloorNear")


## Through the furnace that went out: up on a lift, past a jet, and over on a lift
## that only comes by now and then. It leads nowhere else.
func _fetch_the_shard() -> void:
	await _bot.go(_at("DoorStep", 0.0, -3.0))
	await _ride_lift("LiftS", _at("DoorStep", 0.0, 4.2))
	await _past_wall_jet("LedgeS", "JetS", _at("LedgeS", 0.0, 2.2))
	await _bot.go(_at("LedgeS", 0.0, 9.4))
	await _over_on_lift("LiftT", _at("LedgeS", -0.6, 9.4))
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "the shard is in the cold furnace")
	await _over_on_lift("LiftT", _at("ShardPad", 0.0, 1.0))
	await _bot.go(_at("LedgeS", 0.0, 9.4))
	await _bot.wait_at(_at("LedgeS", 0.0, 8.6), func() -> bool: return _jet("JetS").get_time_to_fire() > 1.9)
	await _bot.go(_at("LedgeS", 0.0, 2.0))
	await _ride_lift_down("LiftS", _at("LedgeS", -0.6, 1.8))
	await _bot.go(_at("DoorStep", 0.0, 2.0))
	await _bot.go(_at("DoorStep", 0.0, -3.0))
	_check(_bot.falls == 0 and absf(_level.ball.global_position.y - _at("WheelFloor", 0.0).y) < 1.0, "and there's a way back out")


## Gets on while it's at the top, and off again the next time it's up there.
func _over_on_lift(lift: String, from: Vector3) -> void:
	await _ride_lift_down(lift, from)
	await _bot.ride(_piece(lift), func() -> bool: return _share(lift) > 0.98)


## Behind a flame and around with the wheel, always at the same distance to it.
func _around_the_wheel(way: Way) -> void:
	var hub: Vector3 = _piece("FireWheel").global_position
	var start: Vector3 = hub + Vector3(0.0, 0.0, 9.6)
	if way != Way.TIME_ATTACK:
		await _bot.go(hub + Vector3(-9.0, 0.0, 7.4))
		await _bot.go(_coin(6, start))
		await _bot.go(hub + Vector3(-9.0, 0.0, 7.4))
	await _go_around("FireWheel", start, 5.4, hub + Vector3(0.0, 0.0, -9.8))
	if way != Way.TIME_ATTACK:
		await _bot.go(_coin(8, hub + Vector3(0.0, 0.0, -9.8)))
		if way == Way.SHARD:
			await _fetch_the_shard()
			await _bot.go(hub + Vector3(9.4, 0.0, -9.8))  # out of the wheel's reach
			await _bot.go(hub + Vector3(0.0, 0.0, -9.8))
	await _ride_lift("LiftD", _piece("LiftD").global_position * Vector3(1.0, 0.0, 1.0) + Vector3(3.4, hub.y, 0.0))
	await _bot.go(_at("LedgeD", -8.6, 3.0))


## Waits out of reach for a flame to pass, follows it around and leaves on the way
## to a place out of reach on the other side.
func _go_around(wheel_name: String, start: Vector3, distance: float, exit: Vector3) -> void:
	var wheel: FireWheel = _piece(wheel_name) as FireWheel
	var hub: Vector3 = wheel.global_position
	var entry: float = _place_around(wheel, start)
	await _bot.go(start)
	await _bot.wait_at(start, func() -> bool: return _angle_behind_flame(wheel, entry) > 20.0 and _angle_behind_flame(wheel, entry) < 35.0)
	await _bot.go(hub + ((start - hub) * Vector3(1.0, 0.0, 1.0)).normalized() * (distance + 0.2))
	await _bot.follow(func() -> Vector3: return hub + Vector3(sin(_lead(wheel)), 0.0, cos(_lead(wheel))) * distance,
		func() -> bool: return absf(angle_difference(_place_around(wheel, _level.ball.global_position), _place_around(wheel, exit))) < 0.6)
	await _bot.go(exit)


## Angles around a wheel, seen from above: 0 = toward the entrance, growing to the right.
func _place_around(wheel: FireWheel, at: Vector3) -> float:
	var from_hub: Vector3 = at - wheel.global_position
	return atan2(from_hub.x, from_hub.z)


## In degrees behind the flame that passed last, whichever way the wheel turns.
func _angle_behind_flame(wheel: FireWheel, place: float) -> float:
	var flame: Vector3 = wheel.global_basis.x
	return fposmod(rad_to_deg(atan2(flame.x, flame.z) - place) * signf(wheel.degrees_per_second), 180.0)


## A place a little ahead of the ball on its way around, halfway between the flames.
func _lead(wheel: FireWheel) -> float:
	var place: float = _place_around(wheel, _level.ball.global_position)
	var behind: float = _angle_behind_flame(wheel, place)
	return place + deg_to_rad(clampf(32.0 + (behind - 80.0) * 0.6, 8.0, 50.0)) * signf(wheel.degrees_per_second)


func _up_the_stairs(way: Way) -> void:
	await _through(_at("LedgeD", 1.0, 3.0))
	await _bot.go(_coin(9, _at("LedgeD", 3.0, 3.0)))
	await _ride_geyser("GeyserB", "LandingC")
	await _bot.go(_coin(10, _at("LandingC", -1.7, 1.6)))
	await _ride_stairs("LiftE", "LiftF", _at("LandingC", _across("LandingC", _piece("LiftE").global_position), 1.2))
	await _bot.go(_at("LedgeE", 0.0, 7.3))
	if way != Way.TIME_ATTACK:
		await _bot.wait_at(_at("LedgeE", 2.9, 7.4), func() -> bool: return _jet("JetF").get_time_to_fire() > 2.0)
		await _bot.go(_coin(11, _at("LedgeE", 2.9, 1.5)))
		await _bot.wait_at(_coin(11, _at("LedgeE", 2.9, 1.4)), func() -> bool: return _jet("JetF").get_time_to_fire() > 2.0)
		await _bot.go(_at("LedgeE", 2.9, 7.4))
	await _bot.go(_coin(12, _at("LedgeE", -3.4, 6.6)))
	await _bot.go(_at("LedgeE", -3.5, 6.0))
	await _ride_stairs("LiftG", "LiftH", _at("LedgeE", -3.6, _along("LedgeE", "LiftG") + 0.6))
	await _bot.go(_at("Rim", _across("Rim", _piece("LiftH").global_position), 1.2))


func _to_the_goal(way: Way) -> void:
	# The wheel turns clockwise here: to the left, along the far side and to the goal.
	var goal_side: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	var start: Vector3 = _at("Rim", _across("Rim", _piece("LiftH").global_position) - 2.3, 2.0)
	if way != Way.TIME_ATTACK:
		start = _coin(13, start)
	await _go_around("RimWheel", start, 4.4, _coin(15, goal_side) if way == Way.TIME_ATTACK else goal_side + Vector3(1.5, 0.0, 2.8))
	if way != Way.TIME_ATTACK:
		await _bot.go(_coin(15, goal_side))
		await _bot.go(goal_side + Vector3(1.6, 0.0, 3.4))  # along the rail, out of reach
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	await _bot.go(goal)


## Every coin left behind can still be reached: the lifts lead both ways, and the
## holes in the floors end above the ledge with the geyser.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(false)
	await _put_ball(_at("LedgeD", -8.6, 3.0) + Vector3.UP * 0.8)
	await _ride_lift_down("LiftD", _at("LedgeD", -8.9, 3.0))
	await _bot.go(_piece("LiftD").global_position + Vector3(4.0, 0.0, 0.0))
	_check(_bot.falls == 0 and absf(_level.ball.global_position.y - _at("WheelFloor", 0.0).y) < 1.0, "from the gate down to the wheel")
	await _put_ball(_piece("HoleFar").global_position + Vector3(6.2, 0.8, -1.5))
	await _bot.go(_level.ball.global_position)
	_level.ball.linear_velocity = Vector3(0.0, 7.0, 4.5)  # over the rail, as a bounce would
	await _bot.wait_at(_at("LedgeCPad", 0.5, 4.0), func() -> bool:
		return _level.ball.is_on_ground() and _level.ball.global_position.y < _at("LedgeC", 0.0).y + 1.0)
	_check(_bot.falls == 0, "through the hole down to the ledge under it")
	await _put_ball(_at("LedgeCFar", 0.0, 2.6) + Vector3.UP * 0.8)
	await _ride_lift_down("LiftC", _at("LedgeCFar", -1.2, 2.6))
	await _bot.ride(_piece("LiftB"), func() -> bool: return _share("LiftB") < 0.02)
	await _bot.go(_at("LedgeB", 3.0, 3.0))
	_check(_bot.falls == 0 and absf(_level.ball.global_position.y - _at("LedgeB", 0.0).y) < 1.0, "and down the stairs")
	await _put_ball(_at("LedgeA", 0.0, 2.2) + Vector3.UP * 0.8)
	await _ride_lift_down("LiftA", _at("LedgeA", 2.9, 2.2))
	await _bot.go(_at("StartPad", -3.0, 17.0))
	_check(_bot.falls == 0 and _level.ball.global_position.y < 1.0, "all the way to the start")
	await _test_waiting()
	await _close()


## Fire never reaches the places where a player has to stand and wait for a chance,
## and the wheel on the rim can't be passed out of its reach.
func _test_waiting() -> void:
	var landing: Vector3 = _at("Rim", _across("Rim", _piece("LiftH").global_position), 0.9)
	var places: Dictionary[String, Vector3] = {
		"where the last lift ends": landing,
		"at the coin behind the second jet": _coin(11, landing),
		"by the lift past the jets": _at("LedgeE", -3.6, _along("LedgeE", "LiftG") + 0.6),
		"by the coin between the jets": _coin(4, landing),
	}
	for place: String in places:
		await _put_ball(places[place] * Vector3(1.0, 0.0, 1.0) + Vector3.UP * (places[place].y + 1.0))
		var before: int = _level.damage_taken
		for _i in 270:  # longer than any of them takes to come around
			await _bot.wait_at(places[place], func() -> bool: return true)
			await physics_frame
			if _level.damage_taken > before:
				break
		_check(_level.damage_taken == before and _bot.falls == 0, "waiting %s is safe" % place)
	var wheel: FireWheel = _piece("RimWheel") as FireWheel
	var reach: float = absf((wheel.get_node("FlameA") as Node3D).position.x) + (wheel.get_node("FlameA") as FireJet).length
	var rim: NarrowBridge = _piece("Rim") as NarrowBridge
	var near: float = -rim.to_local(wheel.global_position).z
	_check(near - reach < 0.75 and rim.length - near - reach < 0.75, "no way past the wheel out of its reach")


func _test_hidden() -> void:
	print("  -- the shard's hiding place")
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for piece: String in ["StartPad", "LedgeA", "LedgeB", "LedgeCFar", "LedgeC", "LedgeCPad", "WheelFloor", "WheelFloorNear", "LedgeD", "LandingC", "LedgeE", "Rim", "DoorStep"]:
		var is_hidden: bool = true
		for across: float in [-0.45, 0.0, 0.45]:
			for along: float in [0.05, 0.5, 0.95]:
				for height: float in [0.5, 3.3]:
					var from: Vector3 = _at(piece, across * float(_piece(piece).get("width")), along * float(_piece(piece).get("length"))) + Vector3.UP * height
					var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
					if _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
						is_hidden = false
						print("       seen from %s" % from)
		_check(is_hidden, "no shard to be seen from %s" % piece)
	await _close()


## Pip leaves each place at speed, tilting all the way in any direction with the
## wind at the best moment, and rides each geyser the same way. He never
## gets past the next floor.
func _test_flying() -> void:
	print("  -- Pip flying")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	_level.fall_damage = 0  # it may land in the lava as often as it likes
	for jet: Node in _level.find_children("Jet*", "Area3D", true, false):
		jet.queue_free()  # only the layout counts here
	for geyser: Node in _level.find_children("Geyser*", "Area3D", true, false):
		geyser.queue_free()  # without their help
	for from: PackedStringArray in [["StartPad", "LedgeA"], ["LedgeA", "LedgeC"], ["LedgeB", "LedgeC"], ["LedgeC", "WheelFloor"], ["WheelFloorNear", "LedgeD"], ["LedgeD", "LandingC"], ["LandingC", "LedgeE"], ["LedgeE", "Rim"], ["DoorStep", "LedgeS"]] as Array[PackedStringArray]:
		if not _is_wanted(from[0]):
			continue
		var above: float = _at(from[1], 0.0).y
		var end := Vector3.ZERO
		var highest: float = -INF
		for turn in 12:
			for delay: float in [0.0, 0.4]:
				var flight: PackedVector3Array = await _fly(_at(from[0], 0.0, 3.0) + Vector3.UP * 0.7, TAU * turn / 12.0, delay)
				if flight[1].y > highest:
					highest = flight[1].y
					end = flight[1]
		_check(highest < above, "from %s he never gets up to %s (%s)" % [from[0], from[1], end])
	progress.selected_character = chosen
	await _close()


func _test_flying_from_geysers() -> void:
	print("  -- Pip flying off geysers")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	_level.fall_damage = 0  # it may land in the lava as often as it likes
	for jet: Node in _level.find_children("Jet*", "Area3D", true, false):
		jet.queue_free()  # only the layout counts here
	for from: PackedStringArray in [["GeyserA", "LedgeD"], ["GeyserB", "LedgeE"]] as Array[PackedStringArray]:
		if not _is_wanted(from[0]):
			continue
		var above: float = _at(from[1], 0.0).y if from[1] != "" else INF
		var highest: float = -INF
		var end: float = -INF
		var outside: int = 0
		for turn in 12:
			for delay: float in [0.0, 0.5, 0.9]:
				var flight: PackedVector3Array = await _fly(_piece(from[0]).global_position + Vector3.UP * 0.7, TAU * turn / 12.0, delay, _piece(from[0]) as Geyser)
				highest = maxf(highest, flight[0].y)
				if flight[1].y > above:
					print("       lands at %s" % flight[1])
				end = maxf(end, flight[1].y)
				if flight[1].y < _piece(from[0]).global_position.y - 10.0:
					print("       ends at %s" % flight[1])
					outside += 1
		_check(end < above and outside == 0, "from %s he stays below the next floor (up to %.1f m, landing at %.1f m)" % [from[0], highest, end])
	progress.selected_character = chosen
	await _close()


func _is_wanted(from: String) -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	return args.size() < 2 or args.has(from)


## The highest point of the flight, and where it ends. With a geyser, that throws it.
## Without one, it's over on a lift: from there on he goes up like everybody else.
func _fly(from: Vector3, heading: float, delay: float, geyser: Geyser = null) -> PackedVector3Array:
	var ball: Ball = _level.ball
	var tilt: Vector3 = Vector3.DOWN.rotated(Vector3.RIGHT.rotated(Vector3.UP, heading), deg_to_rad(23.0))
	_level.tilt_controller.input_enabled = false
	_press(false)
	ball.set_gravity_direction(Vector3.DOWN)
	ball.reset_to(Transform3D(Basis.IDENTITY, from))
	await ball.teleported
	((ball.get_node("Handling") as CharacterHandling).power).reset()
	if geyser != null:
		geyser._set_phase(Geyser.Phase.ERUPTING)
		geyser._time = geyser.calm_time + geyser.warning_time
		for _i in 60:
			if ball.linear_velocity.y > 10.0:
				break
			await physics_frame
	else:
		ball.linear_velocity = (tilt * Vector3(1.0, 0.0, 1.0)).normalized() * 14.0 + Vector3.UP
	var highest: Vector3 = ball.global_position
	var rested: int = 0  # brushing a wall doesn't count as landing
	for i in 400:
		if i == int(delay * 60.0) + 2:
			_press(true)
		ball.set_gravity_direction(tilt)
		await physics_frame
		if ball.global_position.y > highest.y:
			highest = ball.global_position
		rested = rested + 1 if ball.is_on_ground() else 0
		if geyser == null and rested > 0 and _is_on_lift():
			break
		if i > 70 and (rested > 12 or _level.state != Level.State.PLAYING):
			break
	_press(false)
	var end: Vector3 = ball.global_position
	for _i in 400:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	return [highest, end]


func _is_on_lift() -> bool:
	for lift: Node in _level.get_node("Stage").find_children("Lift*", "AnimatableBody3D", true, false):
		var offset: Vector3 = (lift as LavaLift).to_local(_level.ball.global_position)
		if absf(offset.x) < (lift as LavaLift).size.x * 0.5 and absf(offset.z) < (lift as LavaLift).size.y * 0.5 and absf(offset.y - 0.75) < 0.2:
			return true
	return false


## Gets on a lift at the bottom and stays on it to the top.
func _ride_lift(lift: String, from: Vector3) -> void:
	await _bot.go(from)
	await _wait_for_lift(lift, from, 0.0)
	await _bot.ride(_piece(lift), func() -> bool: return _share(lift) > 0.98)
	if lift == "LiftA":
		await _bot.go(_at("LedgeA", 1.0, 2.2))


func _ride_lift_down(lift: String, from: Vector3) -> void:
	await _bot.go(from)
	await _wait_for_lift(lift, from, 1.0)
	await _bot.ride(_piece(lift), func() -> bool: return _share(lift) < 0.02)


## Two lifts that take turns: the second is at the bottom when the first is at the top.
func _ride_stairs(first: String, second: String, from: Vector3) -> void:
	await _ride_lift(first, from)
	await _bot.ride(_piece(second), func() -> bool: return _share(second) > 0.98)


## Until it has just arrived at one end, for a full stop to get on.
func _wait_for_lift(lift: String, from: Vector3, end: float) -> void:
	await _bot.wait_at(from, func() -> bool: return absf(_share(lift) - end) > 0.1)
	await _bot.wait_at(from, func() -> bool: return absf(_share(lift) - end) < 0.02)


func _share(lift: String) -> float:
	return (_piece(lift) as LavaLift).get_height_share()


## Waits in a safe spot before the jet until there's time to get past.
func _past_wall_jet(ledge: String, jet: String, spot: Vector3) -> void:
	await _bot.go(spot)
	await _bot.wait_at(spot, func() -> bool: return _jet(jet).get_time_to_fire() > 1.9)
	await _bot.go(_at(ledge, _across(ledge, spot), _along(ledge, jet) + 2.0))


## Waits on the spring until it throws the ball, then steers it onto the floor above.
func _ride_geyser(geyser_name: String, floor_name: String) -> void:
	var geyser: Geyser = _level.get_node("Stage/" + geyser_name)
	await _bot.wait_at(geyser.global_position, func() -> bool: return _level.ball.linear_velocity.y > 10.0)
	var landing: Vector3 = geyser.global_transform * Vector3(0.0, 0.0, -geyser.carry)
	await _bot.wait_at(landing, func() -> bool: return _level.ball.is_on_ground() and _level.ball.linear_velocity.y < 1.0)
	_check(_level.ball.global_position.y > _at(floor_name, 0.0).y, "%s throws the ball onto %s" % [geyser_name, floor_name])


func _jet(jet: String) -> FireJet:
	return _level.get_node("Stage/" + jet) as FireJet


func _press(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"power"
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _open(time_attack: bool) -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = time_attack
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	_level.start_sequence = null
	_level.results_screen = null
	if not time_attack:
		_check("lifts" in _level.intro_dialogue.pages[0], "the intro explains the lifts")
	_level.intro_dialogue = null
	_level.time_attack_dialogue = null
	root.add_child(_level)
	for _i in 200:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	_bot = StageBot.new(_level, self)
	for part: Node in _level.get_node("Stage").find_children("*", "CollisionObject3D", true, false):
		if part.has_signal(&"burned"):
			part.connect(&"burned", func(ball: Ball) -> void: print("       burned by %s at %s" % [_level.get_path_to(part), ball.global_position]))
	_bot.speed = 6.5 if time_attack else 5.0


func _close() -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


func _put_ball(at: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _level.ball.teleported


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return ((a - b) * Vector3(1.0, 0.0, 1.0)).length()


## A place on a piece: how far to the right of its start, and how far along it.
func _at(piece: String, right: float, along: float = 0.0) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_transform * Vector3(right, 0.0, -along)


func _piece(piece: String) -> Node3D:
	return _level.get_node("Stage/" + piece) as Node3D


## How far to the right of a piece's middle a place is.
func _across(piece: String, place: Vector3) -> float:
	return _piece(piece).to_local(place).x


## How far along a piece another one is.
func _along(piece: String, other: String) -> float:
	return -_piece(piece).to_local(_piece(other).global_position).z


## Where a coin is, or the given place if there are none.
func _coin(number: int, otherwise: Vector3) -> Vector3:
	var coin := _level.get_node("Coins").find_child("Coin%d" % number, true, false) as Node3D
	return coin.global_position if coin != null and not coin.is_queued_for_deletion() else otherwise


func _through(point: Vector3) -> void:
	await _bot.dash(point, _bot.speed)


func _missed_coins() -> String:
	var missed: Array[Node] = _level.get_node("Coins").find_children("Coin*", "Area3D", true, false).filter(func(c: Node) -> bool:
		return c is Coin and not (c as Coin).is_collected)
	return "" if missed.is_empty() else " (missing %s)" % [missed.map(func(c: Node) -> StringName: return c.name)]


func _note(where: String) -> void:
	print("       %s at %.1f s" % [where, _level.level_timer.elapsed_time])


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
