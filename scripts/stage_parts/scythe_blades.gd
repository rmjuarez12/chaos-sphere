@tool
class_name ScytheBlades
extends Area3D
## Hooked blades for something that spins. Every pass costs HP
## (Level.scythe_damage) and shoves the ball away. While a blade touches the ball
## it keeps pushing, so it doesn't sweep through: ahead of the blade the ball is
## never slower than the blade, behind it never faster. They aren't solid,
## though: a ball with its back to a wall gets cut, not crushed.
##
## Put it under a RotatingPlatform: the blades hook the way that one spins. The
## mesh and hit shapes are generated from the sizes below, as unsaved children.
## Origin: on the floor, in the middle of the spin.

## Emitted on every cut (hook for damage, sound or effects).
signal cut(ball: Ball)

const BLADE_MATERIAL: Material = preload("res://materials/hazard_edge.tres")
const SHAFT_MATERIAL: Material = preload("res://materials/hazard_iron.tres")
const TRAIL_MATERIAL: Material = preload("res://materials/scythe_trail.tres")
## Pieces each blade is made of, from the post to its tip.
const SEGMENTS: int = 14
## Blade pieces per hit shape.
const SEGMENTS_PER_SHAPE: int = 2
## Share of the width that is pale: tip_share of BLADE_MATERIAL.
const PALE_SHARE: float = 0.35

@export_group("Shape")
@export_range(1, 8, 1) var blade_count: int = 2:
	set(value):
		blade_count = value
		_queue_rebuild()
## From the middle of the spin to the tips.
@export_range(1.0, 30.0, 0.1, "suffix:m") var reach: float = 7.0:
	set(value):
		reach = value
		_queue_rebuild()
## Where the blades start.
@export_range(0.0, 10.0, 0.1, "suffix:m") var inner_radius: float = 0.6:
	set(value):
		inner_radius = value
		_queue_rebuild()
## Widest part of a blade, from its back to its edge.
@export_range(0.1, 5.0, 0.05, "suffix:m") var blade_width: float = 1.5:
	set(value):
		blade_width = value
		_queue_rebuild()
## Thickness of the back, which is what the player sees of a blade moving away.
@export_range(0.0, 2.0, 0.01, "suffix:m") var back_thickness: float = 0.45:
	set(value):
		back_thickness = value
		_queue_rebuild()
## How far the tip hooks forward (less than reach).
@export_range(0.0, 20.0, 0.05, "suffix:m") var hook: float = 3.8:
	set(value):
		hook = value
		_queue_rebuild()
## Height of the back and of the cutting edge. An edge below the back tilts the
## blade forward, so the player sees its face coming.
@export_range(0.0, 5.0, 0.05, "suffix:m") var back_height: float = 1.0:
	set(value):
		back_height = value
		_queue_rebuild()
@export_range(0.0, 5.0, 0.05, "suffix:m") var edge_height: float = 0.45:
	set(value):
		edge_height = value
		_queue_rebuild()

@export_group("Cut")
## How much faster than the blade a cut sends the ball off (times Ball.knockback).
## Farther out the blade itself is faster, so the shove is stronger there.
@export_range(0.0, 30.0, 0.1, "suffix:m/s") var push_speed: float = 1.5
## Speed away from the post a cut gives the ball (times Ball.knockback), so that it
## gets out of the next blade's way.
@export_range(0.0, 30.0, 0.1, "suffix:m/s") var outward_speed: float = 4.0
## Time without touching the ball before a blade can cut again, so that one pass
## is one cut, however long the blade pushes.
@export_range(0.0, 5.0, 0.05, "suffix:s") var cooldown: float = 1.0

@export_group("Feedback")
## How long the blades flash after a cut.
@export_range(0.0, 1.0, 0.01, "suffix:s") var flash_duration: float = 0.35
## Sound on a cut. Swap for any AudioStream, or clear it for none.
@export var cut_sound: AudioStream = preload("res://assets/audio/scythe_cut.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var cut_volume_db: float = 0.0
## Random pitch change per cut, so they don't sound identical.
@export_range(0.0, 0.5, 0.01) var cut_pitch_variation: float = 0.06

var _generated_nodes: Array[Node] = []
var _blade_meshes: Array[MeshInstance3D] = []
var _rebuild_queued: bool = false
var _cooldown_left: float = 0.0
var _flash_tween: Tween

@onready var _sound_player: AudioStreamPlayer3D = $CutSound


func _init() -> void:
	collision_layer = 0
	collision_mask = 1  # the ball
	monitorable = false


func _ready() -> void:
	_rebuild()
	_sound_player.top_level = true  # doesn't spin along
	_sound_player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_physics_process(not Engine.is_editor_hint())


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	for body: Node3D in get_overlapping_bodies():
		# A held ball (game over, time over) can't be cut.
		if body is Ball and not (body as Ball).freeze:
			var is_new_pass: bool = _cooldown_left <= 0.0
			_cooldown_left = cooldown
			_push(body as Ball, is_new_pass)


## Keeps the ball on its side of the blade; a new pass also cuts it.
func _push(ball: Ball, is_new_pass: bool) -> void:
	var up: Vector3 = global_basis.y.normalized()
	var forward: Vector3 = up.cross(ball.global_position - global_position) * _spin_sign()
	var blade_speed: float = forward.length() * deg_to_rad(absf(_spin_speed()))
	if forward.length_squared() < 0.0001:
		forward = global_basis.z  # dead centre: any side
	var away: Vector3 = forward.normalized() * (1.0 if is_ahead(ball.global_position) else -1.0)
	var target_speed: float = blade_speed * signf(away.dot(forward))
	if is_new_pass:
		target_speed += push_speed * ball.knockback
	var missing_speed: float = target_speed - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		var change: Vector3 = away * missing_speed
		var outward: Vector3 = away.cross(up) * signf(away.dot(forward)) * _spin_sign()
		if is_new_pass:
			change += outward * maxf(outward_speed * ball.knockback - ball.linear_velocity.dot(outward), 0.0)
		ball.apply_central_impulse(change * ball.mass)
		# Rolling along with it, or the floor would brake the skidding ball.
		ball.angular_velocity += up.cross(change) / ball.ball_radius
	if is_new_pass:
		_cut(ball, away, maxf(missing_speed, push_speed))


func _cut(ball: Ball, away: Vector3, strength: float) -> void:
	_flash()
	_play_sound(ball.global_position)
	ball.take_cut(ball.global_position - away * ball.ball_radius, away, strength)
	cut.emit(ball)


## True if a point is in front of the blade nearest to it, false if behind.
func is_ahead(point: Vector3) -> bool:
	var local: Vector3 = to_local(point)
	var nearest: float = INF
	for i: int in blade_count:
		# In the space of the first blade, which points along +X.
		var at: Vector3 = local.rotated(Vector3.UP, -TAU * i / blade_count)
		var share: float = clampf(inverse_lerp(inner_radius, _back_point(1.0).x, at.x), 0.0, 1.0)
		var middle: Vector3 = (_back_point(share) + _edge_point(share)) * 0.5
		var offset := Vector2(at.x - middle.x, at.z - middle.z)
		if offset.length() < absf(nearest):
			nearest = offset.length() * (1.0 if offset.y * _spin_sign() <= 0.0 else -1.0)
	return nearest >= 0.0


func _flash() -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	_set_flash(1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash, 1.0, 0.0, flash_duration)


func _set_flash(amount: float) -> void:
	for blade: MeshInstance3D in _blade_meshes:
		blade.set_instance_shader_parameter(&"flash", amount)


func _play_sound(at: Vector3) -> void:
	if cut_sound == null:
		return
	_sound_player.stream = cut_sound
	_sound_player.global_position = at  # where it hits, not at the post
	_sound_player.volume_db = cut_volume_db
	_sound_player.pitch_scale = 1.0 + randf_range(-cut_pitch_variation, cut_pitch_variation)
	_sound_player.play()


## 1 if the parent spins counter-clockwise seen from above, -1 if clockwise.
func _spin_sign() -> float:
	return -1.0 if _spin_speed() < 0.0 else 1.0


## Degrees per second.
func _spin_speed() -> float:
	# get(): in the editor the parent's script isn't running, only its values are there.
	var speed: Variant = get_parent().get(&"degrees_per_second")
	return speed if speed is float else 0.0


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for node: Node in _generated_nodes:
		node.free()
	_generated_nodes.clear()
	_blade_meshes.clear()
	var blade_mesh: Mesh = _build_blade_mesh()
	var trail_mesh: Mesh = _build_trail_mesh()
	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.08
	shaft_mesh.bottom_radius = 0.17
	shaft_mesh.height = reach * 0.4
	shaft_mesh.material = SHAFT_MATERIAL
	for i: int in blade_count:
		var turn := Basis(Vector3.UP, TAU * i / blade_count)
		_blade_meshes.append(_add_mesh(blade_mesh, Transform3D(turn, Vector3.ZERO)))
		_add_mesh(trail_mesh, Transform3D(turn, Vector3.ZERO))
		# Along the back of the blade, thin end outward.
		var along := Basis(Vector3.BACK, -PI * 0.5)
		_add_mesh(shaft_mesh, Transform3D(turn * along, turn * Vector3(shaft_mesh.height * 0.5, back_height, 0.0)))
		_add_hit_shapes(turn)


func _add_mesh(mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = at
	add_child(instance)
	_generated_nodes.append(instance)
	return instance


## Convex pieces along the blade; one hull would fill in the hook.
func _add_hit_shapes(turn: Basis) -> void:
	for start: int in range(0, SEGMENTS, SEGMENTS_PER_SHAPE):
		var points := PackedVector3Array()
		for i: int in [start, mini(start + SEGMENTS_PER_SHAPE, SEGMENTS)]:
			var share: float = float(i) / SEGMENTS
			for lift: Vector3 in [Vector3.UP * 0.08, Vector3.DOWN * 0.08]:
				points.append(turn * (_back_point(share) + lift))
				points.append(turn * (_edge_point(share) + lift))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var collision := CollisionShape3D.new()
		collision.shape = shape
		add_child(collision)
		_generated_nodes.append(collision)


## Point on the blunt back of the first blade (which points along +X);
## share: 0 at the post, 1 at the tip.
func _back_point(share: float) -> Vector3:
	var height: float = lerpf(back_height, edge_height, pow(share, 3.0))
	# The tip ends up at `reach` from the middle, however far it hooks.
	var tip_out: float = sqrt(maxf(reach * reach - hook * hook, 0.0))
	return Vector3(lerpf(inner_radius, maxf(tip_out, inner_radius), share), height, -hook * share * share * _spin_sign())


## Point on the cutting edge, which leads the way.
func _edge_point(share: float) -> Vector3:
	# Narrows slowly, so the edge keeps curving inward with the hook, like a sickle's.
	var fullness: float = smoothstep(-0.15, 0.2, share) * pow(1.0 - share, 0.6)
	var point: Vector3 = _back_point(share) + Vector3(0.0, 0.0, -blade_width * fullness * _spin_sign())
	point.y = lerpf(point.y, edge_height, fullness)
	return point


## A wedge: thick along the back, sharp at the edge.
func _build_blade_mesh() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)  # flat faces
	for i: int in SEGMENTS:
		var near: float = float(i) / SEGMENTS
		var far: float = float(i + 1) / SEGMENTS
		var near_thick: Vector3 = Vector3.UP * back_thickness * 0.5 * sqrt(1.0 - near)
		var far_thick: Vector3 = Vector3.UP * back_thickness * 0.5 * sqrt(1.0 - far)
		var near_back: Vector3 = _back_point(near)
		var far_back: Vector3 = _back_point(far)
		var near_edge: Vector3 = _edge_point(near)
		var far_edge: Vector3 = _edge_point(far)
		for side: float in [1.0, -1.0]:  # top and bottom
			var near_top: Vector3 = near_back + near_thick * side
			var far_top: Vector3 = far_back + far_thick * side
			# Split where the pale edge ends, so that line runs smoothly.
			var near_split: Vector3 = near_edge.lerp(near_top, PALE_SHARE)
			var far_split: Vector3 = far_edge.lerp(far_top, PALE_SHARE)
			if side > 0.0:
				_add_quad(surface, near_top, near_split, far_split, far_top, 0.5, PALE_SHARE * 0.5)
				_add_quad(surface, near_split, near_edge, far_edge, far_split, PALE_SHARE * 0.5, 0.0)
			else:
				_add_quad(surface, far_top, far_split, near_split, near_top, 0.5, PALE_SHARE * 0.5)
				_add_quad(surface, far_split, far_edge, near_edge, near_split, PALE_SHARE * 0.5, 0.0)
		_add_quad(surface, near_back - near_thick, near_back + near_thick, far_back + far_thick, far_back - far_thick, 0.5, 0.5)
	surface.generate_normals()
	surface.set_material(BLADE_MATERIAL)
	return surface.commit()


## Corners in order around the face: two of them (first, last) with back_v, the
## others with edge_v. Mirrored blades need the other winding.
func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, back_v: float, edge_v: float) -> void:
	var corners: Array[Vector3] = [a, b, c, a, c, d]
	var heights: Array[float] = [back_v, edge_v, edge_v, back_v, edge_v, back_v]
	for i: int in 6:
		var index: int = i if _spin_sign() < 0.0 else 5 - i
		surface.set_uv(Vector2(0.0, heights[index]))
		surface.add_vertex(corners[index])


## A flat fan behind the outer part of the blade, for the speed lines.
func _build_trail_mesh() -> Mesh:
	const STEPS: int = 12
	var sweep: float = deg_to_rad(38.0)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in SEGMENTS:
		for step: int in STEPS:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var across: float = float(i + corner.x) / SEGMENTS
				var back: float = float(step + corner.y) / STEPS
				surface.set_uv(Vector2(across, back))
				var point: Vector3 = _back_point(lerpf(0.4, 1.0, across))
				point.y = 0.15  # near the floor, so the lines don't cover the blade's back
				surface.add_vertex(point.rotated(Vector3.UP, -sweep * back * _spin_sign()))
	surface.set_material(TRAIL_MATERIAL)
	return surface.commit()
