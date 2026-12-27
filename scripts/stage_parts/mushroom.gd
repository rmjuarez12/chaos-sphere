@tool
class_name Mushroom
extends StaticBody3D
## Bouncy mushroom: whenever the ball touches its cap, it throws it along local
## -Z to the same spot every time, onto a higher floor or the next mushroom.
## Tilting still steers the flight, but more gently than usual. The cap leans
## toward where it throws. A floor above has to start at least 4 m away for a
## rise of 6 m.
## Origin: the very top of the cap. The stem goes down from there.

## Emitted each time it throws the ball (hook for effects).
signal bounced(ball: Ball)

const CORNERS: int = 24
const RINGS: int = 5
## How high the cap is, compared with its radius.
const CAP_SHAPE: float = 0.38
## The cap feels the ball this far around it.
const REACH: float = 0.12
## It doesn't throw again this soon, while the ball is still leaving.
const PAUSE: float = 0.25

@export_range(0.5, 6.0, 0.05, "suffix:m") var radius: float = 1.5:
	set(value):
		radius = value
		_queue_rebuild()
## From the top of the cap down to the floor.
@export_range(0.3, 80.0, 0.1, "suffix:m") var height: float = 0.7:
	set(value):
		height = value
		_queue_rebuild()
## How far the cap leans toward where it throws the ball.
@export_range(0.0, 30.0, 0.5, "suffix:°") var lean_degrees: float = 9.0:
	set(value):
		lean_degrees = value
		_queue_rebuild()

@export_group("Throw")
## How much higher than the top of the cap the ball should land.
@export_range(-25.0, 25.0, 0.1, "suffix:m") var rise: float = 5.0
## How far ahead the ball lands there, without steering.
@export_range(0.0, 40.0, 0.1, "suffix:m") var carry: float = 7.0
## How far the arc goes above the higher end of the flight.
@export_range(0.5, 10.0, 0.1, "suffix:m") var clearance: float = 2.0
## How much of the usual steering works until the ball lands.
@export_range(0.0, 1.0, 0.01) var steering: float = 0.35
## Most speed the ball keeps as it lands, without a bounce, so that a small floor
## can catch it. 0 = all of it.
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var landing_speed: float = 0.0

@export_group("Look")
@export var cap_material: Material = preload("res://materials/stages/mushroom_cap.tres")
@export var stem_material: Material = preload("res://materials/stages/mushroom_stem.tres")

@export_group("Sound")
## Swap for any AudioStream, or clear it for none.
@export var bounce_sound: AudioStream = preload("res://assets/audio/mushroom_bounce.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var bounce_volume_db: float = -10.0

var _ball_throw := BallThrow.new()
var _pause_left: float = 0.0
## The ball it has just thrown, which goes through the cap while it leaves.
var _leaving_ball: Ball
var _trigger: Area3D
var _cap: Node3D
var _generated_nodes: Array[Node] = []
var _rebuild_queued: bool = false

@onready var _sound_player: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())


## Where the ball comes down, without steering.
func get_landing() -> Vector3:
	return global_position - global_basis.z.normalized() * carry + Vector3.UP * rise


func _physics_process(delta: float) -> void:
	_ball_throw.update(delta)
	_pause_left = maxf(_pause_left - delta, 0.0)
	if _pause_left > 0.0:
		return
	if _leaving_ball != null:
		remove_collision_exception_with(_leaving_ball)
		_leaving_ball = null
	for body: Node3D in _trigger.get_overlapping_bodies():
		# Not from below, and not a held ball (game over, time over).
		if body is Ball and not (body as Ball).freeze and body.global_position.y > global_position.y - _cap_height():
			_throw(body as Ball)


func _throw(ball: Ball) -> void:
	_pause_left = PAUSE
	# Touched from behind, the cap itself would be in the way and slow it down.
	_leaving_ball = ball
	add_collision_exception_with(ball)
	for other: Node in get_tree().get_nodes_in_group(&"mushrooms"):
		(other as Mushroom)._ball_throw.stop()  # its own steering counts from here on
	# From wherever it touches the cap, so that it always goes equally high.
	var climb: float = global_position.y + rise + ball.ball_radius - ball.global_position.y
	_ball_throw.steering = steering
	_ball_throw.landing_speed = landing_speed
	_ball_throw.start(ball,
		BallThrow.get_velocity(ball.global_position, get_landing(), climb, clearance, ball.gravity_strength),
		BallThrow.get_air_time(climb, clearance, ball.gravity_strength))
	if bounce_sound != null:
		_sound_player.stream = bounce_sound
		_sound_player.volume_db = bounce_volume_db
		_sound_player.play()
	_wobble()
	bounced.emit(ball)


func _wobble() -> void:
	_cap.scale = Vector3(1.25, 0.55, 1.25)
	create_tween().tween_property(_cap, "scale", Vector3.ONE, 0.7) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _cap_height() -> float:
	return radius * CAP_SHAPE


func _queue_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for node: Node in _generated_nodes:
		remove_child(node)
		node.queue_free()
	_generated_nodes.clear()

	var lean := Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(lean_degrees)), Vector3.DOWN * _cap_height())
	_add_collision(self, _dome(0.0), lean)
	_trigger = Area3D.new()
	_trigger.collision_layer = 0
	_trigger.collision_mask = 1  # the ball
	_trigger.monitorable = false
	_add_collision(_trigger, _dome(REACH), lean)
	_add_generated(_trigger)

	# Squashes around the bottom of the cap.
	_cap = Node3D.new()
	_cap.transform = lean
	var cap_mesh := MeshInstance3D.new()
	cap_mesh.mesh = _create_cap_mesh()
	cap_mesh.set_instance_shader_parameter(&"cap_radius", radius)
	_cap.add_child(cap_mesh)
	_add_generated(_cap)

	var stem_height: float = height - _cap_height() * 0.8
	if stem_height > 0.0:
		var stem := CylinderMesh.new()
		stem.top_radius = radius * 0.34
		stem.bottom_radius = radius * 0.34 if height > 8.0 else radius * 0.46
		stem.height = stem_height
		stem.radial_segments = 16
		stem.material = stem_material
		var stem_mesh := MeshInstance3D.new()
		stem_mesh.mesh = stem
		stem_mesh.position = Vector3.DOWN * (height - stem_height * 0.5)
		_add_generated(stem_mesh)
		var stem_shape := CylinderShape3D.new()
		stem_shape.radius = radius * 0.36
		stem_shape.height = stem_height
		var stem_collision := CollisionShape3D.new()
		stem_collision.shape = stem_shape
		stem_collision.position = stem_mesh.position
		_add_generated(stem_collision)


## Rings of the cap from the rim to the top, `more` larger than it is.
func _dome(more: float) -> Array[PackedVector3Array]:
	var rings: Array[PackedVector3Array] = []
	for ring: int in RINGS:
		var up: float = PI * 0.5 * ring / RINGS
		var points := PackedVector3Array()
		for corner: int in CORNERS:
			var turn: float = TAU * corner / CORNERS
			points.append(Vector3(sin(turn) * cos(up) * (radius + more), sin(up) * (_cap_height() + more), cos(turn) * cos(up) * (radius + more)))
		rings.append(points)
	return rings


func _add_collision(to: Node3D, rings: Array[PackedVector3Array], pose: Transform3D) -> void:
	var points := PackedVector3Array([Vector3.UP * (rings[0][0].length() * CAP_SHAPE)])
	for ring: PackedVector3Array in rings:
		points.append_array(ring)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = pose
	if to == self:
		_add_generated(collision)
	else:
		to.add_child(collision)


func _create_cap_mesh() -> ArrayMesh:
	var rings: Array[PackedVector3Array] = _dome(0.0)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in RINGS:
		for corner: int in CORNERS:
			var next: int = (corner + 1) % CORNERS
			if ring == RINGS - 1:
				for point: Vector3 in [rings[ring][corner], Vector3.UP * _cap_height(), rings[ring][next]]:
					surface.add_vertex(point)
			else:
				for point: Vector3 in [rings[ring][corner], rings[ring + 1][corner], rings[ring][next],
						rings[ring][next], rings[ring + 1][corner], rings[ring + 1][next]]:
					surface.add_vertex(point)
	surface.index()
	surface.generate_normals()
	surface.set_material(cap_material)
	var mesh: ArrayMesh = surface.commit()
	# The pale underside.
	surface.clear()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: int in CORNERS:
		for point: Vector3 in [rings[0][corner], rings[0][(corner + 1) % CORNERS], Vector3.DOWN * 0.05]:
			surface.add_vertex(point)
	surface.generate_normals()
	surface.set_material(stem_material)
	return surface.commit(mesh)


func _add_generated(node: Node) -> void:
	add_child(node)
	_generated_nodes.append(node)
