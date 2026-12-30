class_name TreeFallFinale
extends ChaseFinale
## The look back once the ball has escaped a TreeCollapse. The trunk cracks twice, the
## whole tree leans over with a groan, comes down faster and faster, takes other trees
## with it and crashes into the treetops below, where it bounces once and the leaves fly.
## Seen from the side. Accept skips to the end of it.

## How far over it is when it lies there, propped up by its crown.
const FLAT_DEGREES: float = 84.0

@export_group("Fall")
## The two cracks, each with a jolt.
@export var crack_times: Array[float] = [0.7, 1.5]
@export_range(0.0, 20.0, 0.1, "suffix:°") var crack_jolt: float = 1.1
## It leans slowly from the second crack on, this far...
@export_range(0.0, 45.0, 0.5, "suffix:°") var lean_degrees: float = 8.0
@export_range(0.1, 10.0, 0.05, "suffix:s") var lean_time: float = 1.7
## ...and then comes down.
@export_range(0.1, 10.0, 0.05, "suffix:s") var fall_time: float = 2.2
## How far it bounces back up.
@export_range(0.0, 20.0, 0.1, "suffix:°") var bounce_degrees: float = 4.5
## The rumble, which goes round and round, dies down this long after the crash.
@export_range(0.1, 10.0, 0.05, "suffix:s") var rumble_fade_time: float = 2.6

@export_group("Tree Camera")
## Where the camera stands, seen from the tree toward the ball: to the right, up from the
## floor in the tree, and away from it.
@export var tree_camera_offset := Vector3(80.0, 0.0, 62.0)
## It follows this place on the trunk, up from the floor in the tree.
@export_range(-50.0, 50.0, 0.5, "suffix:m") var look_height: float = 12.0
## How far a full jolt turns the view.
@export_range(0.0, 10.0, 0.1, "suffix:°") var jolt_degrees: float = 1.6

var _tree: Vector3
var _toward_ball: Vector3
var _time: float = 0.0
## 0 to 1: how much the view shakes. It dies down by itself.
var _jolt: float = 0.0
var _cracks_done: int = 0
var _is_falling: bool = false
var _has_crashed: bool = false
## Trees that would stand in front of the camera.
var _hidden: Array[Node3D] = []

@onready var _crack_player: AudioStreamPlayer = $Crack
@onready var _groan_player: AudioStreamPlayer = $Groan
@onready var _rush_player: AudioStreamPlayer = $Rush
@onready var _crash_player: AudioStreamPlayer = $Crash
@onready var _rumble_player: AudioStreamPlayer = $Rumble
@onready var _rumble_volume: float = _rumble_player.volume_linear
## Bits of wood where it breaks.
@onready var _splinters: GPUParticles3D = $Splinters
## Leaves that come off its crown all along.
@onready var _leaves: GPUParticles3D = $Leaves
## Where it lands.
@onready var _burst: GPUParticles3D = $Burst
@onready var _dust: GPUParticles3D = $Dust


func _show(progress: float) -> void:
	var collapse := chase as TreeCollapse
	var delta: float = progress * duration - _time
	_time += delta
	if _tree == Vector3.ZERO:
		_find_tree(collapse)
	_jolt = move_toward(_jolt, 0.0, delta * 0.9)
	_make_noise()
	var degrees: float = _get_degrees(_time)
	if _time < crack_times[0]:
		collapse.shake_tree(0.12)
	else:
		collapse.topple(degrees, _toward_ball)
	_place_leaves(collapse)
	_show_view(progress)


## How far over the tree is after this many seconds.
func _get_degrees(time: float) -> float:
	var degrees: float = 0.0
	for at: float in crack_times:
		# Jumps, and swings back a bit.
		var since: float = time - at
		if since > 0.0:
			degrees += crack_jolt * (1.0 - exp(-since * 14.0) * cos(since * 22.0))
	var fall_from: float = crack_times[-1] + lean_time
	degrees += lean_degrees * pow(clampf((time - crack_times[-1]) / lean_time, 0.0, 1.0), 2.0)
	if time <= fall_from:
		return degrees
	# Goes on as fast as it leaned at the end, and speeds up all the way down.
	var share: float = minf((time - fall_from) / fall_time, 1.0)
	var steady: float = 2.0 * lean_degrees / lean_time * fall_time
	degrees += steady * share + (FLAT_DEGREES - degrees - steady) * pow(share, 2.6)
	var since_crash: float = time - fall_from - fall_time
	if since_crash > 0.0:
		degrees = FLAT_DEGREES - bounce_degrees * exp(-since_crash * 2.6) * absf(sin(since_crash * PI / 0.75))
	return degrees


func _make_noise() -> void:
	while _cracks_done < crack_times.size() and _time >= crack_times[_cracks_done]:
		_cracks_done += 1
		_jolt = 0.55
		_crack_player.pitch_scale = 0.62 - 0.1 * _cracks_done
		_crack_player.play()
		_splinters.restart()
		_leaves.emitting = true
		if _cracks_done == crack_times.size():
			_groan_player.play()
	var fall_from: float = crack_times[-1] + lean_time
	if _time >= fall_from and not _is_falling:
		_is_falling = true
		_rush_player.play()
		_rumble_player.play()
	if _is_falling and not _has_crashed:
		# The ground trembles more and more.
		_jolt = maxf(_jolt, 0.45 * (_time - fall_from) / fall_time)
	if _time >= fall_from + fall_time and not _has_crashed:
		_has_crashed = true
		_jolt = 1.0
		_rush_player.stop()
		_crash_player.play()
		_burst.restart()
		_dust.restart()
		_leaves.emitting = false
	if _has_crashed:
		_rumble_player.volume_linear = _rumble_volume * clampf(1.0 - (_time - fall_from - fall_time) / rumble_fade_time, 0.0, 1.0)


func _find_tree(collapse: TreeCollapse) -> void:
	_tree = collapse.tree_parts[0].global_position
	_toward_ball = ((ball.global_position - _tree) * Vector3(1.0, 0.0, 1.0)).normalized()
	GameMusic.set_quiet(self, true)
	collapse.clear_away()
	_clear_view(collapse)
	var foot: Vector3 = _tree + Vector3.DOWN * collapse.break_depth
	var along := Basis.looking_at(_toward_ball)
	_splinters.global_transform = Transform3D(along, _tree + Vector3.DOWN * 12.0)
	_burst.global_transform = Transform3D(along, foot + _toward_ball * 78.0 + Vector3.UP * 6.0)
	_dust.global_transform = Transform3D(along, foot + _toward_ball * 60.0 + Vector3.UP * 5.0)


## Whatever stands between the camera and where the tree stands and falls is gone for
## the length of the shot.
func _clear_view(collapse: TreeCollapse) -> void:
	var from: Vector3 = _tree + _toward_ball.cross(Vector3.UP) * (tree_camera_offset.x + 8.0) + _toward_ball * tree_camera_offset.z
	var corners: PackedVector2Array = []
	for corner: Vector3 in [from, _tree - _toward_ball * 25.0, _tree + _toward_ball * 130.0]:
		corners.append(Vector2(corner.x, corner.z))
	for node: Node in collapse.pieces_root.get_parent().find_children("*", "JungleTree", true, false):
		var tree := node as JungleTree
		var place := Vector2(tree.global_position.x, tree.global_position.z)
		if not tree.visible or collapse.tree_parts.has(tree) or collapse.trees_in_the_way.has(tree):
			continue
		var is_in_view: bool = Geometry2D.is_point_in_polygon(place, corners)
		for i: int in 3:
			is_in_view = is_in_view or Geometry2D.get_closest_point_to_segment(place, corners[i], corners[(i + 1) % 3]).distance_to(place) < maxf(tree.radius, tree.crown_radius) + 1.0
		if is_in_view:
			tree.hide()
			_hidden.append(tree)


func _place_leaves(collapse: TreeCollapse) -> void:
	_leaves.global_position = collapse.tree_parts[0].global_transform * Vector3(0.0, 36.0, 0.0)


func _show_view(progress: float) -> void:
	var right: Vector3 = _toward_ball.cross(Vector3.UP)
	var from: Vector3 = _tree + right * (tree_camera_offset.x - approach * smoothstep(0.0, 1.0, progress)) \
		+ Vector3.UP * tree_camera_offset.y + _toward_ball * tree_camera_offset.z
	var at: Vector3 = (chase as TreeCollapse).tree_parts[0].global_transform * Vector3(0.0, look_height, 0.0)
	var view := Transform3D(Basis.IDENTITY, from).looking_at(at)
	var strength: float = _jolt * _jolt
	var sway := Vector3(sin(_time * 51.0), sin(_time * 67.0 + 1.0), 0.6 * sin(_time * 39.0 + 2.0)) * strength
	view = view.translated_local(sway * shake) * Transform3D(Basis.from_euler(sway * deg_to_rad(jolt_degrees)), Vector3.ZERO)
	camera_rig.show_scripted_transform(view)


func _end_shot() -> void:
	if _tree == Vector3.ZERO:
		_find_tree(chase as TreeCollapse)
	(chase as TreeCollapse).topple(FLAT_DEGREES, _toward_ball)
	(chase as TreeCollapse).end()
	for tree: Node3D in _hidden:
		tree.show()
	_hidden.clear()
	_leaves.emitting = false
	_groan_player.stop()
	_rush_player.stop()
	_rumble_player.stop()
	GameMusic.set_quiet(self, false)
