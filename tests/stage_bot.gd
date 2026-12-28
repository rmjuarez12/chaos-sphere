extends RefCounted
## Plays a stage through the real tilt inputs, camera-relative like a player,
## to prove that it can be cleared. Used by the test_stage_XX.gd scripts.

## How hard it tilts to correct its speed, and how fast it goes compared with
## the route's speeds. Set with "-- firmness=0.8 pace=0.9".
static var firmness: float = 0.5
static var pace: float = 1.0

var falls: int = 0
var completed: int = 0
var speed: float = 5.0
## How many tries the last attempt() took.
var tries: int = 0

var _level: Level
var _ball: Ball
var _tree: SceneTree
var _stuck: bool = false
## While attempting something, a step that takes this long has failed.
var _patience: float = 0.0


func _init(level: Level, tree: SceneTree) -> void:
	_level = level
	_ball = level.ball
	_tree = tree
	level.ball_fell_out.connect(func() -> void: falls += 1)
	level.level_completed.connect(func() -> void: completed += 1)


## Lets a stage test be played as a character: add "-- bolt", for example. The
## routes are timed for the plain ball, so a character may need its own
## firmness and pace: failing with one setting doesn't make a stage unfair.
static func choose_character(tree: SceneTree) -> void:
	for id: String in OS.get_cmdline_user_args():
		if id.begins_with("firmness="):
			firmness = id.get_slice("=", 1).to_float()
		elif id.begins_with("pace="):
			pace = id.get_slice("=", 1).to_float()
		if CharacterCatalog.find(id) != null:
			await tree.process_frame  # the autoloads aren't in the tree before
			(tree.root.get_node(^"GameProgress") as PlayerProgress).selected_character = id
			print("  as %s" % id)


## Rolls to a fixed point. Does nothing once an earlier step has failed.
func go(point: Vector3) -> void:
	await _drive(func() -> Vector3: return point, func() -> bool: return _distance_to(point) < 0.7, null)


## Goes through a point at speed instead of stopping there: done when the ball
## is close to it or has passed it.
func dash(point: Vector3, at_speed: float) -> void:
	var start: Vector3 = _ball.global_position
	var direction: Vector3 = ((point - start) * Vector3(1.0, 0.0, 1.0)).normalized()
	var normal_speed: float = speed
	speed = at_speed
	await _drive(func() -> Vector3: return point + direction * 8.0,
		func() -> bool: return _distance_to(point) < 0.6 or (point - _ball.global_position).dot(direction) < 0.0, null)
	speed = normal_speed


## Repeats a few steps until they've worked, like a player who slides back down
## a slope and tries again. The steps have to start from wherever that leaves it.
func attempt(steps: Callable, has_worked: Callable, max_tries: int = 5) -> void:
	tries = 0
	while tries < max_tries and not _stuck and not has_worked.call():
		tries += 1
		_patience = 5.0
		await steps.call()
		_patience = 0.0
	if not has_worked.call():
		_stuck = true
		release()


## Stays around a fixed point until the condition holds.
func wait_at(point: Vector3, until: Callable) -> void:
	await _drive(func() -> Vector3: return point, until, null)


## Comes to a rest at a point, to set off straight from there.
func settle(point: Vector3) -> void:
	await wait_at(point, func() -> bool: return _distance_to(point) < 0.6 and _ball.linear_velocity.length() < 0.6)


## Stays at an offset from a moving platform's centre until the condition holds.
func ride(platform: Node3D, until: Callable, offset := Vector3.ZERO) -> void:
	await _drive(func() -> Vector3: return platform.global_position + offset, until, platform)


## Waits at a point for the platform to arrive somewhere (`near` within 0.05 m),
## arriving and not already there, so there's a full stop to board it.
func wait_for(platform: Node3D, near: Vector3, at: Vector3) -> void:
	await wait_at(at, func() -> bool: return platform.global_position.distance_to(near) > 0.3)
	await wait_at(at, func() -> bool: return platform.global_position.distance_to(near) < 0.05)


## Keeps heading for a point that moves along, like the way ahead in a race.
func follow(target: Callable, until: Callable) -> void:
	await _drive(target, until, null)


func release() -> void:
	for action: StringName in [&"tilt_left", &"tilt_right", &"tilt_back", &"tilt_forward"]:
		Input.action_release(action)


func _drive(target: Callable, done: Callable, carrier: Node3D) -> void:
	if _stuck or completed > 0:
		return
	var last_carrier: Vector3 = carrier.global_position if carrier != null else Vector3.ZERO
	for _i in int(60 * (_patience if _patience > 0.0 else 15.0)):
		if completed > 0 or done.call():
			return
		if _level.state != Level.State.PLAYING:
			break
		var carrier_velocity := Vector3.ZERO
		if carrier != null:
			carrier_velocity = (carrier.global_position - last_carrier) * 60.0
			last_carrier = carrier.global_position
		var offset: Vector3 = (target.call() - _ball.global_position) * Vector3(1.0, 0.0, 1.0)
		var velocity: Vector3 = (_ball.linear_velocity - carrier_velocity) * Vector3(1.0, 0.0, 1.0)
		var wanted: Vector3 = offset.normalized() * minf(speed * pace, offset.length() * 2.0)
		var push: Vector3 = ((wanted - velocity) * firmness).limit_length(1.0)
		var view: Basis = _level.camera_rig.global_basis
		_set_axis("tilt_left", "tilt_right", push.dot(view.x))
		_set_axis("tilt_back", "tilt_forward", push.dot(-view.z))
		await _tree.physics_frame
	if _patience > 0.0 and _level.state == Level.State.PLAYING:
		return
	_stuck = true
	release()
	print("       stuck at %s going to %s" % [_ball.global_position, target.call()])


func _distance_to(point: Vector3) -> float:
	return ((point - _ball.global_position) * Vector3(1.0, 0.0, 1.0)).length()


func _set_axis(negative: StringName, positive: StringName, value: float) -> void:
	Input.action_press(positive, maxf(value, 0.0))
	Input.action_press(negative, maxf(-value, 0.0))


## Takes off at full speed with the character's power held, to see which shortcuts
## Pip can fly. Returns where the ball lands, or INF if it doesn't, or only more
## than `most_drop` metres further down.
func fly(from: Vector3, to: Vector3, delay: float, most_drop: float = 3.0) -> Vector3:
	var way: Vector3 = ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized()
	var power: CharacterPower = (_ball.get_node("Handling") as CharacterHandling).power
	_level.tilt_controller.input_enabled = false
	_ball.reset_to(Transform3D(Basis.IDENTITY, from + Vector3.UP * 0.7))
	await _ball.teleported
	_press_power(false)
	power.reset()
	# As if he had come over the rails.
	_ball.linear_velocity = way * 14.0 + Vector3.UP * 3.0
	var landed := Vector3.INF
	for i in 400:
		if i == int(delay * 60.0) + 2:
			_press_power(true)
		_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.UP.cross(way).normalized(), -deg_to_rad(23.0)))
		await _tree.physics_frame
		if _ball.global_position.y < from.y - most_drop:
			break
		if i > 60 + int(delay * 60.0) and _ball.is_on_ground():
			landed = _ball.global_position
			break
	_press_power(false)
	return landed


func _press_power(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"power"
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
