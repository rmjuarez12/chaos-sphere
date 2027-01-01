class_name GolemUpperArm
extends AnimatableBody3D
## The stones between a shoulder of the LavaGolem and the elbow of its GolemArm.
## They line up along a curve that bends around its chest, however far the elbow
## is: close together they slide into each other. Solid whenever the arm is.

## What it looks like, see source_art/bosses/build_golem.py.
const LOOK: PackedScene = preload("res://assets/bosses/golem_upper_arm.glb")
## Of the stones, from the shoulder to the elbow.
const RADII: Array[float] = [1.6, 1.5, 1.35, 1.2]
## Where along the curve they are.
const PLACES: Array[float] = [0.26, 0.47, 0.67, 0.86]
## Closer to the middle of its body than this, the curve bends outward.
const BODY_RADIUS: float = 6.0
const BEND: float = 2.0

var _stones: Array[MeshInstance3D] = []
var _shapes: Array[CollisionShape3D] = []


func _init() -> void:
	collision_layer = StagePiece.STAGE_LAYER
	collision_mask = 0
	sync_to_physics = false


func _ready() -> void:
	var look: Node = LOOK.instantiate()
	add_child(look)
	for index: int in RADII.size():
		_stones.append(look.get_node("Stone%d" % (index + 1)) as MeshInstance3D)
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = RADII[index]
		shape.shape = sphere
		shape.disabled = true
		add_child(shape)
		_shapes.append(shape)


## Both as seen from its body, whose middle is the Y axis.
func reach(shoulder: Vector3, elbow: Vector3) -> void:
	var bend: Vector3 = (shoulder + elbow) * 0.5
	var out := Vector3(bend.x, 0.0, maxf(bend.z, 0.0))  # never toward the wall behind it
	bend += out.normalized() * maxf(BODY_RADIUS - Vector2(bend.x, bend.z).length(), 0.0) * BEND
	for index: int in _stones.size():
		var at: float = PLACES[index]
		var place: Vector3 = shoulder.lerp(bend, at).lerp(bend.lerp(elbow, at), at)
		var along: Vector3 = shoulder.lerp(bend, at).direction_to(bend.lerp(elbow, at))
		var up: Vector3 = Vector3.UP if absf(along.y) < 0.95 else Vector3.BACK
		_stones[index].transform = Transform3D(Basis.looking_at(along, up, true), place)
		_shapes[index].position = place


func set_solid(on: bool) -> void:
	for shape: CollisionShape3D in _shapes:
		shape.disabled = not on


func set_heat(heat: float) -> void:
	for stone: MeshInstance3D in _stones:
		stone.set_instance_shader_parameter(&"heat", heat)


func get_stones() -> Array[MeshInstance3D]:
	return _stones


func is_touching(place: Vector3, radius: float) -> bool:
	for index: int in _shapes.size():
		if _shapes[index].global_position.distance_to(place) < RADII[index] + radius:
			return true
	return false
