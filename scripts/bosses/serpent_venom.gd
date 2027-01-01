class_name SerpentVenom
extends Node3D
## Venom that the giant serpent spits: drops fly in an arc, a mark on the floor fills up
## where each one comes down, then a puddle stays there for a while. Whether a puddle hurts
## the ball is up to TreeSerpent.
## Origin: the middle of the arena, on its floor.

const DROP_MATERIAL: Material = preload("res://materials/bosses/serpent_venom.tres")
const POOL_MATERIAL: Material = preload("res://materials/bosses/serpent_venom_pool.tres")
const GROW_TIME: float = 0.22
const DRY_TIME: float = 0.6

@export_range(0.5, 5.0, 0.05, "suffix:m") var radius: float = 1.9
## Of a drop.
@export_range(0.1, 5.0, 0.05, "suffix:s") var flight_time: float = 0.95
## How long a puddle stays.
@export_range(0.5, 60.0, 0.5, "suffix:s") var stay_time: float = 9.0
@export var splash_sound: AudioStream = preload("res://assets/audio/lava_splash.wav")


class Drop:
	var from: Vector3
	var place: Vector3
	## Since it was spat.
	var age: float = 0.0
	## Since then, when it has dried up.
	var end: float
	var has_landed: bool = false
	var body: MeshInstance3D
	var pool: MeshInstance3D


var _drops: Array[Drop] = []

@onready var _splash: AudioStreamPlayer3D = $Splash


func spit(from: Vector3, place: Vector3) -> void:
	var drop := Drop.new()
	drop.from = from
	drop.place = place * Vector3(1.0, 0.0, 1.0)
	drop.end = flight_time + stay_time
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 20
	ball.rings = 10
	drop.body = _add(ball, DROP_MATERIAL)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2.ONE * radius * 2.4
	drop.pool = _add(floor_mesh, POOL_MATERIAL)
	# A bit higher each, or two that overlap would flicker.
	drop.pool.position = drop.place + Vector3.UP * (0.03 + 0.006 * (_drops.size() % 6))
	drop.pool.set_instance_shader_parameter(&"seed", place.x * 1.7 + place.z)
	_drops.append(drop)
	_place(drop)


## What is still there dries up now, and nothing more comes down.
func dry() -> void:
	for drop: Drop in _drops:
		drop.end = minf(drop.end, drop.age + DRY_TIME)


func clear() -> void:
	for drop: Drop in _drops:
		drop.body.queue_free()
		drop.pool.queue_free()
	_drops.clear()


func get_count() -> int:
	return _drops.size()


## How far a place is from the closest venom, also where some is about to come down;
## less than 0 = it's in there.
func get_distance(place: Vector3) -> float:
	var nearest: float = INF
	for drop: Drop in _drops:
		if drop.age < drop.end - DRY_TIME * 0.5:
			nearest = minf(nearest, (drop.place - place * Vector3(1.0, 0.0, 1.0)).length() - radius)
	return nearest


## The middle of the puddle a place is in, or Vector3.INF.
func get_pool_at(place: Vector3, margin: float) -> Vector3:
	for drop: Drop in _drops:
		if drop.has_landed and drop.age < drop.end - DRY_TIME * 0.5 and place.y < 1.2 \
				and (drop.place - place * Vector3(1.0, 0.0, 1.0)).length() < radius + margin:
			return drop.place
	return Vector3.INF


func advance(delta: float) -> void:
	for i: int in range(_drops.size() - 1, -1, -1):
		var drop: Drop = _drops[i]
		drop.age += delta
		if not drop.has_landed and drop.age >= flight_time:
			drop.has_landed = true
			_splash.position = drop.place
			_splash.stream = splash_sound
			_splash.pitch_scale = 1.35
			_splash.play()
		if drop.age >= drop.end:
			drop.body.queue_free()
			drop.pool.queue_free()
			_drops.remove_at(i)
		else:
			_place(drop)


func _place(drop: Drop) -> void:
	var share: float = drop.age / flight_time
	drop.body.visible = share < 1.0
	if share < 1.0:
		drop.body.position = drop.from.lerp(drop.place, share) + Vector3.UP * 4.5 * 4.0 * share * (1.0 - share)
		drop.body.scale = Vector3.ONE * lerpf(0.6, 1.15, minf(share * 3.0, 1.0))
	var since: float = drop.age - flight_time
	var size: float = smoothstep(0.0, GROW_TIME, since) * (1.0 - smoothstep(0.0, DRY_TIME, drop.age - drop.end + DRY_TIME))
	drop.pool.set_instance_shader_parameter(&"amount", size)
	drop.pool.set_instance_shader_parameter(&"mark", clampf(share, 0.0, 1.0) if since < GROW_TIME else 0.0)


func _add(shape: PrimitiveMesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	shape.material = material
	instance.mesh = shape
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if shape is PlaneMesh else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(instance)
	return instance
