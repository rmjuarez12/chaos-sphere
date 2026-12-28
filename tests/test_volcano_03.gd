extends SceneTree
## Headless check for World 3's third stage: up a river of lava, over sinking and
## drifting rocks and past lavafalls. A bot clears it three times without falling
## into the lava or getting burned: with every coin, by way of the shard, and in
## Time Attack. Also checks the ways back for a
## coin left behind, and that Pip can't fly past a lavafall.
## Run: godot --headless --path . --script res://tests/test_volcano_03.gd
## Add "-- coins", "-- shard", "-- time", "-- back", "-- hidden", "-- fly" or "-- geysers"
## to run just one of them, and after the last two where Pip starts, like "fly LedgeA",
## to try only that.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/volcano_03.tscn"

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
	var plays_all: bool = chosen.is_empty() and not only.has("back") and not only.has("fly") and not only.has("geysers") and not only.has("hidden")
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
		_check(_level.get_coins_total() == 16 and _level.has_shard(), "16 coins and a shard")
		_check(not gate.is_open and gate.section.get_child_count() == 8 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "8 coins open the gate before the checkpoint")
	await _up_the_first_fall(way)
	_note("canyon")
	await _through_the_canyon()
	_note("gate")
	if not is_time_attack:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	await _up_the_second_fall()
	_note("rapids")
	await _up_the_rapids()
	_note("spring")
	await _to_the_goal()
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


func _up_the_first_fall(way: Way) -> void:
	await _bot.go(_at("StartBank", 0.0, 7.5))
	for rock: String in ["RockA", "RockB", "RockC"]:
		await _hop(rock)
	await _past_twin_jets("IsletA", "JetA", 1.0, 5.2)
	await _bot.go(_coin(1, _at("IsletA", -1.5, 6.6)))
	await _bot.go(_coin(2, _at("IsletA", 0.0, 6.6)))
	await _board("FerryA", _at("IsletA", -1.6, 7.0))
	await _bot.ride(_piece("FerryA"), func() -> bool: return _drifted("FerryA") > 0.85)
	await _bot.go(_at("IsletB", 0.0, 1.5))
	await _bot.go(_coin(3, _at("IsletB", 0.0, 1.5)))
	await _ride_geyser("GeyserA", "LedgeA")
	await _bot.go(_coin(4, _at("LedgeA", 1.0, 7.5)))
	if way == Way.SHARD:
		await _fetch_the_shard()


func _through_the_canyon() -> void:
	var start: Vector3 = _at("ShoreB", 0.0, 3.0)
	await _bot.go(start)
	await _bot.wait_at(start, func() -> bool: return _jet("JetC").get_time_to_fire() > 2.3)
	for rock: String in ["RockD", "RockE", "RockF"]:
		await _hop(rock)
	await _bot.go(_coin(6, _at("IsletC", 1.4, 1.5)))
	await _bot.go(_coin(5, _at("IsletC", -3.0, 1.2)))
	await _bot.go(_at("IsletC", -2.0, 2.2))
	await _over_the_twin_ferries()
	await _bot.go(_coin(7, _at("IsletD", -3.0, 1.5)))
	await _bot.go(_coin(8, _at("IsletD", 4.0, 2.5)))
	await _bot.go(_at("GatePad", 0.0, -1.5))


## They drift together, wait side by side and part again.
func _over_the_twin_ferries() -> void:
	await _bot.go(_at("IsletC", _across("IsletC", _rest("FerryB")), 3.0))
	await _board("FerryB", _at("IsletC", _across("IsletC", _rest("FerryB")), 5.7))
	await _bot.ride(_piece("FerryB"), func() -> bool: return _drifted("FerryB") > 0.95)
	await _bot.dash(_at("IsletD", _across("IsletD", _piece("FerryC").global_position), 1.2), 5.0)


## Off the first ledge, around a lavafall and into the cave behind it, where a
## rock drifts to an islet with a jet and small rocks on. It leads nowhere else.
func _fetch_the_shard() -> void:
	await _bot.go(_at("LedgeSpur", 0.0, 1.9))
	await _hop("RockS1")
	await _bot.go(_at("RockS2", 0.0))  # slower: the way turns here
	await _bot.go(_at("BehindLedge", 0.0, 1.5))
	await _bot.go(_at("BehindLedge", 0.0, 4.0))
	await _bot.go(_at("CaveDoor", 0.0, 4.0))
	await _board("FerryS", _at("CaveDoor", 0.0, 8.9))
	await _bot.ride(_piece("FerryS"), func() -> bool: return _drifted("FerryS") > 0.95)
	await _bot.go(_at("IsletS", 0.0, 1.8))
	var spot: Vector3 = _at("IsletS", -2.7, 4.0)
	await _bot.go(spot)
	await _bot.wait_at(spot, func() -> bool: return _jet("JetS").get_time_to_fire() > 2.2)
	for rock: String in ["SmallS1", "SmallS2", "SmallS3"]:
		await _hop(rock)
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "the shard is in the cave behind the lavafall")
	spot = _at("ShardPad", 1.8, 0.9)
	await _bot.go(spot)
	await _bot.wait_at(spot, func() -> bool: return _jet("JetS").phase == FireJet.Phase.BURNING)
	await _bot.wait_at(spot, func() -> bool: return _jet("JetS").phase != FireJet.Phase.BURNING)
	for rock: String in ["SmallS3", "SmallS2", "SmallS1"]:
		await _hop(rock)
	await _bot.go(_at("IsletS", -1.5, 3.0))
	var edge: Vector3 = _at("IsletS", 0.0, 0.9)
	await _bot.go(edge)
	await _bot.wait_at(edge, func() -> bool: return _drifted("FerryS") < 0.5)
	await _bot.wait_at(edge, func() -> bool: return _drifted("FerryS") > 0.97)
	await _bot.ride(_piece("FerryS"), func() -> bool: return _drifted("FerryS") < 0.04)
	await _bot.go(_at("CaveDoor", 0.0, 8.0))
	await _bot.go(_at("CaveDoor", 0.0, 0.0) + Vector3.RIGHT * 1.7)
	await _bot.go(_at("BehindLedge", 0.0, 1.2))
	await _bot.go(_at("RockS2", 0.0))
	await _through(_at("LedgeSpur", -0.6, 1.9))  # straight over the other rock
	await _bot.go(_at("LedgeA", -1.0, 7.5))
	_check(_bot.falls == 0, "and the way back is the way in")


func _up_the_second_fall() -> void:
	await _through(_at("GatePad", 0.0, 6.0))
	await _ride_geyser("GeyserB", "LedgeB")


func _up_the_rapids() -> void:
	var start: Vector3 = _at("RockG", 0.0) + Vector3(0.0, 0.0, 3.2)
	await _bot.go(start)
	for rock: String in ["RockG", "RockH", "RockI", "RockJ"]:
		await _hop(rock)
	var lane: String = "JetE"
	var before: Vector3 = _at("IsletE", _across("IsletE", _piece(lane).global_position), 1.4)
	await _bot.go(before)
	await _bot.wait_at(before, func() -> bool: return _jet(lane).get_time_to_fire() > 1.6)
	await _bot.dash(_at("IsletE", _across("IsletE", before), 5.6), 5.0)  # little room to brake
	await _bot.go(_coin(9, _at("IsletE", -2.3, 5.6)))
	await _bot.go(_coin(10, _at("IsletE", -2.3, 5.6)))
	await _board("FerryD", _at("IsletE", -2.3, 6.7))
	await _bot.ride(_piece("FerryD"), func() -> bool: return _drifted("FerryD") > 0.7)
	await _bot.go(_at("IsletF", 0.8, 1.2))
	await _bot.go(_coin(11, _at("IsletF", 0.0, 1.2)))
	var edge: Vector3 = _at("IsletF", 0.0, 3.0)
	await _bot.go(edge)
	await _bot.wait_at(edge, func() -> bool: return _drifted("FerryE") > 0.5)
	await _bot.wait_at(edge, func() -> bool: return _drifted("FerryE") < 0.03)
	await _bot.ride(_piece("FerryE"), func() -> bool: return _drifted("FerryE") > 0.97)
	await _bot.go(_at("IsletG", _across("IsletG", _level.ball.global_position), 1.5))
	await _bot.go(_coin(13, _at("IsletG", 2.0, 1.5)))
	await _ride_geyser("GeyserC", "Pillar")
	await _bot.go(_coin(14, _at("Pillar", 0.0, 2.0)))
	await _ride_geyser("GeyserD", "Summit")


func _to_the_goal() -> void:
	await _bot.go(_at("Summit", _across("Summit", _piece("RockK").global_position), 9.6))
	for rock: String in ["RockK", "RockL", "RockM"]:
		await _hop(rock)
	await _past_twin_jets("Spring", "JetJ", 1.0, 5.6)
	await _bot.go(_coin(15, _at("Spring", 0.0, 6.4)))
	await _bot.go(_coin(16, _at("Spring", 0.0, 6.4)))
	await _bot.go((_level.get_node("Goal") as Node3D).global_position)


## Every coin left behind can still be reached: each ledge ends right above the
## floor below, and the rocks lead both ways.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(false)
	for drop: PackedStringArray in [["LedgeA", "IsletB"], ["LedgeB", "GatePad"], ["Pillar", "IsletG"]] as Array[PackedStringArray]:
		await _put_ball(_at(drop[0], 1.0, 3.0) + Vector3.UP * 0.8)
		await _through(_at(drop[0], 1.0, -1.0))
		await _bot.wait_at(_at(drop[0], 1.0, -1.8), func() -> bool:
			return _level.ball.is_on_ground() and _level.ball.global_position.y < _at(drop[0], 0.0).y - 2.0)
		_check(_bot.falls == 0 and absf(_level.ball.global_position.y - _at(drop[1], 0.0).y) < 1.0, "from %s down to %s" % [drop[0], drop[1]])
	await _put_ball(_at("Summit", 3.0, 3.0) + Vector3.UP * 0.8)
	await _through(_at("Summit", 5.0, 3.0))
	await _bot.wait_at(_at("Pillar", 0.0, 3.0), func() -> bool:
		return _level.ball.is_on_ground() and _level.ball.global_position.y < _at("Summit", 0.0).y - 2.0)
	_check(_bot.falls == 0 and absf(_level.ball.global_position.y - _at("Pillar", 0.0).y) < 1.0, "from Summit down to Pillar")
	# Back down the canyon.
	var middle: float = _across("IsletD", _rest("FerryC") + (_piece("FerryC") as SinkingRock).drift)
	await _put_ball(_at("IsletD", middle, 1.0) + Vector3.UP * 0.8)
	var edge: Vector3 = _at("IsletD", middle, 0.8)
	await _bot.wait_at(edge, func() -> bool: return _drifted("FerryB") < 0.5)
	await _bot.wait_at(edge, func() -> bool: return _drifted("FerryB") > 0.95)
	await _bot.dash(_at("IsletCLanding", _across("IsletCLanding", edge), 0.0), 5.0)
	await _bot.go(_at("IsletC", -2.0, 1.5))
	var spot: Vector3 = _at("IsletC", 1.1, 1.0)
	await _bot.go(spot)
	await _bot.wait_at(spot, func() -> bool: return _jet("JetC").get_time_to_fire() > 2.5)
	for rock: String in ["RockF", "RockE", "RockD"]:
		await _hop(rock)
	await _bot.go(_at("LedgeA", 0.0, 7.0))
	_check(_bot.falls == 0 and _flat_distance(_level.ball.global_position, _at("LedgeA", 0.0, 7.0)) < 1.5, "and back down the canyon")
	# Back down the rapids.
	edge = _at("IsletG", _across("IsletG", _rest("FerryE")), 0.9)
	await _put_ball(edge + Vector3.UP * 0.8)
	await _bot.wait_at(edge, func() -> bool: return _drifted("FerryE") < 0.5)
	await _bot.wait_at(edge, func() -> bool: return _drifted("FerryE") > 0.97)
	await _bot.ride(_piece("FerryE"), func() -> bool: return _drifted("FerryE") < 0.03)
	edge = _at("IsletF", 0.0, 0.9)
	await _bot.go(edge)
	await _bot.wait_at(edge, func() -> bool: return _drifted("FerryD") < 0.5)
	await _bot.wait_at(edge, func() -> bool: return _drifted("FerryD") > 0.85)
	await _bot.ride(_piece("FerryD"), func() -> bool: return _drifted("FerryD") < 0.3)
	await _bot.go(_at("IsletE", -2.0, 6.6))
	_check(_bot.falls == 0 and _flat_distance(_level.ball.global_position, _at("IsletE", -2.0, 6.6)) < 1.5, "and back down the rapids")
	await _close()


func _test_hidden() -> void:
	print("  -- the shard's hiding place")
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for piece: String in ["StartBank", "IsletA", "IsletB", "LedgeA", "ShoreB", "IsletC", "IsletD", "GatePad", "LedgeB", "IsletE", "IsletF", "IsletG", "Pillar", "Summit", "Spring"]:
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
## wind at the best moment, and rides each geyser the same way. He may skip a few
## rocks and take one step by himself, but never gets above the next lavafall.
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
	for from: PackedStringArray in [["StartBank", "LedgeA"], ["IsletB", "LedgeA"], ["LedgeA", "LedgeB"], ["GatePad", "LedgeB"], ["LedgeB", "Pillar"], ["IsletG", "Summit"]] as Array[PackedStringArray]:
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
	for from: PackedStringArray in [["GeyserA", "LedgeB"], ["GeyserB", "Pillar"], ["GeyserC", "Summit"], ["GeyserD", ""]] as Array[PackedStringArray]:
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
				end = maxf(end, flight[1].y)
				if flight[1].y < _piece(from[0]).global_position.y - 10.0 or flight[1].y > _at("Summit", 0.0).y + 7.0:  # as high as the wheel up there
					print("       ends at %s" % flight[1])
					outside += 1
		_check(end < above and outside == 0, "from %s he stays in the canyon, a lavafall at a time (up to %.1f m, landing at %.1f m)" % [from[0], highest, end])
	progress.selected_character = chosen
	await _close()


func _is_wanted(from: String) -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	return args.size() < 2 or args.has(from)


## The highest point of the flight, and where it ends. With a geyser, that throws it.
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
	for i in 400:
		if i == int(delay * 60.0) + 2:
			_press(true)
		ball.set_gravity_direction(tilt)
		await physics_frame
		if ball.global_position.y > highest.y:
			highest = ball.global_position
		if i > 70 and (ball.is_on_ground() or _level.state != Level.State.PLAYING):
			break
	_press(false)
	var end: Vector3 = ball.global_position
	for _i in 400:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	return [highest, end]


## Waits until the way past the first of two jets that take turns is free.
func _past_twin_jets(piece: String, jet: String, before: float, after: float) -> void:
	var across: float = _across(piece, _piece(jet).global_position)
	var spot: Vector3 = _at(piece, across, before)
	await _bot.go(spot)
	await _bot.wait_at(spot, func() -> bool: return _jet(jet).get_time_to_fire() > 1.9)
	await _through(_at(piece, across, after))


## Waits until a drifting rock is back at its start, then gets on.
func _board(ferry: String, from: Vector3) -> void:
	await _bot.go(from)
	await _bot.wait_at(from, func() -> bool: return _drifted(ferry) > 0.5)
	await _bot.wait_at(from, func() -> bool: return _drifted(ferry) < 0.02)
	await _bot.ride(_piece(ferry), func() -> bool: return _flat_distance(_level.ball.global_position, _piece(ferry).global_position) < 0.7)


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
		_check("drift" in _level.intro_dialogue.pages[0], "the intro explains drifting rocks")
	_level.intro_dialogue = null
	_level.time_attack_dialogue = null
	root.add_child(_level)
	for _i in 200:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	_bot = StageBot.new(_level, self)
	for jet: Node in _level.find_children("Jet*", "Area3D", true, false):
		(jet as FireJet).burned.connect(func(_b: Ball) -> void: print("       burned by %s" % jet.name))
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


## Where a drifting rock starts, and how far along its way it is (0 to 1).
func _rest(ferry: String) -> Vector3:
	return (_piece(ferry) as SinkingRock)._rest_position


func _drifted(ferry: String) -> float:
	var rock := _piece(ferry) as SinkingRock
	return (rock.position - rock._rest_position).dot(rock.drift) / rock.drift.length_squared()


## Where a coin is, or the given place if there are none.
func _coin(number: int, otherwise: Vector3) -> Vector3:
	var coin := _level.get_node("Coins").find_child("Coin%d" % number, true, false) as Node3D
	return coin.global_position if coin != null and not coin.is_queued_for_deletion() else otherwise


## Over a rock without stopping on it.
func _hop(rock: String) -> void:
	await _bot.dash(_at(rock, 0.0), 4.0)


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
