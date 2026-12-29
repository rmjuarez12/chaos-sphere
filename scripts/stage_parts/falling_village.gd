class_name FallingVillage
extends Node3D
## The homes around the way out of a falling tree (see TreeCollapse). All of it trembles
## while the tree comes down, and gives way a good bit ahead of the ball, where the player
## sees it: houses and bridges shake and drop, lines of lanterns come loose at their far
## end and swing down. It's all beside the way, and nothing falls onto it.
## Its children are the props: solid bodies (e.g. TreeHouse, RopeBridge) and LanternLines.

const FALL_SPEED_UP: float = 13.0
## Deeper than this they're out of sight.
const DEEPEST: float = 70.0

enum PropState { STANDING, SHAKING, FALLING, GONE }


class Prop:
	var node: Node3D
	var rest: Transform3D
	## Its layer, if it's solid.
	var layer: int = 0
	## Where the ball passes it, along the way.
	var place: float
	var state: PropState = PropState.STANDING
	var time: float = 0.0
	var spin: Vector3
	## How far a line of lanterns has swung down, and how fast it swings.
	var angle: float = 0.0
	var pace: float = 0.0


@export var collapse: TreeCollapse

@export_group("Fall")
## It gives way when the ball is this far before it, along the way.
@export_range(5.0, 80.0, 0.5, "suffix:m") var trigger_distance: float = 30.0
## Up to this much earlier or later, so that it doesn't look like clockwork.
@export_range(0.0, 20.0, 0.5, "suffix:m") var trigger_spread: float = 4.0
@export_range(0.0, 5.0, 0.05, "suffix:s") var shake_time: float = 0.6
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake_distance: float = 0.12
## How far the lanterns sway while the tree comes down.
@export_range(0.0, 90.0, 1.0, "suffix:°") var sway_degrees: float = 14.0

@export_group("Sound")
## Swap for any AudioStream, or clear it for none.
@export var break_sound: AudioStream = preload("res://assets/audio/tile_crumble.wav")
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var volume_db: float = -4.0

var _props: Array[Prop] = []
var _time: float = 0.0
var _voice: AudioStreamPlayer3D


func _ready() -> void:
	assert(collapse != null, "FallingVillage: 'collapse' is not assigned.")
	var random := RandomNumberGenerator.new()
	random.seed = 11
	for node: Node in get_children():
		var prop := Prop.new()
		prop.node = node as Node3D
		prop.rest = prop.node.transform
		if node is CollisionObject3D:
			prop.layer = (node as CollisionObject3D).collision_layer
		var middle: Vector3 = prop.node.global_position
		if node is LanternLine:
			middle = prop.node.to_global(Vector3.RIGHT * (node as LanternLine).length * 0.5)
		elif node is RopeBridge:
			middle = prop.node.to_global(Vector3.FORWARD * (node as RopeBridge).length * 0.5)
		prop.place = collapse.way.get_closest_offset(middle) + random.randf_range(-1.0, 1.0) * trigger_spread
		prop.spin = Vector3(random.randf_range(-0.22, 0.22), random.randf_range(-0.1, 0.1), random.randf_range(-0.22, 0.22))
		_props.append(prop)
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = &"Sounds"
	_voice.volume_db = volume_db
	_voice.unit_size = 30.0
	add_child(_voice)
	# Only once the chase knows where the ball is now.
	collapse.ball.teleported.connect(_reset, CONNECT_DEFERRED)
	collapse.cleared.connect(_clear_away)


func is_standing() -> bool:
	return _props.all(func(prop: Prop) -> bool: return prop.state == PropState.STANDING and prop.node.visible and prop.node.transform.is_equal_approx(prop.rest))


## Has all of it come down?
func is_gone() -> bool:
	return _props.all(func(prop: Prop) -> bool: return prop.state >= PropState.FALLING)


func _reset() -> void:
	# Past the end of the way there's nothing left of it.
	var is_over: bool = collapse.has_escaped()
	for prop: Prop in _props:
		prop.state = PropState.GONE if is_over else PropState.STANDING
		prop.time = 0.0
		prop.angle = 0.0
		prop.pace = 0.0
		prop.node.transform = prop.rest
		prop.node.visible = not is_over
		_set_solid(prop, not is_over)
		prop.node.reset_physics_interpolation()


func _clear_away() -> void:
	for prop: Prop in _props:
		prop.state = PropState.GONE
		_set_solid(prop, false)
		prop.node.hide()


func _physics_process(delta: float) -> void:
	_time += delta
	if collapse.is_moving:
		# INF as soon as the ball is safe: then the rest goes, too. A ball that fell off changes nothing.
		var lead: float = collapse.get_lead()
		var ball_at: float = collapse.front + (0.0 if is_inf(lead) and not collapse.has_escaped() else lead)
		for prop: Prop in _props:
			if prop.state == PropState.STANDING and prop.place - ball_at < trigger_distance:
				prop.state = PropState.SHAKING
				prop.time = 0.0
				_say(prop)
	for prop: Prop in _props:
		if prop.node is LanternLine:
			_move_line(prop, delta)
		else:
			_move_body(prop, delta)


func _move_body(prop: Prop, delta: float) -> void:
	prop.time += delta
	match prop.state:
		PropState.STANDING:
			if collapse.is_moving:
				prop.node.position = prop.rest.origin + _tremble(shake_distance * 0.3)
		PropState.SHAKING:
			prop.node.position = prop.rest.origin + _tremble(shake_distance)
			if prop.time >= shake_time:
				prop.state = PropState.FALLING
				prop.time = 0.0
				_set_solid(prop, false)
		PropState.FALLING:
			var depth: float = FALL_SPEED_UP * 0.5 * prop.time * prop.time
			prop.node.transform = Transform3D(Basis.from_euler(prop.spin * prop.time) * prop.rest.basis, prop.rest.origin + Vector3.DOWN * depth)
			if depth > DEEPEST:
				prop.state = PropState.GONE
				prop.node.hide()


func _move_line(prop: Prop, delta: float) -> void:
	prop.time += delta
	if prop.state == PropState.GONE or prop.state == PropState.STANDING and not collapse.is_moving:
		return
	if prop.state == PropState.SHAKING and prop.time >= shake_time:
		prop.state = PropState.FALLING
	if prop.state == PropState.FALLING:
		# Hangs on its near end only, and swings out.
		prop.pace += (FALL_SPEED_UP * 1.5 / (prop.node as LanternLine).length * cos(prop.angle) - prop.pace * 0.5) * delta
		prop.angle += prop.pace * delta
	var sway: float = sin(_time * 5.0 + prop.place) * deg_to_rad(sway_degrees)
	prop.node.transform = prop.rest * Transform3D(Basis(Vector3.BACK, -prop.angle) * Basis(Vector3.RIGHT, sway * cos(prop.angle)), Vector3.ZERO)


func _tremble(distance: float) -> Vector3:
	return Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * distance


func _set_solid(prop: Prop, is_solid: bool) -> void:
	if prop.node is CollisionObject3D:
		(prop.node as CollisionObject3D).collision_layer = prop.layer if is_solid else 0


func _say(prop: Prop) -> void:
	if break_sound == null or _voice.playing:
		return
	_voice.global_position = prop.node.global_position
	_voice.stream = break_sound
	_voice.pitch_scale = randf_range(0.6, 0.8)
	_voice.play()
