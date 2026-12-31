extends SceneTree
## Headless check for World 5's third stage: a hall with giant chessboards, where all black
## pieces move on the same beat, always along the same paths. A bot that knows what the
## marks on the floor tell clears it three times without being hit or falling: with every
## coin, by way of the shard, and in Time Attack. Also checks that whoever gets hit is
## thrown clear and never crushed or thrown over the walls, that the lifts can't strand
## anyone, that nobody is hit where they come back, and that Pip can't fly past a part.
## Run: godot --headless --path . --script res://tests/test_fortress_03.gd
## Add "-- coins", "-- shard", "-- time", "-- hits", "-- lifts", "-- hidden" or "-- fly"
## to run just one of them, and "log" to see where each flight lands.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/fortress_03.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

## The parts of the way that are separate from the next one, in order.
const PARTS: PackedStringArray = ["BoardPawns", "BoardRooks", "PadB", "BoardKnights", "BoardBishops", "PadD", "PadE", "BoardQueen", "GoalPad"]
## How the bot plans: steps in time and space, and how far ahead.
const STEP_TIME: float = 0.25
const STEPS: int = 30
## How close to a piece it dares to be.
const RESPECT: float = 0.6

var _failures: int = 0
var _level: Level
var _bot: StageBot
var _plan_time: float = -1.0
var _aim: Vector3
## How far it gets in a step.
var _cell: float = 1.0


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var names: Array[String] = ["coins", "shard", "time"]
	var chosen: Array[String] = names.filter(func(n: String) -> bool: return only.has(n))
	var plays_all: bool = chosen.is_empty() and not only.has("hits") and not only.has("lifts") and not only.has("fly") and not only.has("hidden")
	for way: String in names if plays_all else chosen:
		await _play(names.find(way) as Way)
	if plays_all or only.has("hits"):
		await _test_hits()
	if plays_all or only.has("lifts"):
		await _test_lifts()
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
	for piece: ChessPiece in _pieces():
		piece.struck.connect(func(_b: Ball) -> void: print("       hit by %s at %s" % [piece.name, _level.ball.global_position]))
	if is_time_attack:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
	else:
		_check(_level.get_coins_total() == 15 and _level.has_shard(), "15 coins and a shard")
	# Behind the barrage.
	await _bot.go(_at("WalkA", 0.0, 13.0))
	await _cross("BoardPawns", [_coin(1, _sq("BoardPawns", 3, 2)), _coin(2, _sq("BoardPawns", 1, 4)), _at("Passage1", 0.0, -1.0)])
	await _bot.go(_at("Passage1", 0.0, 4.5))
	await _through(_coin(3, _at("RampA", 0.0, 12.0)))
	await _through(_at("RampA", 0.0, 22.0))
	await _cross("BoardRooks", [_sq("BoardRooks", 2, 0), _coin(4, _sq("BoardRooks", 2, 2)), _sq("BoardRooks", 2, 4), _coin(5, _sq("BoardRooks", 2, 6)), _sq("BoardRooks", 2, 8)])
	_note("first gate")
	await _bot.go(_at("PadB", 0.0, 13.0))
	await _ride("RookLiftA", _at("PadB", 0.0, 13.5), _at("PadC", 0.0, 3.0))
	_check(_level.ball.global_position.y > _at("PadC", 0.0).y, "the first rook takes it up")
	await _bot.go(_at("PadC", 0.0, 7.5))
	if way == Way.SHARD:
		await _to_the_shard()
	await _cross("BoardKnights", [_coin(6, _sq("BoardKnights", 2, 3)), _coin(7, _sq("BoardKnights", 4, 5)), _at("Passage2", 0.0, -1.0)])
	await _bot.go(_at("Passage2", 0.0, 4.5))
	await _through(_coin(8, _at("RampB", 0.0, 12.0)))
	await _through(_at("RampB", 0.0, 22.0))
	await _cross("BoardBishops", [_sq("BoardBishops", 1, 0), _coin(9, _sq("BoardBishops", 0, 3)), _coin(10, _sq("BoardBishops", 2, 6)), _at("PadD", 0.0, 1.0)])
	_note("second gate")
	await _bot.go(_at("PadD", 0.0, 13.0))
	await _ride("RookLiftB", _at("PadD", 0.0, 13.5), _at("PadE", 0.0, 3.0))
	_check(_level.ball.global_position.y > _at("PadE", 0.0).y, "the second one, too")
	await _bot.go(_at("PadE", 0.0, 10.0))
	await _through(_coin(11, _at("RampD", 0.0, 10.0)))
	await _through(_at("RampD", 0.0, 18.0))
	await _cross("BoardQueen", [_coin(12, _sq("BoardQueen", 2, 3)), _coin(13, _sq("BoardQueen", 3, 6)), _coin(14, _sq("BoardQueen", 3, 8)), _at("RampE", 0.0, 1.0)])
	await _through(_coin(15, _at("RampE", 0.0, 11.0)))
	await _bot.go(_at("GoalPad", 0.0, 2.0))
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	await _bot.go(goal + Vector3(2.5, 0.0, 0.0))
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
	var speed: float = _bot.speed
	await _cross("BoardKnights", [_at("BoardKnights", -10.5, 10.0)])
	_bot.speed = 3.0
	await _bot.go(_at("ShardLedge", 0.0, 1.0))
	await _bot.go(_at("ShardLedge", 0.0, 15.5))
	var top: Vector3 = _at("CryptLift", 0.0, 0.0) * Vector3(1.0, 0.0, 1.0)
	top.y = _at("ShardPad", 0.0).y
	await _bot.go(top + Vector3(0.0, 0.0, -4.5))
	_bot.speed = speed
	await _ride("CryptLift", top + Vector3(0.0, 0.0, -4.0), _at("CryptPad", 0.0, 3.0), false)
	_check(_level.ball.global_position.y < _at("CryptPad", 0.0, 0.0).y + 2.0, "a rook takes it down behind the wall")
	await _cross("BoardCrypt", [_sq("BoardCrypt", 1, 0), _sq("BoardCrypt", 1, 2), _sq("BoardCrypt", 1, 4)])
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "with the shard")
	await _bot.go(_at("CryptEnd", 0.0, 1.0))
	await _cross("BoardCrypt", [_sq("BoardCrypt", 1, 4), _sq("BoardCrypt", 1, 2), _sq("BoardCrypt", 1, 0)])
	await _bot.go(_at("CryptPad", 0.0, 3.5))
	await _ride("CryptLift", _at("CryptPad", 0.0, 3.0), top + Vector3(0.0, 0.0, -4.5))
	_check(_level.ball.global_position.y > top.y, "and up again")
	_bot.speed = 3.0
	await _bot.go(_at("ShardLedge", 0.0, 15.5))
	await _bot.go(_at("ShardLedge", 0.0, 0.5))
	_bot.speed = speed


## Waits in front of a lift, gets on, and off at the other end.
func _ride(which: String, wait: Vector3, off: Vector3, is_up: bool = true) -> void:
	var rook: RookLift = _level.get_node("Stage/" + which)
	var here: float = 0.0 if is_up else 1.0
	await _bot.wait_at(wait, func() -> bool: return absf(rook.get_height_share() - here) > 0.02)
	await _bot.wait_at(wait, func() -> bool: return absf(rook.get_height_share() - here) < 0.002)
	await _bot.ride(rook, func() -> bool: return absf(rook.get_height_share() - 1.0 + here) < 0.002)
	await _bot.go(off)


## Over a board from place to place without being where a piece is or comes by.
func _cross(board_name: String, places: Array) -> void:
	var board: ChessBoard = _level.get_node("Stage/" + board_name)
	var usual: float = _bot.speed
	for place: Vector3 in places:
		_plan_time = -1.0
		await _bot.follow(func() -> Vector3: return _plan(board, place, usual),
			func() -> bool: return _flat_distance(_level.ball.global_position, place) < 0.9)
	_bot.speed = usual


## Searches through places and moments. The plan is made anew three times a second, and
## tells where to be a moment later.
func _plan(board: ChessBoard, goal: Vector3, usual: float) -> Vector3:
	if _plan_time >= 0.0 and board.time - _plan_time < 0.3:
		return _aim
	_plan_time = board.time
	_cell = usual * StageBot.pace * STEP_TIME / 1.4  # it also goes diagonally
	var from: Vector3 = board.to_local(_level.ball.global_position + _level.ball.linear_velocity * 0.12)
	var to: Vector3 = board.to_local(goal)
	var start := Vector2i(roundi(from.x / _cell), roundi(from.z / _cell))
	var end := Vector2i(roundi(to.x / _cell), roundi(to.z / _cell))
	# It takes a while to get up to speed.
	var late: float = 0.1 + maxf(usual - _level.ball.linear_velocity.length(), 0.0) * 0.07
	var there: Array[PackedVector3Array] = []
	for step: int in STEPS + 1:
		var places := PackedVector3Array()
		for piece: Node in board.get_children():
			if piece is ChessPiece:
				# Any time from the last step on: it also passes by in between, and the
				# ball may be late.
				var moment: float = (step - 1) * STEP_TIME
				while moment < step * STEP_TIME + late:
					moment += 0.08
					places.append((piece as ChessPiece).get_place(board.time + moment))
		there.append(places)
	var came: Dictionary[Vector3i, Vector3i] = {}
	var layer: Array[Vector2i] = [start]
	var best := Vector3i(start.x, start.y, 0)
	var best_far: float = INF
	for step: int in range(1, STEPS + 1):
		var next: Dictionary[Vector2i, bool] = {}
		# Staying comes first, so that the way back leads to the earliest arrival.
		for cell: Vector2i in layer:
			if _is_free(board, cell, there[step], start, end):
				next[cell] = true
				came[Vector3i(cell.x, cell.y, step)] = Vector3i(cell.x, cell.y, step - 1)
		for cell: Vector2i in layer:
			for x: int in [0, -1, 1]:
				for y: int in [0, -1, 1]:
					var to_cell: Vector2i = cell + Vector2i(x, y)
					if next.has(to_cell) or not _is_free(board, to_cell, there[step], start, end):
						continue
					next[to_cell] = true
					came[Vector3i(to_cell.x, to_cell.y, step)] = Vector3i(cell.x, cell.y, step - 1)
		if next.is_empty():
			break  # nothing is safe for long: at least where it lasts the longest
		layer.assign(next.keys())
		best_far = INF  # it has to live to the last step
		for cell: Vector2i in layer:
			var far: float = (cell - end).length()
			if far < best_far:
				best_far = far
				best = Vector3i(cell.x, cell.y, step)
		if best_far < 0.5 and step >= 4:
			break
	var path: Array[Vector3i] = [best]
	while came.has(path[0]):
		path.push_front(came[path[0]])
	var soon: Vector3i = path[mini(3, path.size() - 1)]
	_aim = board.to_global(Vector3(soon.x, 0.0, soon.y) * _cell)
	if soon.x == end.x and soon.y == end.y:
		_aim = goal
	_bot.speed = usual
	return _aim


func _is_free(board: ChessBoard, cell: Vector2i, pieces: PackedVector3Array, start: Vector2i, end: Vector2i) -> bool:
	var place := Vector3(cell.x, 0.0, cell.y) * _cell
	var is_known: bool = (cell - end).length() < 2.0 or (cell - start).length() < 1.5
	# The ways on and off it are in the middle.
	is_known = is_known or absf(place.x) < 2.5 and (place.z > 0.0 or place.z < -board.length)
	if not is_known and (absf(place.x) > board.width * 0.5 - 1.2 or place.z > 0.0 or place.z < -board.length):
		return false
	for piece: Node in _level.get_node("Stage").get_children():
		if piece is BrokenChessPiece and not is_known:
			var broken: Vector3 = board.to_local((piece as Node3D).global_position)
			if Vector2(broken.x - place.x, broken.z - place.z).length() < 2.7:
				return false
	for piece: Vector3 in pieces:
		if piece.y < 3.2 and Vector2(piece.x - place.x, piece.z - place.z).length() < ChessShape.RADIUS + 0.73 + RESPECT:
			return false
	return true


func _pieces() -> Array[ChessPiece]:
	var found: Array[ChessPiece] = []
	for node: Node in _level.find_children("*", "AnimatableBody3D", true, false):
		if node is ChessPiece:
			found.append(node as ChessPiece)
	return found


## Whoever is in the way is hit, loses HP and is thrown clear. On a board with walls
## nobody is thrown out. Nobody who comes back to life, or waits at the start, is hit.
func _test_hits() -> void:
	print("  -- being hit")
	await _open(false)
	_level.max_health = 1000000
	_level.health = 1000000
	for place: Node3D in [_level.spawn_point, _level.get_node("Stage/CheckpointA"), _level.get_node("Stage/CheckpointB"), _level.get_node("Goal")]:
		_check(_level.find_children("Board*", "StaticBody3D", true, false).all(func(b: Node) -> bool:
			return not b is ChessBoard or not _is_on(b.name, place.global_position)), "%s is on no board" % place.name)
	# The same tries every time, or others with "-- hits seed=3".
	var number: int = 7
	for word: String in OS.get_cmdline_user_args():
		if word.begins_with("seed="):
			number = word.to_int()
	seed(number)
	for board: Node in _level.get_node("Stage").get_children():
		if not board is ChessBoard:
			continue
		var pieces: Array[Node] = board.get_children().filter(func(n: Node) -> bool: return n is ChessPiece)
		var hits: Array[int] = [0]
		for piece: ChessPiece in pieces:
			piece.struck.connect(func(_b: Ball) -> void: hits[0] += 1)
		# All the tries together take longer than the stage allows, and time over stops the ball.
		_level.level_timer.time_remaining = _level.level_timer.time_limit
		var tries: int = 0
		var falls: int = _bot.falls
		var damage: int = _level.damage_taken
		var stuck: int = 0
		for i: int in 40:
			var piece: ChessPiece = pieces[i % pieces.size()]
			var beat: int = randi() % piece.path.size()
			var from: Vector2 = piece.path[beat]
			var to: Vector2 = piece.path[(beat + 1) % piece.path.size()]
			if from == to:
				continue
			var share: float = 1.0 if piece.is_leaping() else randf_range(0.6, 1.0)
			var spot: Vector3 = board.get_place(from.lerp(to, share)) + Vector3(randf_range(-1.2, 1.2), 0.85, randf_range(-1.2, 1.2))
			await _put_ball(board.to_global(spot))
			board.time = board.beat * (beat + piece.path.size()) + board.beat - board.move_time - 0.05
			_level.ball.linear_velocity = Vector3(randf_range(-5.0, 5.0), 0.0, randf_range(-5.0, 5.0)) if i % 2 == 0 else Vector3.ZERO
			tries += 1
			await _wait(int(board.move_time * 60.0) + 45)
			for other: ChessPiece in pieces:
				if other._is_passing or _flat_distance(other.global_position, _level.ball.global_position) < ChessShape.RADIUS + 0.45 and _level.ball.global_position.y < other.global_position.y + 1.2:  # any higher and it rests on its foot
					stuck += 1
					print("       left in %s at %s" % [other.name, board.to_local(_level.ball.global_position)])
			if _level.state != Level.State.PLAYING:
				while _level.state != Level.State.PLAYING:
					await physics_frame
		_check(hits[0] >= tries * 0.6 and _level.damage_taken - damage >= hits[0] * _level.fire_damage, "%s: whoever stays is hit (%d hits in %d tries)" % [board.name, hits[0], tries])
		_check(stuck == 0, "and never left inside a piece (%d)" % stuck)
		if board.name != &"BoardBishops":
			_check(_bot.falls == falls, "nor thrown out (%d falls)" % (_bot.falls - falls))
		else:
			print("       off the bridge: %d of %d" % [_bot.falls - falls, tries])
	await _close()


## Wherever the ball is dropped around a lift, at any moment, it is neither lost nor stuck.
func _test_lifts() -> void:
	print("  -- the lifts")
	await _open(false)
	for which: String in ["RookLiftA", "RookLiftB", "CryptLift"]:
		var rook: RookLift = _level.get_node("Stage/" + which)
		var bottom: Vector3 = rook.get_parent().global_transform * rook.rest_transform.origin
		var falls: int = _bot.falls
		var ends: int = 0
		var tries: int = 0
		for i: int in 12:
			rook.elapsed = rook.cycle_duration * i / 12.0
			await _wait(2)
			var at_top: bool = i % 2 == 1
			var place: Vector3 = bottom + Vector3([-1.6, 0.0, 1.6][i % 3], 0.9, (-4.2 if at_top else 4.2)) + (Vector3.UP * rook.rise if at_top else Vector3.ZERO)
			await _put_ball(place)
			_level.ball.linear_velocity = Vector3(0.0, 0.0, 5.0 if at_top else -5.0)
			tries += 1
			await _wait(int(rook.cycle_duration * 60.0))
			var height: float = _level.ball.global_position.y - bottom.y
			if height > 0.4 and height < rook.rise + 4.0:
				ends += 1
		_check(ends == tries and _bot.falls == falls, "%s: always ends up somewhere good (%d of %d)" % [which, ends, tries])
	await _close()


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _test_hidden() -> void:
	print("  -- the shard's hiding place")
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for piece: String in ["WalkA", "BoardPawns", "Passage1", "RampA", "BoardRooks", "PadB", "PadC", "BoardKnights", "Passage2", "RampB", "BoardBishops", "PadD", "PadE", "RampD", "BoardQueen", "RampE", "GoalPad"]:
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
	for piece: ChessPiece in _pieces():
		piece.queue_free()  # only the layout counts here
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
				nearest_goal = minf(nearest_goal, _flat_distance(landed, goal))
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
	return absf(on_part.y) < 3.0 and absf(on_part.x) < 14.5 and on_part.z < 0.5 and on_part.z > -float(_level.get_node("Stage/" + part).get(&"length")) - 0.5


## Where the ball comes down on the stage, or INF if it falls out.
func _fly(from: Vector3, to: Vector3, delay: float) -> Vector3:
	var ball: Ball = _level.ball
	var way: Vector3 = ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized()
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
		_check("red marks" in _level.intro_dialogue.pages[0], "the intro explains the marks")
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


func _sq(board: String, column: int, row: int) -> Vector3:
	var floor_piece: ChessBoard = _level.get_node("Stage/" + board)
	return floor_piece.to_global(floor_piece.get_place(Vector2(column, row)))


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
