class_name SerpentCrossing
extends Node3D
## The giant serpent's body where it goes right across its arena, from one hole into
## another. It can stay there as a wall for a while, as the serpent goes on with something
## else, then slides out after its head. TreeSerpent moves the head, and the body until
## it's in the other hole; from then on it goes on by itself.
## Origin: the middle of the arena, on its floor.

enum State { AWAY, COMING, LYING, LEAVING }

const RINGS: int = 64
const SOLID_PARTS: int = 12
## Of the way: it goes on for this long behind the wall, so that its whole head fits.
const BEHIND_WALL: float = 4.0
## Height of its middle in the holes, low enough that no ball gets through below, and on the floor.
const HOLE_HEIGHT: float = 1.85
const FLOOR_HEIGHT: float = 1.08
## From full girth to the tip of its tail.
const TAIL: float = 14.0

@export var girth: float = 1.15
## How long it is when it just passes through.
@export_range(10.0, 100.0, 1.0, "suffix:m") var body_length: float = 30.0
## How fast it slides while it lies there...
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var crawl_speed: float = 1.5
## ...and as it leaves.
@export_range(1.0, 100.0, 1.0, "suffix:m/s") var leave_speed: float = 34.0
## Where it hides the ball from the camera there's a round window in it, this wide.
@export_range(0.0, 5.0, 0.05, "suffix:m") var window_radius: float = 1.15

var state: State = State.AWAY
## Along the way, where its nose is (or would be).
var front: float = 0.0

## On the floor.
var _way := Curve3D.new()
## Up to the other hole.
var _length: float = 1.0
var _body_length: float = INF
## Of its first part, as it leaves its hole.
var _first_height: float = HOLE_HEIGHT
var _shapes: Array[CollisionShape3D] = []

@onready var _tube: SerpentTube = $Tube
@onready var _solid: AnimatableBody3D = $Solid


func _ready() -> void:
	_way.bake_interval = 0.4
	for i: int in SOLID_PARTS:
		var shape := CollisionShape3D.new()
		shape.shape = CapsuleShape3D.new()
		shape.disabled = true
		_solid.add_child(shape)
		_shapes.append(shape)
	vanish()


## All on the floor: out of one hole, past a place and into another hole.
func aim(from: Vector3, through: Vector3, to: Vector3) -> void:
	var along: Vector3 = (to - from).normalized()
	var before: float = from.distance_to(through) * 0.33
	var after: float = through.distance_to(to) * 0.33
	var outward: Vector3 = to.normalized()
	_way.clear_points()
	_way.add_point(from, Vector3.ZERO, (through - from) * 0.33)
	_way.add_point(through, -along * before, along * after)
	_way.add_point(to, -outward * after, outward)
	_way.add_point(to + outward * BEHIND_WALL)
	_length = _way.get_baked_length() - BEHIND_WALL


## Of its whole way, until its head is out of sight.
func get_way_length() -> float:
	return _length + BEHIND_WALL


func get_place(at: float) -> Vector3:
	var place: Vector3 = _way.sample_baked(clampf(at, 0.0, get_way_length()), true)
	var high: float = _first_height if at < _length * 0.5 else HOLE_HEIGHT
	return place + Vector3.UP * lerpf(high, FLOOR_HEIGHT, smoothstep(0.0, 5.5, minf(at, _length - at)))


## The place on its way that is closest to another one, on the floor.
func get_closest(place: Vector3) -> Vector3:
	return _way.get_closest_point(place * Vector3(1.0, 0.0, 1.0))


func get_closest_offset(place: Vector3) -> float:
	return _way.get_closest_offset(place * Vector3(1.0, 0.0, 1.0))


## From the middle of its way, on the floor.
func get_distance(place: Vector3) -> float:
	return (place * Vector3(1.0, 0.0, 1.0)).distance_to(get_closest(place))


## Which side of it a place is on: 1 or -1.
func get_side(place: Vector3) -> float:
	var at: float = get_closest_offset(place)
	var along: Vector3 = _way.sample_baked(minf(at + 0.5, get_way_length())) - _way.sample_baked(maxf(at - 0.5, 0.0))
	return 1.0 if (place - get_closest(place)).dot(along.cross(Vector3.UP)) >= 0.0 else -1.0


## It's in the way, or about to be.
func is_there() -> bool:
	return state != State.AWAY


## `first_height`: of its middle in the hole it comes out of.
func come(to_front: float, first_height: float) -> void:
	state = State.COMING
	front = to_front
	_first_height = maxf(first_height, HOLE_HEIGHT)
	_body_length = INF


## Its head is in the other hole.
func arrive(stays: bool) -> void:
	front = get_way_length()
	_first_height = HOLE_HEIGHT
	_lay_shapes()
	if stays:
		state = State.LYING
	else:
		state = State.LEAVING
		_body_length = maxf(body_length, front)


## The end of its tail comes out of the first hole now.
func leave() -> void:
	if state == State.LYING:
		state = State.LEAVING
		_body_length = front + TAIL


func vanish() -> void:
	state = State.AWAY
	_tube.hide()
	for shape: CollisionShape3D in _shapes:
		shape.disabled = true


## Follows the ball as it's drawn, between two physics frames.
func show_ball(ball: Ball) -> void:
	if state != State.AWAY:
		var at: Vector3 = ball.get_global_transform_interpolated().origin
		_tube.set_instance_shader_parameter(&"window", Vector4(at.x, at.y, at.z, window_radius))


## `ball_at`: in this node's space. It never becomes solid around the ball.
func advance(delta: float, ball_at: Vector3, ball_radius: float) -> void:
	if state == State.LYING:
		front += crawl_speed * delta
	elif state == State.LEAVING:
		front += leave_speed * delta
		if front - _body_length > _length:
			vanish()
	if state in [State.LYING, State.LEAVING]:
		_update_shapes(ball_at, ball_radius)
	if state != State.AWAY:
		_draw_body()


func _get_girth(behind: float) -> float:
	var end: float = smoothstep(_body_length - TAIL, _body_length, behind) if _body_length < INF else 0.0
	return girth * lerpf(0.62, 1.0, smoothstep(2.0, 9.0, behind)) * sqrt(1.0 - end)


func _draw_body() -> void:
	var first: float = minf(front - 1.5, _length + 1.5)
	var last: float = maxf(front - _body_length, 0.0)
	_tube.visible = first > last + 0.1
	if not _tube.visible:
		return
	var middles := PackedVector3Array()
	var thicknesses := PackedFloat32Array()
	var distances := PackedFloat32Array()
	for ring: int in RINGS + 1:
		var at: float = lerpf(first, last, float(ring) / RINGS)
		middles.append(get_place(at))
		thicknesses.append(maxf(_get_girth(front - at), 0.01))
		distances.append(front - at)
	_tube.set_rings(middles, thicknesses, distances)


func _lay_shapes() -> void:
	for i: int in SOLID_PARTS:
		var from: Vector3 = get_place(_length * i / SOLID_PARTS)
		var to: Vector3 = get_place(_length * (i + 1) / SOLID_PARTS)
		var capsule := _shapes[i].shape as CapsuleShape3D
		capsule.radius = girth * 0.95
		capsule.height = from.distance_to(to) + capsule.radius * 2.0
		_shapes[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5)


func _update_shapes(ball_at: Vector3, ball_radius: float) -> void:
	for i: int in SOLID_PARTS:
		var from: float = _length * i / SOLID_PARTS
		# Not where only the thin end of its tail is left.
		if front - _body_length + TAIL * 0.4 > from:
			_shapes[i].disabled = true
		elif _shapes[i].disabled:
			var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(ball_at, get_place(from), get_place(_length * (i + 1) / SOLID_PARTS))
			_shapes[i].disabled = nearest.distance_to(ball_at) < girth * 0.95 + ball_radius + 0.05
