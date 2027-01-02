class_name WardenWorlds
extends Node3D
## What the Warden calls into its hall from the worlds it has made, in the second phase of
## its fight. Each attack combines them in one of a few ways (PLANS), never the same twice in
## a row, and never quite on the same beat. It starts with a ray from its sword to the trophy
## of its first world. After each hit everything comes faster.
##   Ice (World 2): icicles fall where the ball is, or where it's going. A moment later
##     they burst into shards.
##   Fire (World 4): two jets of flame around the Warden that turn like a wheel, first
##     one way and then the other, and rings of embers.
##   Gears (World 1): giant cogwheels roll across the hall, right through where the ball
##     is, some of them two at a time on tracks that cross there, and the Warden tosses
##     fans and spirals of little ones.
##   Jungle (World 3): snapping plants grow out of the floor, one under the ball and one to
##     either side of it, and spit seeds at it once they've snapped shut (see WorldPlant).
## After each of them a piece of the Warden's own armor falls off (WardenArmorPiece). It throws
## the ball at the light in the Warden's chest.
## Origin: the middle of the hall, on its floor.

## A giant cogwheel hits the ball (hook for damage). What icicles and flames do, the Level hears from them.
signal struck(ball: Ball)
## One of the small things hits it.
signal grazed(ball: Ball)
## It has sent the next icicle, flame or gear.
signal sent
## A ring, a fan or a part of a spiral of small things starts.
signal tossed

enum Attack { ICE_AND_GEARS, FIRE_AND_JUNGLE, EVERYTHING }
enum Stream { ICICLE, GEAR, FIRE, EMBER_RING, COG_SPIRAL, COG_FAN, PLANTS, GEAR_CROSS }

## In the last one the clockwork world never comes together with fire and jungle: that would
## leave no way out. What can come in each attack: [what, when the first one, time between them, how many].
const PLANS: Dictionary[Attack, Array] = {
	Attack.ICE_AND_GEARS: [
		[[Stream.ICICLE, 0.35, 1.25, 8], [Stream.COG_FAN, 2.0, 3.0, 3], [Stream.GEAR, 3.3, 3.0, 2], [Stream.GEAR_CROSS, 9.3, 0.0, 1]],
		[[Stream.GEAR, 0.4, 2.8, 2], [Stream.GEAR_CROSS, 6.0, 3.0, 2], [Stream.ICICLE, 1.4, 1.35, 7], [Stream.COG_FAN, 4.4, 3.2, 2]],
		[[Stream.COG_FAN, 0.4, 2.8, 4], [Stream.ICICLE, 1.2, 1.3, 7], [Stream.GEAR_CROSS, 3.0, 5.0, 2]],
	],
	Attack.FIRE_AND_JUNGLE: [
		[[Stream.FIRE, 0.0, 0.0, 1], [Stream.PLANTS, 1.6, 1.8, 5], [Stream.EMBER_RING, 3.0, 2.0, 4]],
		[[Stream.PLANTS, 0.3, 1.7, 6], [Stream.FIRE, 1.8, 0.0, 1], [Stream.EMBER_RING, 4.4, 1.9, 4]],
		[[Stream.EMBER_RING, 0.4, 2.1, 5], [Stream.PLANTS, 1.3, 1.9, 5], [Stream.FIRE, 3.2, 0.0, 1]],
	],
	Attack.EVERYTHING: [
		[[Stream.COG_SPIRAL, 0.4, 0.3, 19], [Stream.GEAR_CROSS, 1.6, 2.4, 2], [Stream.FIRE, 7.0, 0.0, 1],
				[Stream.PLANTS, 8.6, 2.4, 4], [Stream.ICICLE, 9.8, 2.4, 3], [Stream.EMBER_RING, 9.6, 2.7, 3]],
		[[Stream.PLANTS, 0.3, 2.3, 4], [Stream.FIRE, 0.6, 0.0, 1], [Stream.ICICLE, 2.6, 2.3, 3], [Stream.EMBER_RING, 3.2, 2.8, 2],
				[Stream.COG_SPIRAL, 12.0, 0.3, 20], [Stream.GEAR_CROSS, 13.0, 2.4, 2]],
	],
}
## Whose trophy the ray goes to.
const TROPHIES: Dictionary[Stream, int] = {
	Stream.ICICLE: 0, Stream.FIRE: 1, Stream.EMBER_RING: 1, Stream.GEAR: 2, Stream.COG_SPIRAL: 2, Stream.COG_FAN: 2, Stream.PLANTS: 3, Stream.GEAR_CROSS: 2,
}

const ICICLE: PackedScene = preload("res://scenes/stage_parts/falling_icicle.tscn")
const JET: PackedScene = preload("res://scenes/stage_parts/fire_jet.tscn")
const PIECE: PackedScene = preload("res://scenes/bosses/warden_armor_piece.tscn")
const SHADOW: Material = preload("res://materials/stages/world_shadow.tres")
const ICICLES: int = 5
const GEARS: int = 6
## Between two whose tracks cross: the second one comes this much later, so they never meet.
const CROSS_DELAY: float = 0.45
const CROSS_DEGREES: float = 55.0
## Two groups of them.
const PLANTS: int = 6
const PLANTS_AT_ONCE: int = 3
## With two, there's always half the hall between them.
const JETS: int = 2
## Nothing lands closer to the Warden than this.
const AROUND_WARDEN: float = 3.2
const GEAR_AROUND_WARDEN: float = 3.7
const PLANT_AROUND_WARDEN: float = 4.9
const FLAME_RADIUS: float = 0.7
## Well away from the Warden, so its legs never hide where a flame starts.
const FLAME_START: float = 4.5
const SHOT_START: float = 2.4
## From the swing of its hand until something flies.
const TOSS_TIME: float = 0.35
## Of the ray to each world's trophy: ice, volcano, clockwork, jungle.
const RAY_COLORS: Array[Color] = [Color(0.6, 0.92, 1.0), Color(1.0, 0.5, 0.15), Color(1.0, 0.82, 0.35), Color(0.5, 1.0, 0.35)]
const RAY_TIME: float = 0.8

@export_range(5.0, 50.0, 0.1, "suffix:m") var hall_radius: float = 15.0
## Of ice, volcano, clockwork and jungle. Optional.
@export var trophies: Array[Node3D] = []

## After any hit, nothing else hurts the ball for this long: it may have been
## pushed right into the next one.
@export_range(0.0, 5.0, 0.05, "suffix:s") var mercy_time: float = 1.0

@export_group("Rhythm")
## How fast everything comes and flies in each attack: 2 = twice as fast.
@export var paces: Array[float] = [1.15, 1.25, 1.3]
## Each time a bit faster or slower than that (share of it).
@export_range(0.0, 0.5, 0.01) var pace_spread: float = 0.08
## Everything but the first one may come this much later than planned, unless it all comes at once.
@export_range(0.0, 5.0, 0.1, "suffix:s") var most_delay: float = 1.4
## How much sooner or later than planned the next one comes, in each attack (share of the
## time between two).
@export var jitters: Array[float] = [0.35, 0.35, 0.35]

@export_group("Ice")
@export_range(0.1, 5.0, 0.05, "suffix:s") var icicle_warning: float = 0.95
## How far ahead of the ball they fall, in turn: some where it is, some where it will be.
@export var icicle_leads: Array[float] = [0.2, 0.7]
## How long one stays stuck in the floor before it bursts; it trembles at the end.
@export_range(0.1, 10.0, 0.1, "suffix:s") var icicle_stay: float = 0.9
## In each attack.
@export var shard_counts: Array[int] = [4, 5, 5]
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var shard_speed: float = 5.0
@export_range(1.0, 40.0, 0.5, "suffix:m") var shard_reach: float = 8.0

@export_group("Fire")
@export_range(0.1, 5.0, 0.05, "suffix:s") var fire_warning: float = 1.4
@export_range(0.5, 20.0, 0.1, "suffix:s") var fire_time: float = 8.0
## As it starts and as it ends.
@export var fire_turn_speeds := Vector2(23.0, 32.0)
@export_range(1, 40, 1) var ring_size: int = 10
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var ring_speed: float = 4.0

@export_group("Jungle")
## How far ahead of the ball the one in the middle shoots up.
@export_range(0.0, 3.0, 0.05, "suffix:s") var plant_lead: float = 0.35
## From there to those beside it.
@export_range(2.0, 12.0, 0.1, "suffix:m") var plant_spacing: float = 4.6
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var seed_speed: float = 5.5
## Of the plants that come together, in each attack. The one in the middle never spits.
@export var seed_counts: Array[int] = [1, 2, 2]
## A ball closer to the plant than this is spared: nobody could get out of the way.
@export_range(0.0, 20.0, 0.1, "suffix:m") var seed_least_distance: float = 3.8

@export_group("Gears")
@export_range(1, 12, 1) var spiral_arms: int = 3
@export_range(0.0, 90.0, 0.5, "suffix:°") var spiral_step: float = 13.0
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var spiral_speed: float = 5.0
@export_range(1, 15, 1) var fan_size: int = 5
@export_range(0.0, 90.0, 0.5, "suffix:°") var fan_step: float = 20.0
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var fan_speed: float = 5.0

var attack: Attack = Attack.ICE_AND_GEARS
var is_running: bool = false

var _ball: Ball
## Where the Warden stands.
var _center: Vector3
var _time: float = 0.0
## What comes in this attack, how many of each have, and when the next one does.
var _plan: Array = []
var _sent: Array[int] = []
var _next_times: Array[float] = []
var _pace: float = 1.0
## When the fire slows down and turns around (share of its time).
var _turning_point: float = 0.5
## Since the fire's warning began, -1 = there's none.
var _fire_time: float = -1.0
## Until what its hand swings for flies, -1 = nothing.
var _toss_time: float = -1.0
var _tossed_what: Stream
var _tossed_number: int
var _ring_turn: float = 0.0
var _shots := WardenShots.new()
var _mercy_left: float = 0.0
var _icicles: Array[FallingIcicle] = []
## Seconds since each came loose, -1 = it's not there.
var _icicle_ages: Array[float] = []
var _gears: Array[WorldGear] = []
var _plants: Array[WorldPlant] = []
var _jets: Array[FireJet] = []
var _wheel := Node3D.new()
var _spokes: Array[MeshInstance3D] = []
var _turn_way: float = 1.0
## Where the first cogwheel comes from; the next one comes from the other side.
var _gear_side: float = 1.0
var _piece: WardenArmorPiece
var _ray := MeshInstance3D.new()
var _ray_time: float = 0.0
var _ray_from: Node3D
var _ray_offset: Vector3
var _ray_to: Vector3


func _ready() -> void:
	_shots.hall_radius = hall_radius
	_shots.hit.connect(func(ball: Ball) -> void:
		_mercy_left = mercy_time
		grazed.emit(ball))
	add_child(_shots)
	for i: int in ICICLES:
		var icicle: FallingIcicle = ICICLE.instantiate()
		icicle.trigger_distance = 0.0
		icicle.radius = 0.65
		icicle.height = 3.2
		icicle.push_speed = 8.0
		icicle.warning_time = icicle_warning
		# It breaks as it hits, so it can't keep kicking a ball that's between it and the rail.
		icicle.bumped.connect(func(_bumped_ball: Ball) -> void:
			_mercy_left = mercy_time
			_remove_icicle.call_deferred(i))
		add_child(icicle)
		_icicles.append(icicle)
		_icicle_ages.append(-1.0)
		icicle.position = Vector3.DOWN * 5.0
	for i: int in GEARS:
		var gear := WorldGear.new()
		gear.struck.connect(func(ball: Ball) -> void:
			_mercy_left = mercy_time
			struck.emit(ball))
		add_child(gear)
		_gears.append(gear)
	for i: int in PLANTS:
		var plant := WorldPlant.new()
		plant.bitten.connect(func() -> void: _mercy_left = mercy_time)
		plant.spat.connect(_spit_seed)
		add_child(plant)
		_plants.append(plant)
	add_child(_wheel)
	for i: int in JETS:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / JETS)
		var jet: FireJet = JET.instantiate()
		jet.length = hall_radius - FLAME_START
		jet.radius = FLAME_RADIUS
		jet.calm_time = 0.02
		jet.warning_time = fire_warning
		jet.burn_time = fire_time
		jet.push_speed = 8.0
		jet.burned.connect(func(_burned_ball: Ball) -> void: _mercy_left = mercy_time)
		# Its flame goes along +Y: outward.
		jet.transform = Transform3D(Basis(Vector3.UP.cross(out), out, Vector3.UP).orthonormalized(), out * FLAME_START + Vector3.UP * 0.75)
		_wheel.add_child(jet)
		_jets.append(jet)
		var strip := BoxMesh.new()
		strip.size = Vector3(FLAME_RADIUS * 1.6, 0.02, jet.length)
		strip.material = SHADOW
		var spoke := MeshInstance3D.new()
		spoke.mesh = strip
		spoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spoke.transform = Transform3D(Basis(Vector3.UP, TAU * i / JETS), out * (FLAME_START + jet.length * 0.5) + Vector3.UP * 0.04)
		_wheel.add_child(spoke)
		_spokes.append(spoke)
	_piece = PIECE.instantiate()
	add_child(_piece)
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 1.0
	cylinder.height = 1.0
	cylinder.radial_segments = 8
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cylinder.material = glow
	_ray.mesh = cylinder
	_ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ray.top_level = true
	_ray.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_ray)
	stop()


## `center`: where the Warden stands, seen from here. `sword`: the ray starts at `tip` of it.
func start(which: Attack, ball: Ball, center: Vector3, sword: Node3D, tip: Vector3) -> void:
	stop()
	attack = which
	_ball = ball
	_center = center * Vector3(1.0, 0.0, 1.0)
	_time = 0.0
	_pace = paces[mini(attack, paces.size() - 1)] * randf_range(1.0 - pace_spread, 1.0 + pace_spread)
	var choices: Array = PLANS[attack].filter(func(plan: Array) -> bool: return plan != _plan)
	_plan = choices.pick_random()
	_sent.assign(_plan.map(func(_stream: Array) -> int: return 0))
	_next_times.assign(_plan.map(func(stream: Array) -> float: return (stream[1] as float) / _pace))
	if attack != Attack.EVERYTHING:
		for i: int in range(1, _next_times.size()):
			_next_times[i] += randf_range(0.0, most_delay)
	_turn_way = [-1.0, 1.0].pick_random()
	_gear_side = [-1.0, 1.0].pick_random()
	# The first ring leaves the ball in a gap.
	var at: Vector3 = _get_ball_place() - _center
	_ring_turn = atan2(at.x, at.z) + PI / ring_size
	is_running = true
	_show_ray(TROPHIES[_plan[0][0]], sword, tip)


## Everything is gone at once.
func stop() -> void:
	is_running = false
	for i: int in ICICLES:
		_remove_icicle(i)
	for gear: WorldGear in _gears:
		gear.stop()
	for plant: WorldPlant in _plants:
		plant.stop()
	_stop_fire()
	_shots.clear()
	_toss_time = -1.0
	_ray.hide()
	_ray_time = 0.0
	_piece.put_away()


## The icicles that are still stuck in the floor.
func shatter_ice() -> void:
	for i: int in ICICLES:
		_remove_icicle(i)


## How far a place, seen from here, is from being hit `ahead` seconds from now, by what's
## there already; less than 0 = it would be.
func get_distance_to_danger(place: Vector3, ahead: float = 0.0) -> float:
	place.y = 0.0
	var nearest: float = _shots.get_distance(place, ahead)
	for i: int in ICICLES:
		var age: float = _icicle_ages[i] + ahead
		if _icicle_ages[i] >= 0.0 and age > icicle_warning - 0.1 and age < icicle_warning + FallingIcicle.FALL_TIME + icicle_stay:
			nearest = minf(nearest, place.distance_to(_icicles[i].position) - _icicles[i].radius - 0.85)
	for gear: WorldGear in _gears:
		nearest = minf(nearest, gear.get_distance(place, ahead))
	for plant: WorldPlant in _plants:
		nearest = minf(nearest, plant.get_distance(place, ahead))
	if _fire_time >= 0.0 and _fire_time + ahead > fire_warning - 0.1 and _fire_time + ahead < fire_warning + fire_time:
		var turned: Transform3D = _wheel.transform * Transform3D(Basis(Vector3.UP, get_turn_speed() * ahead))
		var at: Vector3 = turned.affine_inverse() * place
		for i: int in JETS:
			var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / JETS)
			nearest = minf(nearest, Geometry3D.get_closest_point_to_segment(at, out * FLAME_START, out * hall_radius).distance_to(at) - FLAME_RADIUS - 0.7)
	return nearest


func has_fire() -> bool:
	return _fire_time >= 0.0


## Of the fire, in radians per second. Somewhere in the middle it slows down and turns around.
func get_turn_speed() -> float:
	if _fire_time < fire_warning:
		return 0.0
	var share: float = clampf((_fire_time - fire_warning) / fire_time, 0.0, 1.0)
	return deg_to_rad(lerpf(fire_turn_speeds.x, fire_turn_speeds.y, share)) * _turn_way * lerpf(1.0, -1.0, smoothstep(_turning_point - 0.11, _turning_point + 0.11, share))


# ---- The piece of armor

## Falls off the Warden at `from` and down on `place`, and throws the ball at `target`. All
## seen from here.
func drop_piece(from: Vector3, place: Vector3, target: Vector3, material: Material) -> void:
	_piece.drop(from, place, target, _ball.ball_radius if _ball != null else 0.73, material)


## It flies back to the Warden, unless that has lost it for good.
func take_back_piece(at_once: bool = false) -> void:
	if at_once:
		_piece.put_away()
	else:
		_piece.take_back()


func get_piece() -> WardenArmorPiece:
	return _piece


# ---- Every tick

func advance(delta: float, can_hit: bool) -> void:
	_piece.advance(delta)
	_mercy_left = maxf(_mercy_left - delta, 0.0)
	for i: int in ICICLES:
		if _icicle_ages[i] >= 0.0:
			_advance_icicle(i, delta)
	for gear: WorldGear in _gears:
		gear.advance(delta, _ball, can_hit, _mercy_left <= 0.0)
	for plant: WorldPlant in _plants:
		plant.advance(delta, can_hit and _mercy_left <= 0.0)
	_shots.advance(delta, _ball, can_hit and _mercy_left <= 0.0)
	_advance_fire(delta)
	if not is_running:
		return
	_time += delta
	var is_over: bool = true
	for i: int in _plan.size():
		var stream: Array = _plan[i]
		if _sent[i] < (stream[3] as int):
			is_over = false
			if _time >= _next_times[i]:
				var jitter: float = jitters[mini(attack, jitters.size() - 1)]
				# A spiral has to stay one.
				if stream[0] == Stream.COG_SPIRAL:
					jitter = 0.0
				_next_times[i] += (stream[2] as float) / _pace * randf_range(1.0 - jitter, 1.0 + jitter)
				_sent[i] += 1
				_send(stream[0] as Stream, _sent[i] - 1)
	if _toss_time >= 0.0:
		_toss_time -= delta
		if _toss_time < 0.0:
			_release(_tossed_what, _tossed_number)
	if is_over and _toss_time < 0.0 and _is_calm():
		is_running = false


## Nothing on its way anymore.
func _is_calm() -> bool:
	return _fire_time < 0.0 and _shots.get_count() < 6 \
			and not _icicle_ages.any(func(age: float) -> bool: return age >= 0.0) \
			and not _plants.any(func(plant: WorldPlant) -> bool: return plant.is_up) \
			and not _gears.any(func(gear: WorldGear) -> bool: return gear.is_rolling and gear._get_along() < hall_radius)


func _send(what: Stream, number: int) -> void:
	match what:
		Stream.ICICLE:
			_send_icicle(number)
		Stream.GEAR:
			_send_gear(number)
		Stream.GEAR_CROSS:
			_send_gear(number)
			# From the same side: next to the Warden both tracks are almost one.
			_send_gear(number, CROSS_DELAY, CROSS_DEGREES)
		Stream.FIRE:
			_start_fire()
		Stream.PLANTS:
			if number == 0 and _time > RAY_TIME:
				_show_ray(3, _ray_from, _ray_offset)
			_send_plants(number)
		Stream.COG_SPIRAL:
			_shots.shoot_ring(WardenShots.Kind.COG, _center, SHOT_START, spiral_arms, _ring_turn + deg_to_rad(spiral_step) * number * _turn_way, spiral_speed * _pace)
			if number % 6 == 0:
				tossed.emit()
		Stream.EMBER_RING, Stream.COG_FAN:
			_tossed_what = what
			_tossed_number = number
			_toss_time = TOSS_TIME
			tossed.emit()


## What its hand has swung for.
func _release(what: Stream, number: int) -> void:
	match what:
		Stream.EMBER_RING:
			# Every other ring goes through the gaps of the one before.
			_shots.shoot_ring(WardenShots.Kind.EMBER, _center, SHOT_START, ring_size, PI / ring_size * (number % 2) + _ring_turn, ring_speed * _pace)
		Stream.COG_FAN:
			var at: Vector3 = _get_ball_place(0.3) - _center
			for i: int in fan_size:
				var way: Vector3 = at.normalized().rotated(Vector3.UP, deg_to_rad(fan_step) * (i - (fan_size - 1) * 0.5))
				_shots.shoot(WardenShots.Kind.COG, _center + way * SHOT_START, way * fan_speed * _pace)


func _process(delta: float) -> void:
	if _ray_time <= 0.0:
		return
	_ray_time -= delta
	var from: Vector3 = _ray_offset if _ray_from == null else _ray_from.get_global_transform_interpolated() * _ray_offset
	var way: Vector3 = _ray_to - from
	var width: float = 0.22 * sin(PI * clampf(_ray_time / RAY_TIME, 0.0, 1.0))
	_ray.visible = _ray_time > 0.0 and width > 0.005
	_ray.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())) * Basis.from_scale(Vector3(width, way.length(), width)), from + way * 0.5)


func _show_ray(trophy: int, sword: Node3D, tip: Vector3) -> void:
	if trophy >= trophies.size() or trophies[trophy] == null:
		return
	_ray_from = sword
	_ray_offset = tip
	_ray_to = trophies[trophy].global_position + Vector3.UP * (0.0 if trophy == 2 else 4.0)
	((_ray.mesh as CylinderMesh).material as StandardMaterial3D).albedo_color = RAY_COLORS[trophy]
	_ray_time = RAY_TIME


## Seen from here, on the floor.
func _get_ball_place(lead: float = 0.0) -> Vector3:
	var place: Vector3 = to_local(_ball.global_position + _ball.linear_velocity * lead)
	return place * Vector3(1.0, 0.0, 1.0)


## Falls, stays for a moment and bursts.
func _advance_icicle(i: int, delta: float) -> void:
	_icicle_ages[i] += delta
	var icicle: FallingIcicle = _icicles[i]
	var left: float = icicle_warning + FallingIcicle.FALL_TIME + icicle_stay - _icicle_ages[i]
	if left <= 0.0:
		if is_running:
			var way: Vector3 = _get_ball_place() - icicle.position
			var shards: int = shard_counts[mini(attack, shard_counts.size() - 1)]
			_shots.shoot_ring(WardenShots.Kind.SHARD, icicle.position, icicle.radius, shards, atan2(way.x, way.z) + PI / shards, shard_speed * _pace, shard_reach)
		_remove_icicle(i)
	elif _mercy_left > 0.0 and icicle.has_landed and _get_ball_place().distance_to(icicle.position) < icicle.radius + 1.3:
		_remove_icicle(i)
	elif left < 0.45:
		icicle._spikes.rotation = Vector3(sin(left * 70.0), 0.0, cos(left * 58.0)) * 0.07


func _send_icicle(number: int) -> void:
	var slot: int = _icicle_ages.find(-1.0)
	var place: Vector3 = _get_ball_place(icicle_leads[number % icicle_leads.size()]).limit_length(hall_radius - 1.2)
	if slot < 0:
		return
	var out: Vector3 = place - _center
	if out.length() < AROUND_WARDEN:
		place = _center + (out.normalized() if out.length() > 0.1 else Vector3.BACK) * AROUND_WARDEN
	_icicles[slot].reset()
	_icicles[slot].position = place
	_icicles[slot].reset_physics_interpolation()
	_icicles[slot].come_loose()
	_icicle_ages[slot] = 0.0
	sent.emit()


func _remove_icicle(slot: int) -> void:
	if _icicles[slot].has_landed and _icicle_ages[slot] >= 0.0:
		_icicles[slot]._chips.restart()
	_icicle_ages[slot] = -1.0
	_icicles[slot]._spikes.rotation = Vector3.ZERO
	_icicles[slot].reset()


## Right through where the ball is, past the Warden.
## `turn`: of its track, as long as that stays clear of the Warden's feet.
func _send_gear(number: int, delay: float = 0.0, turn: float = 0.0) -> void:
	for gear: WorldGear in _gears:
		if gear.is_rolling:
			continue
		var out: Vector3 = _get_ball_place(0.25) - _center
		if out.length() < 0.1:
			out = Vector3.BACK
		var middle: Vector3 = _center + out.normalized() * maxf(out.length(), GEAR_AROUND_WARDEN)
		middle = middle.limit_length(hall_radius - 1.8)
		var way: Vector3 = out.normalized().cross(Vector3.UP) * (_gear_side if number % 2 == 0 else -_gear_side)
		var room: float = acos(clampf(GEAR_AROUND_WARDEN / (middle - _center).length(), 0.0, 1.0))
		way = way.rotated(Vector3.UP, minf(deg_to_rad(turn), room))
		# The middle of its track is where it's closest to the middle of the hall.
		# `delay` counts where the ball was, which is where two tracks cross.
		if turn != 0.0:
			delay -= middle.dot(way) / gear.roll_speed
		gear.roll(way * -middle.dot(way) + middle, way, hall_radius, delay)
		sent.emit()
		return


## One where the ball is about to be, and one on either side: across its way, and along it
## the next time.
func _send_plants(number: int) -> void:
	var middle: Vector3 = _get_plant_place(_get_ball_place(plant_lead))
	var out: Vector3 = (middle - _center).normalized()
	var side: Vector3 = out.cross(Vector3.UP) if number % 2 == 0 else out.cross(Vector3.UP).rotated(Vector3.UP, PI * 0.3)
	for i: int in PLANTS_AT_ONCE:
		var place: Vector3 = _get_plant_place(middle + side * plant_spacing * ([0.0, 1.0, -1.0][i] as float))
		var is_taken: bool = _plants.any(func(plant: WorldPlant) -> bool:
			return plant.is_up and _flatten(plant.position).distance_to(place) < WorldPlant.RADIUS * 2.0)
		if not is_taken:
			for plant: WorldPlant in _plants:
				if not plant.is_up:
					# The one on the left and the one on the right take turns.
					plant.has_seed = i > 0 and ((i + number) % 2 == 0 or seed_counts[mini(attack, seed_counts.size() - 1)] > 1)
					plant.sprout(place)
					break
	sent.emit()


## Straight at the ball, from the plant.
func _spit_seed(plant: WorldPlant) -> void:
	if not is_running:
		return
	var from: Vector3 = _flatten(plant.position)
	var way: Vector3 = _get_ball_place() - from
	if way.length() < seed_least_distance:
		return
	way = way.normalized()
	_shots.shoot(WardenShots.Kind.SEED, from + way * WorldPlant.RADIUS * 0.6, way * seed_speed * _pace)


## Not under the Warden's feet, and not in the rail.
func _get_plant_place(place: Vector3) -> Vector3:
	place = place.limit_length(hall_radius - WorldPlant.RADIUS - 0.3)
	var out: Vector3 = place - _center
	if out.length() < PLANT_AROUND_WARDEN:
		place = _center + (out.normalized() if out.length() > 0.1 else Vector3.BACK) * PLANT_AROUND_WARDEN
	return place


func _flatten(place: Vector3) -> Vector3:
	return place * Vector3(1.0, 0.0, 1.0)


func _start_fire() -> void:
	_fire_time = 0.0
	_turning_point = randf_range(0.36, 0.64)
	_wheel.position = _center
	# The ball is in the middle between two flames.
	var at: Vector3 = _get_ball_place() - _center
	_wheel.rotation.y = atan2(at.x, at.z) + PI / JETS
	_wheel.reset_physics_interpolation()
	_wheel.show()
	for i: int in JETS:
		_jets[i].show()
		_jets[i].set_running(true)
		_spokes[i].show()


func _advance_fire(delta: float) -> void:
	if _fire_time < 0.0:
		return
	_fire_time += delta
	for jet: FireJet in _jets:
		jet._cooldown_left = maxf(jet._cooldown_left, _mercy_left)
	_wheel.rotate_y(get_turn_speed() * delta)
	if _fire_time >= fire_warning and _spokes[0].visible:
		for spoke: MeshInstance3D in _spokes:
			spoke.hide()
		sent.emit()
	if _fire_time >= fire_warning + fire_time:
		_stop_fire()


func _stop_fire() -> void:
	_fire_time = -1.0
	for i: int in JETS:
		_jets[i].set_running(false)
		_jets[i].hide()
		_spokes[i].hide()
	_wheel.hide()
