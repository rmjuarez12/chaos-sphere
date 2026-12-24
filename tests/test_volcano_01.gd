extends SceneTree
## Headless check for World 3's first stage: down into a crater past fire jets
## and over sinking rocks. A bot clears it three times without falling out or
## getting burned: with every coin, by way of the shard, and in Time Attack,
## where there are no coins to follow.
## Run: godot --headless --path . --script res://tests/test_volcano_01.gd
## Add "-- coins", "-- shard" or "-- time" to play just one of them, or "-- back"
## for the ways back.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/volcano_01.tscn"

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
	var plays_all: bool = chosen.is_empty() and not only.has("back")
	for way: String in names if plays_all else chosen:
		await _play(names.find(way) as Way)
	if plays_all or only.has("back"):
		await _test_way_back()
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
		_check(_level.get_coins_total() == 14 and _level.has_shard(), "14 coins and a shard")
		_check(not gate.is_open and gate.section.get_child_count() == 8 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "8 coins open the gate before the checkpoint")
	await _to_the_gate()
	_note("gate")
	if not is_time_attack:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	await _to_the_lake()
	_note("lake")
	await _over_the_lake(way)
	_bot.release()
	_note("goal")
	_check(_bot.falls == 0, "bot never falls out")
	_check(_level.damage_taken == 0, "or gets hurt (%d damage)" % _level.damage_taken)
	_check(_bot.completed == 1 and _level.coins_collected == _level.get_coins_total(), "bot clears the stage (%d coins)%s" % [_level.coins_collected, _missed_coins()])
	if way == Way.SHARD:
		_check(_level.is_shard_obtained(), "shard secured")
	if not is_time_attack:
		var timer: LevelTimer = _level.level_timer
		_check(timer.time_remaining > timer.time_limit * 0.4, "with time to spare (%.0f of %.0f s)" % [timer.time_remaining, timer.time_limit])
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


## Every coin left behind can still be reached: rocks lead both ways.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(false)
	await _put_ball(_at("CornerNE", Vector3(0.0, 0.8, -4.0)))
	await _bot.go(_at("RockC", Vector3(3.6, 0.0, 0.0)))
	for rock: String in ["RockC", "RockB", "RockA"]:
		await _hop(rock)
	await _bot.go(_at("RockA", Vector3(-3.6, 0.0, 0.0)))
	_check(_bot.falls == 0 and _level.ball.global_position.x < 13.0, "back over the pool")
	await _put_ball(_at("GoalIsland", Vector3(0.0, 0.8, -4.0)))
	await _bot.go(_at("RockH", Vector3(0.0, 0.0, -3.4)))
	for rock: String in ["RockH", "RockG"]:
		await _hop(rock)
	await _bot.go(_at("Islet", Vector3(0.3, 0.0, -1.5)))
	await _hop("RockF")
	await _bot.go(_at("RockE", Vector3.ZERO))  # slower: the way turns here
	await _hop("RockD")
	await _bot.go(_at("RockD", Vector3(4.0, 0.0, 0.0)))
	_bot.release()
	_check(_bot.falls == 0 and _level.ball.global_position.x > 9.5, "and over the lake")
	_level.free()
	for _i in 10:
		await process_frame


func _put_ball(at: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _level.ball.teleported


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
		_check("glow" in _level.intro_dialogue.pages[0] and "sink" in _level.intro_dialogue.pages[0], "the intro explains fire jets and sinking rocks")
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
	_bot.speed = 6.0 if time_attack else 5.0


func _to_the_gate() -> void:
	await _through(_coin(1, _at("SlopeA", Vector3(0.0, 0.0, -7.0))))
	await _through(_at("JetA", Vector3(3.6, 0.0, 0.0)))
	await _through(_coin(2, _at("JetB", Vector3(-2.0, 0.0, 2.8))))
	await _through(_at("JetB", Vector3(-4.0, 0.0, 0.0)))
	await _through(_coin(3, _at("JetB", Vector3(-4.0, 0.0, -1.6))))
	await _bot.go(_coin(4, _at("SlopeB", Vector3(0.0, 0.0, -6.0))))
	await _bot.go(_at("CornerNW", Vector3(2.0, 0.0, -4.5)))
	for jet: String in ["JetC", "JetD", "JetE"]:
		var middle := Vector3(0.0, 0.0, 3.2)
		await _bot.wait_at(_at(jet, middle + Vector3.LEFT * 2.4), _has_time.bind(jet))
		if jet == "JetE":
			await _through(_coin(5, _at(jet, middle + Vector3.LEFT * 2.0)))
		await _through(_at(jet, middle + Vector3.RIGHT * 1.5))
	await _through(_coin(6, _at("SlopeC", Vector3(6.0, 0.0, 0.0))))
	await _bot.go(_at("RockA", Vector3(-3.4, 0.0, 0.0)))
	await _hop("RockA")
	await _hop("RockB")
	await _hop("RockC")
	await _through(_at("RockC", Vector3(3.6, 0.0, 0.0)))
	await _bot.go(_coin(8, _at("CornerNE", Vector3(0.0, 0.0, -4.0))))
	await _bot.go(_at("Gate", Vector3(0.0, 0.0, -2.0)) if _level.get_coins_total() > 0 else _at("GatePad", Vector3(0.0, 0.0, -8.0)))


func _to_the_lake() -> void:
	await _through(_at("GatePad", Vector3(0.0, 0.0, -2.0)))
	await _bot.go(_coin(9, _at("SlopeD", Vector3(0.0, 0.0, 8.0))))
	await _through(_at("SlopeD", Vector3(0.0, 0.0, 14.0)))
	await _bot.go(_at("BumperB", Vector3(-2.3, 0.0, 0.4)))
	if _level.get_coins_total() > 0:
		await _bot.go(_at("JetF", Vector3(3.1, 0.0, -0.5)))
		await _bot.go(_coin(10, Vector3.ZERO))
		await _bot.go(_at("JetF", Vector3(-0.3, 0.0, 3.0)))
	else:
		await _bot.go(_at("JetF", Vector3(-2.4, 0.0, -0.5)))
	await _bot.go(_at("SlopeE", Vector3(1.0, 0.0, 1.5)))
	await _bot.go(_coin(11, _at("SlopeE", Vector3(-5.0, 0.0, 0.0))))
	await _bot.go(_at("RockD", Vector3(3.6, 0.0, 0.0)))


func _over_the_lake(way: Way) -> void:
	await _hop("RockD")
	await _hop("RockE")
	await _hop("RockF")
	await _bot.go(_at("Islet", Vector3(0.0, 0.0, -2.0)))
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	if way == Way.SHARD:
		await _hop("RockI")
		await _bot.go(_at("ShardIslet", Vector3(0.0, 0.0, -1.4)))
		_check(_level.shard_held, "rocks lead to the shard")
		await _hop("RockJ")
		await _hop("RockK")
		await _bot.go(_at("RockK", Vector3(0.7, 0.0, -3.5)))
	else:
		await _hop("RockG")
		await _hop("RockH")
		await _through(_at("RockH", Vector3(0.3, 0.0, -3.0)))
	if way != Way.TIME_ATTACK:
		await _bot.go(_coin(13, Vector3.ZERO))
		await _bot.go(_coin(14, Vector3.ZERO))
	await _bot.go(goal + Vector3(0.0, 0.0, 2.5))
	await _bot.go(goal)


## The jet stays out long enough to get past it from here.
func _has_time(jet_name: String) -> bool:
	return (_level.get_node("Stage/" + jet_name) as FireJet).get_time_to_fire() > 1.8


func _missed_coins() -> String:
	var missed: Array[Node] = _level.get_node("Coins").find_children("Coin*", "Area3D", true, false).filter(func(c: Node) -> bool:
		return c is Coin and not (c as Coin).is_collected)
	return "" if missed.is_empty() else " (missing %s)" % [missed.map(func(c: Node) -> StringName: return c.name)]


func _at(piece: String, offset: Vector3) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_position + offset


## Where a coin is, or the given place if there are none.
func _coin(number: int, otherwise: Vector3) -> Vector3:
	var coin := _level.get_node("Coins").find_child("Coin%d" % number, true, false) as Node3D
	return coin.global_position if coin != null and not coin.is_queued_for_deletion() else otherwise


## Over a rock without stopping on it.
func _hop(rock: String) -> void:
	await _bot.dash(_at(rock, Vector3.ZERO), 4.0)


func _through(point: Vector3) -> void:
	await _bot.dash(point, _bot.speed)


func _note(where: String) -> void:
	print("       %s at %.1f s" % [where, _level.level_timer.elapsed_time])


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
