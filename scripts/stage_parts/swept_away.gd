class_name SweptAway
extends Node3D
## Carries off everything below this node as an avalanche (or another Chase)
## comes past: it topples, tumbles along in the snow and is gone. All of it
## stands there again as soon as the chase is back at its start.
## Like the chase, leave the node at the origin.

@export var chase: Chase
## How far it carries things before the snow has swallowed them.
@export_range(1.0, 60.0, 0.5, "suffix:m") var distance: float = 16.0
## They fall behind its front: metres they move for every metre of it.
@export_range(0.0, 1.0, 0.05) var drag: float = 0.75
## How far they turn with every metre.
@export_range(0.0, 90.0, 1.0, "suffix:°") var tumble: float = 22.0
## How far the snow lifts them.
@export_range(0.0, 10.0, 0.1, "suffix:m") var lift: float = 1.8

var _things: Array[Node3D] = []
var _homes: Array[Transform3D] = []
## How far along the way each of them stands.
var _places: Array[float] = []
var _layers: Array[int] = []


func _ready() -> void:
	assert(chase != null, "SweptAway: 'chase' is not assigned.")
	# Also in a ChaseFinale, which pauses the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for child: Node in get_children():
		var thing := child as Node3D
		if thing == null:
			continue
		_things.append(thing)
		_homes.append(thing.transform)
		_places.append(chase.way.get_closest_offset(thing.global_position))
		_layers.append((thing as CollisionObject3D).collision_layer if thing is CollisionObject3D else 0)


## Where they are depends only on where the front is, so nothing has to be
## put back after a respawn.
func _process(_delta: float) -> void:
	if not is_instance_valid(chase):
		return
	for i: int in _things.size():
		var carried: float = chase.get_passed() - _places[i] if chase.is_moving or chase.has_escaped() else 0.0
		var thing: Node3D = _things[i]
		thing.visible = carried < distance
		if thing is CollisionObject3D:
			(thing as CollisionObject3D).collision_layer = _layers[i] if carried <= 0.0 else 0
		if carried <= 0.0:
			thing.transform = _homes[i]
		elif thing.visible:
			thing.transform = _carry(_homes[i], _places[i], carried, i)


func _carry(home: Transform3D, place: float, carried: float, number: int) -> Transform3D:
	var way: Curve3D = chase.way
	var length: float = way.get_baked_length()
	var from: Vector3 = way.sample_baked(place)
	var to: Vector3 = way.sample_baked(minf(place + carried * drag, length))
	var ahead: Vector3 = (way.sample_baked(minf(place + 1.0, length)) - way.sample_baked(maxf(place - 1.0, 0.0))).normalized()
	# Over its front, each in its own way.
	var axis: Vector3 = ahead.cross(Vector3.UP).normalized().rotated(Vector3.UP, sin(number * 2.4) * 0.5)
	var turn := Basis(-axis, deg_to_rad(carried * tumble))
	# Up at first, then down into the snow.
	var share: float = carried / distance
	var up: float = sin(share * PI) * lift - share * share * lift
	return Transform3D(turn * home.basis, home.origin + to - from + Vector3.UP * up)
