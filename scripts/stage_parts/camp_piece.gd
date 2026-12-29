@tool
class_name CampPiece
extends StagePiece
## Base for the things the expedition left in the Frozen Peaks: solid boxes and
## cones in the colours of the camp.

const WOOD: Material = preload("res://materials/stages/camp_wood.tres")
const DARK_WOOD: Material = preload("res://materials/stages/camp_wood_dark.tres")
const SNOW: Material = preload("res://materials/stages/camp_snow.tres")
const LIGHT: Material = preload("res://materials/stages/camp_light.tres")
const RED: Material = preload("res://materials/stages/camp_red.tres")
const ROCK: Material = preload("res://materials/stages/camp_rock.tres")


func _box(size: Vector3, at: Vector3, material: Material, turn := Basis.IDENTITY) -> MeshInstance3D:
	return _add_box(size, Transform3D(turn, at), material)


## A cone or post from one height to another, with its radius at both ends.
func _cone(bottom: float, top: float, from: float, to: float, material: Material, at := Vector3.ZERO, sides: int = 12) -> MeshInstance3D:
	return _cone_between(at + Vector3.UP * from, at + Vector3.UP * to, bottom, top, material, sides)


func _cone_between(from: Vector3, to: Vector3, bottom: float, top: float, material: Material, sides: int = 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = from.distance_to(to)
	mesh.radial_segments = sides
	mesh.rings = 0
	mesh.material = material
	var up: Vector3 = (to - from).normalized()
	var turn := Basis.IDENTITY if up.is_equal_approx(Vector3.UP) else Basis(Quaternion(Vector3.UP, up))
	return _add_shape_and_mesh(MeshBuilder.create_convex_shape(mesh), mesh, Transform3D(turn, (from + to) * 0.5))


func _ball(radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	mesh.material = material
	var shape := SphereShape3D.new()
	shape.radius = radius
	return _add_shape_and_mesh(shape, mesh, Transform3D(Basis.IDENTITY, at))


## A roof or tent with its ridge along Z: a solid block with three corners.
func _gable(width: float, tall: float, length: float, from: float, material: Material) -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = Vector3(width, tall, length)
	mesh.material = material
	return _add_shape_and_mesh(MeshBuilder.create_convex_shape(mesh), mesh, Transform3D(Basis.IDENTITY, Vector3.UP * (from + tall * 0.5)))


## The two slabs that lie on a gable, up to `over` past its eaves.
func _roof_slabs(width: float, tall: float, length: float, from: float, thickness: float, over: float, material: Material) -> void:
	var slant := Vector2(width * 0.5, tall)
	var reach: float = slant.length() + over
	var angle: float = atan2(tall, width * 0.5)
	for side: float in [-1.0, 1.0]:
		var down := Vector3(side * cos(angle), -sin(angle), 0.0)
		var out := Vector3(side * sin(angle), cos(angle), 0.0)
		var middle: Vector3 = Vector3.UP * (from + tall) + down * reach * 0.5 + out * thickness * 0.5
		_box(Vector3(reach, thickness, length), middle, material, Basis(Vector3.BACK, -side * angle))
	# Closes the gap between them along the ridge.
	var ridge: Vector3 = Vector3.UP * (from + tall)
	_cone_between(ridge + Vector3.BACK * length * 0.5, ridge + Vector3.FORWARD * length * 0.5, thickness, thickness, material, 12)
