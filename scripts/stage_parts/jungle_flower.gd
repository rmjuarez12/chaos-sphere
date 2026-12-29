@tool
class_name JungleFlower
extends MeshInstance3D
## Clump of big flowers. The ball rolls right through it, so keep it off the path.
## Origin: middle, on the floor.

const STEM: Material = preload("res://materials/stages/tribe_vine.tres")
const HEART: Material = preload("res://materials/stages/tribe_gold.tres")

enum Tint { PINK, WHITE, VIOLET }

@export_range(0.2, 10.0, 0.1, "suffix:m") var size: float = 1.4:
	set(value):
		size = value
		_rebuild_if_ready()
@export_range(1, 12, 1) var blossoms: int = 4:
	set(value):
		blossoms = value
		_rebuild_if_ready()
@export var tint: Tint = Tint.PINK:
	set(value):
		tint = value
		_rebuild_if_ready()
@export var flower_seed: int = 1:
	set(value):
		flower_seed = value
		_rebuild_if_ready()


func _ready() -> void:
	_rebuild()


func _rebuild_if_ready() -> void:
	if is_node_ready():
		_rebuild()


func _rebuild() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = flower_seed
	var green := SurfaceTool.new()
	var petals := SurfaceTool.new()
	var hearts := SurfaceTool.new()
	for surface: SurfaceTool in [green, petals, hearts]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rod := CylinderMesh.new()
	rod.radial_segments = 6
	rod.rings = 0
	for i: int in blossoms:
		var turn: float = TAU * (i + random.randf() * 0.5) / blossoms
		var out := Vector3(sin(turn), 0.0, cos(turn))
		var foot: Vector3 = out * size * 0.12
		var head: Vector3 = out * size * random.randf_range(0.3, 0.55) + Vector3.UP * size * random.randf_range(0.6, 1.05)
		rod.bottom_radius = size * 0.05
		rod.top_radius = size * 0.035
		rod.height = foot.distance_to(head)
		var lean := Basis(Quaternion(Vector3.UP, (head - foot).normalized()))
		MeshBuilder.append(green, rod, Transform3D(lean, (foot + head) * 0.5))
		JungleVine.add_petal(green, foot, Basis(Vector3.UP, turn + 0.6) * Basis(Vector3.RIGHT, 0.9), size * 0.75, size * 0.14)
		for petal: int in 6:
			JungleVine.add_petal(petals, head, lean * Basis(Vector3.UP, petal * TAU / 6.0) * Basis(Vector3.RIGHT, 1.05), size * 0.42, size * 0.13)
		rod.bottom_radius = size * 0.1
		rod.top_radius = size * 0.08
		rod.height = size * 0.14
		MeshBuilder.append(hearts, rod, Transform3D(lean, head + lean.y * size * 0.06))
	var built := ArrayMesh.new()
	green.set_material(STEM)
	petals.set_material(JungleVine.FLOWERS[[0, 1, 2][tint]])
	hearts.set_material(HEART)
	for surface: SurfaceTool in [green, petals, hearts]:
		surface.commit(built)
	mesh = built
