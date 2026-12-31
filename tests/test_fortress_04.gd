extends SceneTree
## Headless check for World 5's fourth stage: up the inside of a great tower, over
## chandeliers that swing across the shaft, sweep over a beam, or turn as a giant wheel.
## A bot clears it three times without falling: with every coin, by way of the shard, and
## in Time Attack. Also checks that a ball left alone on a chandelier stays on it, that
## nothing that moves runs into anything else, that whoever falls lands somewhere or is
## brought back, and that Pip can't fly past a part.
## Run: godot --headless --path . --script res://tests/test_fortress_04.gd
## Add "-- coins", "-- shard", "-- time", "-- rides", "-- clash", "-- hidden" or "-- fly"
## to run just some of them, and "log" to see where each flight lands.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/fortress_04.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

## The parts of the way that are separate from the next one, in order.
const PARTS: PackedStringArray = ["Start", "LedgeA", "Beam", "RampC", "PadA", "LedgeC", "PadB", "DockA", "DockB", "LedgeE", "GoalPad"]

var _failures: int = 0
var _level: Level
var _bot: StageBot


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var names: Array[String] = ["coins", "shard", "time"]
	var chosen: Array[String] = names.filter(func(n: String) -> bool: return only.has(n))
	var plays_all: bool = chosen.is_empty() and not only.has("rides") and not only.has("clash") and not only.has("fly") and not only.has("hidden")
	for way: String in names if plays_all else chosen:
		await _play(names.find(way) as Way)
	if plays_all or only.has("rides"):
		await _test_rides()
	if plays_all or only.has("clash"):
		await _test_clash()
	if plays_all or only.has("hidden"):
		await _test_hidden()
	if plays_all or only.has("fly"):
		await _test_flying()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(way: Way) -> void:
	print("  -- %s" % ["every coin", "with the shard", "Time Attack"][way])
	var is_time_attack: bool = way == Way.TIME_ATTACK
	await _open(is_time_attack)
	if is_time_attack:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
	else:
		_check(_level.get_coins_total() == 15 and _level.has_shard(), "15 coins and a shard")
	await _swing_over(["SwingA"], _at("SwingANear", 0.0, _long("SwingANear") - 1.3), _at("SwingAFar", 0.0, 1.0))
	_note("first swing")
	await _bot.go(_at("SwingAFar", 0.0, 3.0))
	await _round("BendB")
	await _bot.go(_coin(1, _at("LedgeA", 0.0, 4.0)))
	await _round("BendC")
	await _up("RampA", _coin(2, _at("RampA", 0.0, 9.0)))
	await _round("BendD")
	await _up("RampB", Vector3.INF)
	await _round("BendE")
	await _round("TurnA")
	await _bot.go(_at("Beam", 0.0, 1.0))
	for i: int in 3:
		await _sweeper("Sweeper%d" % (i + 1), i)
		if i == 0:
			await _bot.go(_coin(3, _at("Beam", 0.0, 11.3)))
	await _bot.go(_at("Beam", 0.0, _long("Beam") - 0.5))
	_note("over the beam")
	await _round("TurnB")
	await _round("BendF")
	await _up("RampC", _coin(4, _at("RampC", 0.0, 9.0)))
	await _round("BendG")
	await _up("RampD", _coin(5, _at("RampD", 0.0, 9.0)))
	await _round("BendH")
	_note("first gate")
	await _bot.go(_at("PadA", 0.0, 12.0))
	await _round("BendI")
	await _bot.go(_coin(6, _at("LedgeB", 0.0, 2.0)))
	await _round("BendJ")
	await _swing_over(["PairA", "PairB"], _at("PairNear", 0.0, _long("PairNear") - 1.3), _at("PairFar", 0.0, 1.0))
	_note("second swing")
	await _round("BendK")
	await _bot.go(_coin(7, _at("LedgeC", 0.0, 2.3)))
	if way == Way.SHARD:
		await _to_the_shard()
	await _round("BendL")
	await _bot.dash(_coin(8, _at("RampE", 0.0, 5.0)), _bot.speed)
	await _up("RampE", _coin(9, _at("RampE", 0.0, 13.0)))
	await _round("BendM")
	await _up("RampF", _coin(10, _at("RampF", 0.0, 9.0)))
	await _round("BendN")
	_note("second gate")
	await _bot.go(_at("PadB", 0.0, 12.0))
	await _round("BendO")
	await _up("RampG", _coin(11, _at("RampG", 0.0, 9.0)))
	await _round("BendP")
	await _up("RampH", _coin(12, _at("RampH", 0.0, 9.0)))
	await _round("BendQ")
	await _wheel()
	_note("wheel")
	await _bot.go(_coin(13, _at("DockB", 0.0, 11.0)))
	await _round("BendR")
	await _up("RampI", _coin(14, _at("RampI", 0.0, 9.0)))
	await _round("BendS")
	await _up("RampK", Vector3.INF)
	await _round("BendT", 0.75)
	await _swing_over(["SwingB"], _at("SwingBNear", 0.0, _long("SwingBNear") - 1.3), _at("SwingBFar", 0.0, 1.0))
	_note("last swing")
	await _round("BendU")
	await _bot.go(_coin(15, _at("LedgeE", 0.0, 9.0)))
	await _bot.go(_at("LedgeE", 0.0, 17.0))
	await _round("BendV")
	await _up("RampJ", Vector3.INF)
	await _round("BendW")
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	await _bot.go(goal - _way("GoalPad") * 2.5)
	await _bot.go(goal)
	_bot.release()
	_note("goal")
	_check(_bot.falls == 0 and _level.damage_taken == 0, "bot never falls out or is hit (%d falls, %d damage)" % [_bot.falls, _level.damage_taken])
	_check(_bot.completed == 1 and _level.coins_collected == _level.get_coins_total(), "bot clears the stage (%d coins)%s" % [_level.coins_collected, _missed_coins()])
	if way == Way.SHARD:
		_check(_level.is_shard_obtained(), "shard secured")
	if not is_time_attack:
		var timer: LevelTimer = _level.level_timer
		_check(timer.time_remaining > timer.time_limit * 0.4, "with time to spare (%.0f of %.0f s)" % [timer.time_remaining, timer.time_limit])
	await _close()


func _to_the_shard() -> void:
	await _bot.go(_at("LedgeC", 1.0, 4.0))
	var speed: float = _bot.speed
	_bot.speed = 3.5
	await _bot.go(_at("ShardStep", 0.0, -3.5))
	await _bot.go(_at("ShardPad", 0.0, 2.0))
	await _swing_over(["ShardSwing"], _at("ShardPad", -1.7, 3.0), _at("ShardFloor", 0.0, -4.5))
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "with the shard")
	await _bot.go(_at("ShardFloor", 0.0, 0.0))
	await _swing_over(["ShardSwing"], _at("ShardFloor", 0.0, -4.7), _at("ShardPad", -1.0, 3.0), -1.0)
	await _bot.go(_at("ShardPad", 0.0, 2.0))
	await _bot.go(_at("ShardStep", 0.0, -2.5))
	_bot.speed = speed


## How long a piece is.
func _long(piece: String) -> float:
	return _level.get_node("Stage/" + piece).get(&"length")


## Which way it leads.
func _way(piece: String) -> Vector3:
	return -(_level.get_node("Stage/" + piece) as Node3D).global_basis.z


## Around a bend, or a share of it.
func _round(piece: String, until: float = 1.0) -> void:
	var bend: NarrowBridge = _level.get_node("Stage/" + piece)
	var steps: int = 4 if absf(bend.turn_degrees) > 70.0 else 3
	for i: int in range(1, steps + 1):
		var share: float = float(i) / steps
		if share <= until + 0.01:
			await _bot.go(bend.global_transform * bend._centre_line_transform(bend.length * share).origin)


func _up(piece: String, by: Vector3) -> void:
	if by != Vector3.INF:
		await _bot.dash(by, _bot.speed)
	await _bot.dash(_at(piece, 0.0, _long(piece) * 0.98), _bot.speed)


## Waits at `from` until the first one comes, rides them one after the other and gets off.
func _swing_over(names: Array, from: Vector3, off: Vector3, side: float = 1.0) -> void:
	await _bot.go(from)
	# Nobody dawdles when it's time to get off.
	var usual: float = _bot.speed
	_bot.speed = 6.0
	for i: int in names.size():
		var swing: Chandelier = _level.get_node("Stage/" + names[i])
		# Setting off a little early: it takes a moment to get there.
		var is_here := func() -> bool: return swing.get_share(0.3) * side < -0.97 and swing.get_share(0.1) * side > swing.get_share(0.3) * side
		if i == 0:
			await _bot.wait_at(from, is_here)
		await _bot.ride(swing, func() -> bool: return swing.get_share() * side > -0.6 and swing.get_share() * side < 0.6)
		# Closer to the far edge on the way, to be off in time.
		var ahead := Node3D.new()
		swing.add_child(ahead)
		ahead.position = Vector3.FORWARD * side * swing.radius * 0.5
		await _bot.ride(ahead, func() -> bool: return swing.get_share(0.7) * side > 0.96)
		if i < names.size() - 1:
			# Straight across to the next one, which comes the other way.
			var next: Chandelier = _level.get_node("Stage/" + names[i + 1])
			await _bot.follow(func() -> Vector3: return next.global_position, func() -> bool: return _flat_distance(_level.ball.global_position, next.global_position) < next.radius - 0.8)
	await _bot.go(off)
	_bot.speed = usual


## Under one that sweeps over the beam, as soon as it's out of the way for long enough.
func _sweeper(which: String, number: int) -> void:
	var swing: Chandelier = _level.get_node("Stage/" + which)
	var beam: Node3D = _level.get_node("Stage/Beam")
	var along: float = -beam.to_local(swing.get_parent().global_transform * swing.rest_transform.origin).z
	var from: Vector3 = _at("Beam", 0.0, along - 4.0)
	await _bot.wait_at(from, func() -> bool:
		if _flat_distance(_level.ball.global_position, from) > 0.8:
			return false
		var pace: float = _bot.speed * StageBot.pace
		var moment: float = 0.0
		while moment < 0.8 + 7.0 / pace:
			var ahead: float = -4.0 + maxf(moment - 0.5, 0.0) * pace
			var aside: float = swing.rope * sin(deg_to_rad(swing.swing_degrees) * swing.get_share(moment))
			if Vector2(aside, ahead).length() < swing.radius + 1.0:
				return false
			moment += 0.05
		return true)
	await _bot.go(_at("Beam", 0.0, along + 3.6))


## Onto the wheel's floor that rests in front of the dock, and off after three turns.
func _wheel() -> void:
	var wheel: ChandelierWheel = _level.get_node("Stage/Wheel")
	var wait: Vector3 = _at("DockA", -2.6, 9.0)
	await _bot.go(wait)
	await _bot.wait_at(wait, func() -> bool: return not wheel.is_resting())
	await _bot.wait_at(wait, func() -> bool: return wheel.is_resting())
	var arm: int = 0
	for i: int in wheel.arms:
		if _flat_distance(wheel.get_floor(i), wait) < _flat_distance(wheel.get_floor(arm), wait):
			arm = i
	var ride := Node3D.new()
	wheel.add_child(ride)
	ride.position = Basis(Vector3.UP, TAU * arm / wheel.arms) * Vector3.FORWARD * wheel.arm_length
	await _bot.ride(ride, func() -> bool: return not wheel.is_resting())
	var off: Vector3 = _at("DockB", 0.0, 5.0)
	for _turn in wheel.arms:
		await _bot.ride(ride, func() -> bool: return wheel.is_resting())
		if _flat_distance(ride.global_position, off) < 10.0:
			break
		await _bot.ride(ride, func() -> bool: return not wheel.is_resting())
	await _bot.go(off)


## On a chandelier, down is toward its floor: left alone, the ball stays.
func _test_rides() -> void:
	print("  -- riding")
	await _open(false)
	var ball: Ball = _level.ball
	for node: Node in _level.get_node("Stage").get_children():
		var swing := node as Chandelier
		if swing == null or swing.name.begins_with("Sweeper"):
			continue
		var falls: int = _bot.falls
		# At one end, where it stands still.
		swing.elapsed = swing.get_period() * -swing.phase_offset + swing.get_period()
		await _wait(1)
		await _put_ball(swing.global_transform * (Vector3.UP * (ball.ball_radius + 0.05)))
		var furthest: float = 0.0
		for _i in int(swing.get_period() * 60.0 * 2.0):
			await physics_frame
			var place: Vector3 = swing.to_local(ball.global_position)
			furthest = maxf(furthest, Vector2(place.x, place.z).length())
		_check(furthest < swing.radius and _bot.falls == falls, "%s keeps the ball for two swings (at most %.1f of %.1f m from the middle)" % [swing.name, furthest, swing.radius])
	var wheel: ChandelierWheel = _level.get_node("Stage/Wheel")
	wheel.elapsed = 0.0
	await _wait(1)
	await _put_ball(wheel.get_floor(0) + Vector3.UP * 0.8)
	await _wait(int((wheel.turn_time + wheel.rest_time) * 60.0))
	print("       the wheel: left alone, %.1f of %.1f m from the middle after a turn" % [_flat_distance(wheel.get_floor(0), ball.global_position), wheel.radius])
	# From every one of them down: caught by a ledge or brought back, but never stuck.
	for node: Node in _level.get_node("Stage").get_children():
		var swing := node as Chandelier
		if swing == null:
			continue
		_level.health = 100
		var falls: int = _bot.falls
		var middle: Vector3 = (swing.get_parent() as Node3D).global_transform * swing.rest_transform.origin
		await _put_ball(middle + swing.global_basis.x * (swing.radius + 1.5) + Vector3.DOWN * 2.0)
		for i in 900:
			await physics_frame
			if _bot.falls > falls or (i > 120 and ball.is_on_ground()):
				break
		var is_back: bool = _bot.falls > falls
		while _level.state != Level.State.PLAYING:
			await physics_frame
		_check(is_back or ball.is_on_ground(), "off %s: %s" % [swing.name, "brought back" if is_back else "lands on a ledge %.0f m below" % (middle.y - ball.global_position.y)])
	# Past a checkpoint it doesn't go all the way down again.
	for which: String in ["A", "B"]:
		_level.health = 100
		var line: Checkpoint = _level.get_node("Stage/Checkpoint" + which)
		line.is_locked = false
		await _put_ball(line.global_position + Vector3.UP * 0.8)
		await _wait(20)
		var falls: int = _bot.falls
		await _put_ball(Vector3(0.0, line.global_position.y - 2.0, 6.0))
		await _wait(150)
		while _level.state != Level.State.PLAYING:
			await physics_frame
		_check(_bot.falls == falls + 1 and _flat_distance(ball.global_position, line.global_position) < 3.0, "a fall past checkpoint %s leads back to it" % which)
	await _close()


## Nothing that moves touches anything it doesn't hang from.
func _test_clash() -> void:
	print("  -- clashes")
	await _open(false)
	var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
	for node: Node in _level.get_node("Stage").get_children():
		if not (node is Chandelier or node is ChandelierWheel):
			continue
		var own: Array[RID] = [(node as AnimatableBody3D).get_rid()]
		for chain: Node in node.find_children("*", "StaticBody3D", true, false):
			own.append((chain as StaticBody3D).get_rid())
		var found: Dictionary[String, bool] = {}
		for _step in 45:
			await _wait(8)
			for part: Node in node.find_children("*", "CollisionShape3D", true, false):
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = (part as CollisionShape3D).shape
				query.transform = (part as CollisionShape3D).global_transform
				query.collision_mask = StagePiece.STAGE_LAYER
				query.exclude = own
				for hit: Dictionary in space.intersect_shape(query, 6):
					var other: Node = hit["collider"]
					while other.get_parent().name != &"Stage" and other.get_parent() != _level:
						other = other.get_parent()
					if not other.name.begins_with("Girder"):
						found[String(other.name)] = true
		_check(found.is_empty(), "%s swings free %s" % [node.name, found.keys()])
	await _close()


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _test_hidden() -> void:
	print("  -- the shard's hiding place")
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for piece: String in ["Start", "SwingANear", "SwingAFar", "LedgeA", "RampA", "RampB", "Beam", "RampC", "RampD", "PadA", "LedgeB", "PairNear", "PairFar", "LedgeC", "RampE", "RampF", "PadB", "RampG", "RampH", "DockA", "DockB", "RampI", "RampK", "LedgeE", "RampJ", "GoalPad"]:
		var floor_piece: Node3D = _level.get_node("Stage/" + piece)
		var is_hidden: bool = true
		for across: float in [-0.4, 0.0, 0.4]:
			for along: float in [0.1, 0.5, 0.9]:
				for height: float in [0.5, 3.3]:
					var from: Vector3 = floor_piece.to_global(Vector3(across * float(floor_piece.get("width")), height, -along * float(floor_piece.get("length"))))
					var up: float = tan(deg_to_rad(float(floor_piece.get("angle_degrees")))) if floor_piece is Slope else 0.0
					from.y += up * along * float(floor_piece.get("length"))
					var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
					if _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
						is_hidden = false
						print("       seen from %s" % from)
		_check(is_hidden, "no shard to be seen from %s" % piece)
	await _close()


## Pip leaves each part at speed, tilting all the way toward a later one with the
## wind at the best moment. Landing on the way is fine, but not a whole part on.
func _test_flying() -> void:
	print("  -- Pip flying")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	for node: Node in _level.get_node("Stage").get_children():
		if node is Chandelier or node is ChandelierWheel:
			node.queue_free()  # only the layout counts here
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	for i in PARTS.size():
		var furthest: int = i
		var nearest_goal: float = INF
		for target: int in range(i + 1, PARTS.size() + 1):
			var to: Vector3 = goal if target == PARTS.size() else _at(PARTS[target], 0.0, 5.0)
			for delay: float in [0.0, 0.4]:
				var landed: Vector3 = await _fly(_at(PARTS[i], 0.0, 5.0), to, delay)
				if OS.get_cmdline_user_args().has("log"):
					print("       %s to %d: %s" % [PARTS[i], target, landed - _at(PARTS[i], 0.0, 5.0)])
				if landed == Vector3.INF:
					continue
				nearest_goal = minf(nearest_goal, landed.distance_to(goal))
				for part: int in range(furthest + 1, PARTS.size()):
					if _is_on(PARTS[part], landed):
						furthest = part
		_check(furthest <= i + 1, "from %s he gets no further than %s" % [PARTS[i], PARTS[furthest]])
		if i < PARTS.size() - 1:
			_check(nearest_goal > 15.0, "and nowhere near the goal")
	progress.selected_character = chosen
	await _close()


func _is_on(part: String, place: Vector3) -> bool:
	var on_part: Vector3 = (_level.get_node("Stage/" + part) as Node3D).to_local(place)
	return absf(on_part.y) < 3.0 and absf(on_part.x) < 5.0 and on_part.z < 0.5 and on_part.z > -float(_level.get_node("Stage/" + part).get(&"length")) - 0.5


## Where the ball comes down on the stage, or INF if it falls out.
func _fly(from: Vector3, to: Vector3, delay: float) -> Vector3:
	var ball: Ball = _level.ball
	var way: Vector3 = ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized()
	if way.is_zero_approx():
		return Vector3.INF  # straight above
	var power: CharacterPower = (ball.get_node("Handling") as CharacterHandling).power
	_level.tilt_controller.input_enabled = false
	ball.reset_to(Transform3D(Basis.IDENTITY, from + Vector3.UP * 0.7))
	await ball.teleported
	_press(false)
	power.reset()
	ball.linear_velocity = way * 14.0 + Vector3.UP * 1.0
	for i in 400:
		if i == int(delay * 60.0) + 2:
			_press(true)
		ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.UP.cross(way).normalized(), -deg_to_rad(23.0)))
		await physics_frame
		if ball.global_position.y < from.y - 3.0:
			break
		if i > 60 + int(delay * 60.0) and ball.is_on_ground():
			_press(false)
			return ball.global_position + Vector3.DOWN * ball.ball_radius
	_press(false)
	return Vector3.INF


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
		_check("chandeliers" in _level.intro_dialogue.pages[0], "the intro explains the chandeliers")
	_level.intro_dialogue = null
	_level.time_attack_dialogue = null
	root.add_child(_level)
	for _i in 200:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	_bot = StageBot.new(_level, self)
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


## Where a coin is, or the given place if there are none.
func _coin(number: int, otherwise: Vector3) -> Vector3:
	var coin := _level.get_node("Coins").find_child("Coin%d" % number, true, false) as Node3D
	return coin.global_position if coin != null and not coin.is_queued_for_deletion() else otherwise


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
