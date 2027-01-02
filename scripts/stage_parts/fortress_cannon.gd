@tool
class_name FortressCannon
extends FortressPiece
## Cannon that fires at the same places over and over, in the same rhythm, so that it
## can be learned. A mark shows where each ball will land from the moment it's fired
## (see cannon_mark.gdshader). Whoever is inside the mark when it hits loses HP
## (Level.fire_damage) and is thrown back; a ball in the air does nothing.
## Origin: the ground it stands on.

signal struck(ball: Ball)

const MARK: Shader = preload("res://materials/cannon_mark.gdshader")
## How much larger than the blast its mark is.
const MARK_REACH: float = 1.7
## Off the ground, so that they don't flicker.
const MARK_LIFT: float = 0.05
const PIVOT: float = 1.9
const MUZZLE: float = 3.4
const BLAST_TIME: float = 0.35

@export_group("Shots")
## Where they land, one after the other, seen from the parent (the Stage). Their height
## and slant are taken from the floor there.
@export var targets: PackedVector3Array = []
## From one shot to the next.
@export_range(0.2, 20.0, 0.05, "suffix:s") var interval: float = 1.5
## After the last target, before it starts again.
@export_range(0.0, 20.0, 0.1, "suffix:s") var rest_time: float = 1.5
## How long a ball flies, which is also how long its mark warns.
@export_range(0.3, 6.0, 0.05, "suffix:s") var flight_time: float = 1.6
## How far along its rhythm it is at the start.
@export_range(0.0, 60.0, 0.1, "suffix:s") var start_time: float = 0.0
## How far the ball rises above a straight line.
@export_range(0.0, 40.0, 0.5, "suffix:m") var arc_height: float = 9.0
@export_range(0.2, 2.0, 0.05, "suffix:m") var shot_radius: float = 0.75

@export_group("Blast")
@export_range(0.5, 10.0, 0.1, "suffix:m") var blast_radius: float = 3.0
## How fast whoever is hit is thrown away from the middle.
@export_range(0.0, 30.0, 0.5, "suffix:m/s") var push_speed: float = 8.0
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var hop_speed: float = 4.0

@export_group("Sound")
@export var fire_sound: AudioStream = preload("res://assets/audio/cannon_fire.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var fire_volume_db: float = -8.0
@export var land_sound: AudioStream = preload("res://assets/audio/cannon_land.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var land_volume_db: float = -5.0

## One for each target: the flying ball, its mark, and the flash when it lands.
var _shots: Array[Node3D] = []
var _marks: Array[MeshInstance3D] = []
var _blasts: Array[MeshInstance3D] = []
var _places: Array[Transform3D] = []
var _time: float = 0.0
var _prey: Ball
var _barrel: CannonBarrel
var _recoil: float = 0.0
var _fire_player: AudioStreamPlayer3D
var _land_player: AudioStreamPlayer3D
var _debris: CPUParticles3D


func _ready() -> void:
	super()
	set_physics_process(not Engine.is_editor_hint())
	set_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	_time = start_time
	_create_shots()


## The whole rhythm, once.
func get_cycle() -> float:
	return targets.size() * interval + rest_time


## Time until something lands on this target.
func get_time_to_hit(index: int) -> float:
	return fposmod(index * interval + flight_time - _time, get_cycle())


## Time until something lands so close to a place that a ball of this radius there is
## hit. INF if that never happens.
func get_time_to_danger(place: Vector3) -> float:
	var soonest: float = INF
	for i: int in _places.size():
		if _reaches(i, place):
			soonest = minf(soonest, get_time_to_hit(i))
	return soonest


func _physics_process(delta: float) -> void:
	if targets.is_empty():
		return
	if _places.is_empty():
		_find_places()
	var before: float = _time
	_time += delta
	for i: int in targets.size():
		if _passes(i * interval, before):
			_fire()
		if _passes(i * interval + flight_time, before):
			_land(i)


func _process(delta: float) -> void:
	if _places.is_empty():
		return
	_recoil = move_toward(_recoil, 0.0, delta * 2.2)
	var next: int = 0
	var soonest: float = INF
	for i: int in targets.size():
		var since: float = fposmod(_time - i * interval, get_cycle())
		var flown: float = since / flight_time
		var is_flying: bool = flown < 1.0
		_shots[i].visible = is_flying
		_marks[i].visible = is_flying
		if is_flying:
			_shots[i].position = _shot_at(i, flown)
			_marks[i].set_instance_shader_parameter(&"share", flown)
		var since_blast: float = (since - flight_time) / BLAST_TIME
		_blasts[i].visible = since_blast >= 0.0 and since_blast < 1.0
		if _blasts[i].visible:
			_blasts[i].scale = Vector3.ONE * blast_radius * sin(PI * clampf(since_blast * 0.75 + 0.25, 0.0, 1.0)) * 0.8
		var wait: float = get_cycle() - since
		if wait < soonest:
			soonest = wait
			next = i
	# Turns to the next target early, and stays on it for a moment after the shot.
	var aim: Vector3 = _launch_way(next)
	var turn := Basis.looking_at(aim).get_rotation_quaternion()
	var now: Quaternion = _barrel.quaternion
	if _recoil < 0.6:
		_barrel.quaternion = now.slerp(turn, 1.0 - exp(-delta * 7.0))
	_barrel.position = Vector3.UP * PIVOT + _barrel.basis.z * _recoil * 0.9


func _passes(moment: float, before: float) -> bool:
	var cycle: float = get_cycle()
	return floori((_time - moment) / cycle) > floori((before - moment) / cycle) and _time >= moment


func _fire() -> void:
	_recoil = 1.0
	_barrel.puff()
	_play(_fire_player, fire_sound, fire_volume_db)


func _land(index: int) -> void:
	var place: Transform3D = _places[index]
	_debris.position = place.origin
	_debris.restart()
	_land_player.position = place.origin
	_play(_land_player, land_sound, land_volume_db)
	if _prey == null and owner != null:
		_prey = owner.find_child("Ball", false) as Ball
	if _prey != null and not _prey.freeze and _reaches(index, _prey.global_position) and not CharacterHandling.shrugs_off(_prey, _prey.global_position):
		_hit(_prey, _to_global(place.origin))


func _hit(ball: Ball, middle: Vector3) -> void:
	var away: Vector3 = (ball.global_position - middle) * Vector3(1.0, 0.0, 1.0)
	if away.length() < 0.2:
		away = -ball.linear_velocity * Vector3(1.0, 0.0, 1.0)  # dead centre: back where it came from
	if away.length() < 0.2:
		away = Vector3.BACK
	ball.linear_velocity = away.normalized() * push_speed * ball.knockback + Vector3.UP * hop_speed
	ball.take_hit()
	struck.emit(ball)


## The mark is honest: what counts is where the ball touches the floor.
func _reaches(index: int, place: Vector3) -> bool:
	var way: Vector3 = place - _to_global(_places[index].origin)
	return (way * Vector3(1.0, 0.0, 1.0)).length() < blast_radius and way.y > -1.5 and way.y < 2.6


func _shot_at(index: int, flown: float) -> Vector3:
	var from: Vector3 = _muzzle(index)
	var to: Vector3 = _places[index].origin
	return from.lerp(to, flown) + Vector3.UP * 4.0 * arc_height * flown * (1.0 - flown)


func _launch_way(index: int) -> Vector3:
	return (_places[index].origin - (position + Vector3.UP * PIVOT) + Vector3.UP * 4.0 * arc_height).normalized()


func _muzzle(index: int) -> Vector3:
	return position + Vector3.UP * PIVOT + _launch_way(index) * MUZZLE


func _to_global(place: Vector3) -> Vector3:
	return (get_parent() as Node3D).to_global(place)


## Down onto the floor from a little above each target.
func _find_places() -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for i: int in targets.size():
		var from: Vector3 = _to_global(targets[i]) + Vector3.UP * 3.0
		var found: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0, STAGE_LAYER))
		var spot: Vector3 = targets[i]
		var up := Vector3.UP
		if not found.is_empty():
			spot = (get_parent() as Node3D).to_local(found["position"])
			up = found["normal"]
		var place := Transform3D(Basis(Quaternion(Vector3.UP, up)), spot)
		_places.append(place)
		_marks[i].transform = place.translated_local(Vector3.UP * (MARK_LIFT + i * 0.004)).scaled_local(Vector3.ONE * blast_radius * MARK_REACH * 2.0)
		_blasts[i].transform = place
	_barrel.basis = Basis.looking_at(_launch_way(0))


func _create_shots() -> void:
	var look := ShaderMaterial.new()
	look.shader = MARK
	look.set_shader_parameter(&"reach", MARK_REACH)
	look.render_priority = 1
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = look
	var iron := SphereMesh.new()
	iron.radius = shot_radius
	iron.height = shot_radius * 2.0
	iron.radial_segments = 16
	iron.rings = 8
	iron.material = IRON
	var flash := SphereMesh.new()
	flash.radius = 1.0
	flash.height = 1.2
	flash.is_hemisphere = false
	flash.radial_segments = 16
	flash.rings = 8
	flash.material = preload("res://materials/cannon_flash.tres")
	# Beside this node and not in it, so that they don't turn with the cannon.
	var holder := Node3D.new()
	holder.name = "Shots"
	holder.top_level = true
	holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(holder)
	holder.global_transform = (get_parent() as Node3D).global_transform
	for i: int in targets.size():
		_shots.append(_add_look(holder, iron))
		_marks.append(_add_look(holder, plane))
		_marks[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_blasts.append(_add_look(holder, flash))
		_blasts[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debris = CPUParticles3D.new()
	_debris.emitting = false
	_debris.one_shot = true
	_debris.amount = 18
	_debris.lifetime = 0.7
	_debris.explosiveness = 1.0
	_debris.direction = Vector3.UP
	_debris.spread = 65.0
	_debris.gravity = Vector3.DOWN * 20.0
	_debris.initial_velocity_min = 5.0
	_debris.initial_velocity_max = 11.0
	_debris.angular_velocity_max = 400.0
	var chip := BoxMesh.new()
	chip.size = Vector3(0.32, 0.24, 0.28)
	chip.material = STONE
	_debris.mesh = chip
	holder.add_child(_debris)
	_fire_player = _create_player(self, 16.0)
	_land_player = _create_player(holder, 10.0)


func _add_look(holder: Node3D, mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.visible = false
	holder.add_child(instance)
	return instance


func _create_player(parent: Node, unit: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.unit_size = unit
	player.max_distance = 90.0
	player.max_polyphony = 3
	player.bus = &"Sounds"
	parent.add_child(player)
	return player


func _play(player: AudioStreamPlayer3D, sound: AudioStream, volume: float) -> void:
	if sound == null:
		return
	player.stream = sound
	player.volume_db = volume
	player.pitch_scale = randf_range(0.93, 1.07)
	player.play()


## The carriage. The barrel only turns for looks.
func _build() -> void:
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.4, 1.5, 3.0), Vector3(side * 1.25, 1.35, 0.2), preload("res://materials/stages/fortress_wood_dark.tres"))
		for along: float in [-0.9, 1.3]:
			_cone_between(Vector3(side * 1.4, 0.55, along), Vector3(side * 1.75, 0.55, along), 0.55, 0.55, IRON, 14)
	_box(Vector3(2.6, 0.35, 2.6), Vector3(0.0, 0.75, 0.3), preload("res://materials/stages/fortress_wood.tres"))
	_barrel = CannonBarrel.create(MUZZLE, 1.5, 0.95, 0.72)
	_barrel.name = "Barrel"
	_barrel.position = Vector3.UP * PIVOT
	_barrel.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_add_generated(_barrel)
	var post := CollisionShape3D.new()
	var round_shape := SphereShape3D.new()
	round_shape.radius = 2.2
	post.shape = round_shape
	post.position = Vector3.UP * PIVOT
	_add_generated(post)
