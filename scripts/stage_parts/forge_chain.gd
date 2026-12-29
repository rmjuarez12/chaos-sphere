@tool
class_name ForgeChain
extends ForgePiece
## Heavy iron chain that hangs down, with a hook at its end.
## Origin: where it hangs from.

@export_range(1.0, 60.0, 0.1, "suffix:m") var length: float = 6.0:
	set(value):
		length = value
		queue_rebuild()
## Of one link.
@export_range(0.2, 4.0, 0.1, "suffix:m") var link: float = 0.9:
	set(value):
		link = value
		queue_rebuild()


func _build() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = link * 0.26
	ring.outer_radius = link * 0.44
	ring.rings = 10
	ring.ring_segments = 6
	var chain := SurfaceTool.new()
	chain.begin(Mesh.PRIMITIVE_TRIANGLES)
	var links: int = maxi(roundi((length - link * 1.5) / (link * 0.8)), 1)
	for i: int in links:
		var turn := Basis(Vector3.UP, PI * 0.5 * (i % 2)) * Basis(Vector3.RIGHT, PI * 0.5)
		MeshBuilder.append(chain, ring, Transform3D(turn.scaled(Vector3(1.0, 1.3, 1.0)), Vector3.DOWN * link * (0.5 + 0.8 * i)))
	chain.set_material(IRON)
	var end: float = link * 0.8 * links
	var shape := BoxShape3D.new()
	shape.size = Vector3(link * 0.5, end, link * 0.5)
	_add_shape_and_mesh(shape, chain.commit(), Transform3D.IDENTITY)
	(_generated_nodes[0] as Node3D).position = Vector3.DOWN * end * 0.5
	var hook: Vector3 = Vector3.DOWN * (end + link * 0.2)
	var bend: PackedVector2Array = [Vector2(0.0, 0.2), Vector2(0.0, -0.5), Vector2(0.35, -0.9), Vector2(0.75, -0.75), Vector2(0.8, -0.35)]
	for i: int in bend.size() - 1:
		_cone_between(hook + Vector3(bend[i].x, bend[i].y, 0.0) * link, hook + Vector3(bend[i + 1].x, bend[i + 1].y, 0.0) * link,
			link * 0.17, link * (0.17 if i < 3 else 0.03), IRON, 8)
