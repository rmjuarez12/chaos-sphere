@tool
class_name SkyCrack
extends MeshInstance3D
## A crack in the Chaos Sphere, far up in the sky, with light behind it. Every world
## the player clears has left one. Origin: its middle; it faces +Z.

const LIGHT: Material = preload("res://materials/stages/sky_crack.tres")

## From end to end.
@export_range(5.0, 1000.0, 1.0, "suffix:m") var length: float = 160.0:
	set(value):
		length = value
		_rebuild()
@export_range(0.5, 50.0, 0.5, "suffix:m") var width: float = 7.0:
	set(value):
		width = value
		_rebuild()
@export_range(0, 12, 1) var branches: int = 5:
	set(value):
		branches = value
		_rebuild()
## Another number is another crack.
@export var crack_seed: int = 1:
	set(value):
		crack_seed = value
		_rebuild()


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rebuild()


func _rebuild() -> void:
	if not is_node_ready() and not is_inside_tree():
		return
	var random := RandomNumberGenerator.new()
	random.seed = crack_seed
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spine: PackedVector2Array = _line(Vector2(-length * 0.5, 0.0), Vector2(length * 0.5, 0.0), 14, random)
	_add_ribbon(surface, spine, width, true)
	for i: int in branches:
		var from: Vector2 = spine[2 + random.randi() % (spine.size() - 4)]
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var to: Vector2 = from + Vector2.from_angle(side * random.randf_range(0.6, 1.4)) * length * random.randf_range(0.14, 0.3)
		_add_ribbon(surface, _line(from, to, 5, random), width * 0.5, false)
	surface.set_material(LIGHT)
	mesh = surface.commit()


func _line(from: Vector2, to: Vector2, steps: int, random: RandomNumberGenerator) -> PackedVector2Array:
	var points := PackedVector2Array()
	var aside: Vector2 = (to - from).orthogonal().normalized() * from.distance_to(to) / steps
	for i: int in steps + 1:
		points.append(from.lerp(to, float(i) / steps) + aside * random.randf_range(-0.6, 0.6) * float(i > 0 and i < steps))
	return points


## Pointed at its end, and at its start too if it isn't a branch.
func _add_ribbon(surface: SurfaceTool, points: PackedVector2Array, wide: float, both: bool) -> void:
	var last: int = points.size() - 1
	for i: int in last:
		var corners: Array[Vector2] = []
		for k: int in [i, i + 1]:
			var way: Vector2 = (points[mini(k + 1, last)] - points[maxi(k - 1, 0)]).normalized().orthogonal()
			var share: float = float(k) / last
			var half: float = wide * 0.5 * (sin(share * PI) if both else 1.0 - share)
			corners.append(points[k] + way * half)
			corners.append(points[k] - way * half)
		for index: int in [0, 1, 2, 1, 3, 2]:
			surface.set_normal(Vector3.BACK)
			surface.add_vertex(Vector3(corners[index].x, corners[index].y, 0.0))
