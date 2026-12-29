@tool
class_name JungleVine
extends MeshInstance3D
## Vine that hangs between two places, with leaves and flowers. It's soft, so keep
## it over everybody's heads.
## Origin: its left end. It runs along local X.

const STEPS: int = 14
const VINE: Material = preload("res://materials/stages/tribe_vine.tres")
const LEAF: Material = preload("res://materials/stages/jungle_moss.tres")
const FLOWERS: Array[Material] = [preload("res://materials/stages/flower_pink.tres"), preload("res://materials/stages/flower_white.tres"), preload("res://materials/stages/flower_violet.tres")]

@export_range(0.5, 80.0, 0.1, "suffix:m") var length: float = 10.0:
	set(value):
		length = value
		_rebuild_if_ready()
## Of the right end over the left one.
@export_range(-40.0, 40.0, 0.1, "suffix:m") var rise: float = 0.0:
	set(value):
		rise = value
		_rebuild_if_ready()
@export_range(0.0, 20.0, 0.1, "suffix:m") var sag: float = 1.8:
	set(value):
		sag = value
		_rebuild_if_ready()
@export_range(0.02, 1.0, 0.01, "suffix:m") var thickness: float = 0.11:
	set(value):
		thickness = value
		_rebuild_if_ready()
@export var vine_seed: int = 1:
	set(value):
		vine_seed = value
		_rebuild_if_ready()


func _ready() -> void:
	_rebuild()


func _rebuild_if_ready() -> void:
	if is_node_ready():
		_rebuild()


func _rebuild() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = vine_seed
	var vine: SurfaceTool = _begin()
	var leaves: SurfaceTool = _begin()
	var flowers: SurfaceTool = _begin()
	var rod := CylinderMesh.new()
	rod.radial_segments = 6
	rod.rings = 0
	for i: int in STEPS:
		var from: Vector3 = _point(float(i) / STEPS)
		var to: Vector3 = _point(float(i + 1) / STEPS)
		rod.top_radius = thickness
		rod.bottom_radius = thickness
		rod.height = from.distance_to(to) * 1.05
		MeshBuilder.append(vine, rod, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5))
	var count: int = roundi(length * 1.6)
	for i: int in count:
		var at: Vector3 = _point((i + random.randf()) / count)
		var turn := Basis(Vector3.UP, random.randf() * TAU) * Basis(Vector3.RIGHT, random.randf_range(2.0, 2.8))
		add_petal(leaves, at, turn, random.randf_range(0.5, 0.95), 0.2)
	for i: int in maxi(1, roundi(length / 3.5)):
		var at: Vector3 = _point((i + random.randf_range(0.2, 0.8)) / maxi(1, roundi(length / 3.5)))
		for petal: int in 5:
			add_petal(flowers, at + Vector3.DOWN * 0.1, Basis(Vector3.UP, petal * TAU / 5.0) * Basis(Vector3.RIGHT, 1.9), 0.42, 0.17)
	var built := ArrayMesh.new()
	vine.set_material(VINE)
	leaves.set_material(LEAF)
	flowers.set_material(FLOWERS[vine_seed % FLOWERS.size()])
	for surface: SurfaceTool in [vine, leaves, flowers]:
		surface.commit(built)
	mesh = built


## A pointed, flat leaf that starts at this place and goes along the turn's Y.
static func add_petal(surface: SurfaceTool, at: Vector3, turn: Basis, reach: float, half_width: float) -> void:
	var blade := CylinderMesh.new()
	blade.radial_segments = 6
	blade.rings = 0
	blade.bottom_radius = half_width
	blade.top_radius = 0.0
	blade.height = reach * 0.65
	var stem := CylinderMesh.new()
	stem.radial_segments = 6
	stem.rings = 0
	stem.bottom_radius = half_width * 0.25
	stem.top_radius = half_width
	stem.height = reach * 0.35
	var flat := turn * Basis.from_scale(Vector3(1.0, 1.0, 0.22))
	MeshBuilder.append(surface, stem, Transform3D(flat, at + turn.y * reach * 0.175))
	MeshBuilder.append(surface, blade, Transform3D(flat, at + turn.y * reach * 0.675))


func _point(share: float) -> Vector3:
	return Vector3(length * share, rise * share - sag * 4.0 * share * (1.0 - share), 0.0)


func _begin() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface
