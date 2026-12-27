@tool
class_name JungleFern
extends MeshInstance3D
## Clump of long, thin leaves. The ball rolls right through it, so keep it off
## the path anyway.
## Origin: middle, on the floor.

const JOINTS: int = 5

@export_range(0.2, 10.0, 0.1, "suffix:m") var size: float = 1.6:
	set(value):
		size = value
		_rebuild_if_ready()
@export_range(3, 30, 1) var fronds: int = 9:
	set(value):
		fronds = value
		_rebuild_if_ready()
@export var fern_seed: int = 1:
	set(value):
		fern_seed = value
		_rebuild_if_ready()
@export var fern_material: Material = preload("res://materials/stages/jungle_fern.tres")


func _ready() -> void:
	_rebuild()


func _rebuild_if_ready() -> void:
	if is_node_ready():
		_rebuild()


func _rebuild() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = fern_seed
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i: int in fronds:
		var turn: float = TAU * (i + random.randf() * 0.6) / fronds
		var out := Vector3(sin(turn), 0.0, cos(turn))
		var aside: Vector3 = out.cross(Vector3.UP)
		var reach: float = size * random.randf_range(0.75, 1.1)
		var up: float = random.randf_range(0.7, 1.15)
		var last: PackedVector3Array = []
		for joint: int in JOINTS + 1:
			var along: float = float(joint) / JOINTS
			# Up first, then bending over.
			var spine: Vector3 = (out * along * 0.9 + Vector3.UP * up * sin(along * 2.3) * 0.85) * reach
			var half: Vector3 = aside * reach * 0.14 * sin(PI * minf(along * 0.85 + 0.15, 1.0))
			var now := PackedVector3Array([spine - half, spine + Vector3.DOWN * reach * 0.04, spine + half])
			if joint > 0:
				for side: int in 2:
					for point: Vector3 in [last[side], now[side], last[side + 1], last[side + 1], now[side], now[side + 1]]:
						surface.add_vertex(point)
			last = now
	surface.generate_normals()
	surface.set_material(fern_material)
	mesh = surface.commit()
