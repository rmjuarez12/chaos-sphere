@tool
class_name SerpentStatue
extends StoneSerpent
## Guardian of the temple: a stone serpent that rears up on its plinth, with a crest of
## feathers. Looks toward +Z. Origin: middle of the plinth's foot.

@export_range(0.2, 5.0, 0.05) var size: float = 1.0:
	set(value):
		size = value
		queue_rebuild()
## How far its plinth goes down beside a floor.
@export_range(0.0, 100.0, 0.5, "suffix:m") var depth: float = 0.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	var s: float = size
	_box(Vector3(2.6 * s, 1.0 * s + depth, 2.6 * s), Vector3(0.0, (1.0 * s - depth) * 0.5, 0.0), WALL)
	_box(Vector3(2.84, 0.24, 2.84) * s, Vector3(0.0, 0.9, 0.0) * s, FADED_RED)
	var way := PackedVector3Array([Vector3(0.0, 4.5, 0.55), Vector3(0.0, 3.9, 0.0), Vector3(0.0, 3.1, -0.35), Vector3(0.0, 2.5, -0.3), Vector3(-0.25, 2.1, 0.15)])
	# Every coil lies outside and below the one before.
	for i: int in 13:
		var turn: float = i * TAU / 8.0 + 0.4
		way.append(Vector3(sin(turn) * (0.5 + i * 0.045), 1.88 - i * 0.05 - maxi(i - 8, 0) * 0.04, cos(turn) * (0.5 + i * 0.045)))
	for i: int in way.size():
		way[i] *= s
	var surface: SurfaceTool = build_tube(way, 0.4 * s, 2.0 * s)
	surface.set_material(skin_material)
	_add_shape_and_mesh(MeshBuilder.create_trimesh_shape([surface]), surface.commit(), Transform3D.IDENTITY)
	_build_head(Vector3(0.0, 4.55, 0.35) * s, Basis.IDENTITY, 0.55 * s)
