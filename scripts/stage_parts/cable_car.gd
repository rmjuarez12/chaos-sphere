@tool
class_name CableCar
extends CampPiece
## Cable car that goes back and forth between two masts, high above the way.
## Origin: foot of the first mast.

## Foot of the second mast.
@export var end := Vector3(40.0, 0.0, 0.0):
	set(value):
		end = value
		queue_rebuild()
@export_range(2.0, 60.0, 0.5, "suffix:m") var mast_height: float = 12.0:
	set(value):
		mast_height = value
		queue_rebuild()
## How far the cable hangs down in the middle.
@export_range(0.0, 10.0, 0.1, "suffix:m") var sag: float = 1.5:
	set(value):
		sag = value
		queue_rebuild()
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var speed: float = 3.5
## Wait at each end.
@export_range(0.0, 20.0, 0.5, "suffix:s") var stop_time: float = 2.0
## Where along the cable it starts (0 = first mast, 1 = second).
@export_range(0.0, 1.0, 0.05) var start_share: float = 0.3

## The car keeps this far away from the masts.
const FROM_MAST: float = 2.6
const CABLE_PARTS: int = 16

var _car: AnimatableBody3D
var _time: float = 0.0


func _build() -> void:
	for foot: Vector3 in [Vector3.ZERO, end]:
		_cone(0.42, 0.28, -1.5, mast_height, DARK_WOOD, foot, 8)
		_cone(0.7, 0.55, -0.2, 0.5, SNOW, foot, 10)
		var across: Basis = _heading()
		_box(Vector3(2.6, 0.3, 0.4), foot + Vector3.UP * (mast_height - 0.3), DARK_WOOD, across)
		_box(Vector3(2.7, 0.18, 0.55), foot + Vector3.UP * (mast_height - 0.06), SNOW, across)
		for side: float in [-1.0, 1.0]:
			_cone_between(foot + across * Vector3(side * 1.6, -1.2, 0.0), foot + Vector3.UP * mast_height * 0.6, 0.16, 0.14, DARK_WOOD, 6)
	_add_cable()
	_car = _create_car()
	_add_generated(_car)
	_time = start_share * _ride_time()
	_place_car()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _car == null:
		return
	_time = fmod(_time + delta, (_ride_time() + stop_time) * 2.0)
	_place_car()


## Where the car's floor hangs at a share of the way.
func get_point(share: float) -> Vector3:
	return end * share + Vector3.UP * (mast_height - sag * 4.0 * share * (1.0 - share))


func _ride_time() -> float:
	return maxf(end.length() - FROM_MAST * 2.0, 1.0) / speed


func _place_car() -> void:
	var ride: float = _ride_time()
	var there: float = clampf(_time / ride, 0.0, 1.0)
	if _time > ride + stop_time:
		there = 1.0 - clampf((_time - ride - stop_time) / ride, 0.0, 1.0)
	# Sets off and slows down gently.
	var eased: float = lerpf(there, smoothstep(0.0, 1.0, there), 0.5)
	var margin: float = FROM_MAST / maxf(end.length(), 1.0)
	_car.transform = Transform3D(_heading() * Basis(Vector3.RIGHT, sin(_time * 1.3) * 0.03), get_point(lerpf(margin, 1.0 - margin, eased)))


## -Z looks along the cable.
func _heading() -> Basis:
	var flat := Vector3(end.x, 0.0, end.z)
	return Basis.looking_at(flat.normalized()) if flat.length() > 0.01 else Basis.IDENTITY


func _add_cable() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in CABLE_PARTS:
		var from: Vector3 = get_point(float(i) / CABLE_PARTS)
		var to: Vector3 = get_point(float(i + 1) / CABLE_PARTS)
		var part := BoxMesh.new()
		part.size = Vector3(0.09, 0.09, from.distance_to(to) + 0.03)
		MeshBuilder.append(surface, part, Transform3D(Basis.looking_at((to - from).normalized()), (from + to) * 0.5))
	surface.set_material(DARK_WOOD)
	var cable := MeshInstance3D.new()
	cable.name = "Cable"
	cable.mesh = surface.commit()
	_add_generated(cable)


func _create_car() -> AnimatableBody3D:
	var car := AnimatableBody3D.new()
	car.name = "Car"
	car.collision_layer = STAGE_LAYER
	car.collision_mask = 0
	var parts: Array[Array] = [
		[Vector3(0.14, 1.1, 0.14), Vector3(0.0, -0.5, 0.0), DARK_WOOD],
		[Vector3(0.3, 0.3, 1.0), Vector3(0.0, 0.0, 0.0), DARK_WOOD],
		[Vector3(2.0, 0.2, 2.9), Vector3(0.0, -1.0, 0.0), SNOW],
		[Vector3(1.8, 0.14, 2.7), Vector3(0.0, -1.15, 0.0), DARK_WOOD],
		[Vector3(1.6, 1.9, 2.4), Vector3(0.0, -2.1, 0.0), RED],
		[Vector3(1.604, 0.7, 1.9), Vector3(0.0, -1.8, 0.0), LIGHT],
		[Vector3(1.2, 0.7, 2.404), Vector3(0.0, -1.8, 0.0), LIGHT],
		[Vector3(1.608, 0.72, 0.14), Vector3(0.0, -1.8, 0.0), RED],
		[Vector3(1.75, 0.16, 2.55), Vector3(0.0, -3.0, 0.0), DARK_WOOD],
	]
	for part: Array in parts:
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		mesh.material = part[2]
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.position = part[1]
		car.add_child(instance)
	# The cabin, and what it hangs from.
	for block: Array in [[Vector3(1.8, 2.2, 2.7), -2.0], [Vector3(0.3, 1.1, 1.0), -0.4]]:
		var shape := BoxShape3D.new()
		shape.size = block[0]
		var solid := CollisionShape3D.new()
		solid.shape = shape
		solid.position = Vector3.UP * block[1]
		car.add_child(solid)
	return car
