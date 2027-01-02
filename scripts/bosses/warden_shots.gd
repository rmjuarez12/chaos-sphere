class_name WardenShots
extends Node3D
## The many small things that fly low over the floor of the Warden's hall: shards of ice,
## embers, little cogwheels and seeds. They only go straight on, so there's always a gap to find.
## They aren't bodies: whether one hits the ball is a matter of its distance.
## Origin: the middle of the hall, on its floor.

signal hit(ball: Ball)

enum Kind { SHARD, EMBER, COG, SEED }

const MOST: int = 160
const RADIUS: float = 0.42
const HEIGHT: float = 0.6
const GROW_TIME: float = 0.2
const SHRINK_TIME: float = 0.25
const ICE: Material = preload("res://materials/stages/icicle.tres")
const EMBER: Material = preload("res://materials/stages/world_ember.tres")
const SEED: Material = preload("res://materials/stages/world_seed.tres")
const BRASS: Material = preload("res://materials/stages/clock_brass.tres")

## They're gone where the hall ends.
var hall_radius: float = 15.0
## Further out than this a hit pushes the ball along the edge at most, not toward it.
var safe_radius: float = INF
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 3.5


class Shot:
	var kind: Kind
	var place: Vector3
	var velocity: Vector3
	var age: float = 0.0
	var life: float


var _shots: Array[Shot] = []
var _drawn: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	for kind: int in Kind.size():
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _create_mesh(kind as Kind)
		many.instance_count = MOST
		many.visible_instance_count = 0
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = many
		# Moved in _process() instead.
		drawn.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		drawn.custom_aabb = AABB(Vector3(-20.0, -1.0, -20.0), Vector3(40.0, 4.0, 40.0))
		add_child(drawn)
		_drawn.append(drawn)


## `reach`: how far it flies, if the hall doesn't end before.
func shoot(kind: Kind, from: Vector3, velocity: Vector3, reach: float = 40.0) -> void:
	if _shots.size() >= MOST:
		return
	var shot := Shot.new()
	shot.kind = kind
	shot.place = from * Vector3(1.0, 0.0, 1.0)
	shot.velocity = velocity
	shot.life = reach / velocity.length()
	_shots.append(shot)


## `count` of them, evenly all around. `turn`: where the first one goes, in radians.
func shoot_ring(kind: Kind, middle: Vector3, start: float, count: int, turn: float, speed: float, reach: float = 40.0) -> void:
	for i: int in count:
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, turn + TAU * i / count)
		shoot(kind, middle + way * start, way * speed, reach)


func clear() -> void:
	_shots.clear()


func get_count() -> int:
	return _shots.size()


## How far a place is from being hit `ahead` seconds from now; less than 0 = it would be.
func get_distance(place: Vector3, ahead: float = 0.0) -> float:
	var nearest: float = INF
	for shot: Shot in _shots:
		if shot.age + ahead < shot.life:
			nearest = minf(nearest, (shot.place + shot.velocity * ahead).distance_squared_to(place))
	return sqrt(nearest) - RADIUS - 0.62


func advance(delta: float, ball: Ball, can_hit: bool) -> void:
	if _shots.is_empty():
		return
	var at: Vector3 = to_local(ball.global_position) if ball != null else Vector3.UP * 99.0
	var reach: float = RADIUS + (ball.ball_radius * 0.85 if ball != null else 0.0)
	for i: int in range(_shots.size() - 1, -1, -1):
		var shot: Shot = _shots[i]
		shot.age += delta
		shot.place += shot.velocity * delta
		if shot.place.length() > hall_radius - RADIUS:
			shot.life = minf(shot.life, shot.age + SHRINK_TIME * 0.4)
		if shot.age >= shot.life:
			_shots.remove_at(i)
		elif can_hit and at.y < HEIGHT + reach and Vector2(at.x - shot.place.x, at.z - shot.place.z).length() < reach:
			_shots.remove_at(i)
			if CharacterHandling.shrugs_off(ball, to_global(shot.place + Vector3.UP * HEIGHT)):
				continue
			can_hit = false
			_push(ball, shot.velocity.normalized())


func _push(ball: Ball, way: Vector3) -> void:
	var out: Vector3 = to_local(ball.global_position) * Vector3(1.0, 0.0, 1.0)
	if out.length() > safe_radius and way.dot(out) > 0.0:
		way = (way.slide(out.normalized()) - out.normalized() * 0.3).normalized()
	var away: Vector3 = global_basis * way
	var missing_speed: float = push_speed * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	ball.take_cut(ball.global_position - away * ball.ball_radius, away, push_speed)
	hit.emit(ball)


func _process(_delta: float) -> void:
	var counts: Array[int] = [0, 0, 0, 0]
	var tick: float = 1.0 / Engine.physics_ticks_per_second
	var behind: float = (1.0 - Engine.get_physics_interpolation_fraction()) * tick
	for shot: Shot in _shots:
		var age: float = maxf(shot.age - behind, 0.0)
		var size: float = minf(smoothstep(0.0, GROW_TIME, age), smoothstep(0.0, SHRINK_TIME, shot.life - age))
		var way: Vector3 = shot.velocity.normalized()
		var turned := Basis(way, Vector3.UP, way.cross(Vector3.UP))
		if shot.kind == Kind.COG:
			turned = turned * Basis(Vector3.BACK, -age * shot.velocity.length() / RADIUS)
		elif shot.kind == Kind.EMBER:
			size *= 1.0 + 0.12 * sin(age * 22.0)
		var place: Vector3 = shot.place - shot.velocity * behind + Vector3.UP * HEIGHT
		_drawn[shot.kind].multimesh.set_instance_transform(counts[shot.kind], Transform3D(turned.scaled(Vector3.ONE * maxf(size, 0.01)), place))
		counts[shot.kind] += 1
	for kind: int in Kind.size():
		_drawn[kind].multimesh.visible_instance_count = counts[kind]


## Flies along its X axis.
func _create_mesh(kind: Kind) -> Mesh:
	match kind:
		Kind.COG:
			return GearMesh.create(RADIUS * 1.35, 0.3, 8, 0, BRASS)
		Kind.SEED:
			var drop := SurfaceTool.new()
			drop.begin(Mesh.PRIMITIVE_TRIANGLES)
			var head := SphereMesh.new()
			head.radius = RADIUS * 0.95
			head.height = RADIUS * 1.9
			head.radial_segments = 12
			head.rings = 6
			var tip := CylinderMesh.new()
			tip.top_radius = 0.0
			tip.bottom_radius = RADIUS * 0.8
			tip.height = RADIUS * 1.9
			tip.radial_segments = 12
			tip.rings = 1
			MeshBuilder.append(drop, head, Transform3D(Basis.IDENTITY, Vector3.ZERO))
			MeshBuilder.append(drop, tip, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.LEFT * RADIUS * 1.35))
			var seed_mesh: ArrayMesh = drop.commit()
			seed_mesh.surface_set_material(0, SEED)
			return seed_mesh
		Kind.EMBER:
			var ball := SphereMesh.new()
			ball.radius = RADIUS * 1.05
			ball.height = RADIUS * 2.1
			ball.radial_segments = 12
			ball.rings = 6
			ball.material = EMBER
			return ball
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = RADIUS * 0.8
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 1
	var tail := cone.duplicate() as CylinderMesh
	tail.height = 0.4
	MeshBuilder.append(surface, cone, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.RIGHT * 0.3))
	MeshBuilder.append(surface, tail, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.LEFT * 0.4))
	var mesh: ArrayMesh = surface.commit()
	mesh.surface_set_material(0, ICE)
	return mesh
