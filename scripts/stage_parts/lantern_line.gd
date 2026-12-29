@tool
class_name LanternLine
extends JungleVine
## Rope with lanterns that hangs between two places. Like a JungleVine, keep it over
## everybody's heads. Origin: its left end. It runs along local X.

const ROPE: Material = preload("res://materials/stages/rope.tres")
const CAP: Material = preload("res://materials/stages/tribe_red.tres")
const LIGHT: Material = preload("res://materials/stages/temple_light.tres")

@export_range(0.5, 20.0, 0.1, "suffix:m") var spacing: float = 2.6:
	set(value):
		spacing = value
		_rebuild_if_ready()
@export_range(0.1, 5.0, 0.05, "suffix:m") var lantern_size: float = 0.8:
	set(value):
		lantern_size = value
		_rebuild_if_ready()


func _rebuild() -> void:
	var rope: SurfaceTool = _begin()
	var caps: SurfaceTool = _begin()
	var lights: SurfaceTool = _begin()
	var rod := CylinderMesh.new()
	rod.radial_segments = 6
	rod.rings = 0
	rod.top_radius = thickness
	rod.bottom_radius = thickness
	for i: int in STEPS:
		var from: Vector3 = _point(float(i) / STEPS)
		var to: Vector3 = _point(float(i + 1) / STEPS)
		rod.height = from.distance_to(to) * 1.05
		MeshBuilder.append(rope, rod, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5))
	var count: int = maxi(1, roundi(length / spacing) - 1)
	for i: int in count:
		TreePiece.draw_lantern(rope, caps, lights, _point((i + 1.0) / (count + 1.0)), 0.25 + 0.35 * (i % 2), lantern_size)
	var built := ArrayMesh.new()
	rope.set_material(ROPE)
	caps.set_material(CAP)
	lights.set_material(LIGHT)
	for surface: SurfaceTool in [rope, caps, lights]:
		surface.commit(built)
	mesh = built
