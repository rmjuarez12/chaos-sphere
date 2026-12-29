class_name TorchFlame
extends RefCounted
## The mesh of a cartoon flame, 1 high and about 1 wide, standing on its origin: one
## big tongue, and small ones that come off its tip and rise. All of its movement is
## in materials/torch_flame.gdshader.

const MATERIAL: Material = preload("res://materials/stages/torch_flame.tres")
const CORNERS: int = 18
const RINGS: int = 14
const SPARKS: int = 3

static var _mesh: ArrayMesh


## The same one for all flames.
static func get_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_drop(surface, RINGS, CORNERS, 0)
	for spark: int in SPARKS:
		_add_drop(surface, 6, 8, spark + 1)
	surface.set_material(MATERIAL)
	_mesh = surface.commit()
	# It sways, and the small ones rise above it.
	_mesh.custom_aabb = AABB(Vector3(-0.7, -0.05, -0.7), Vector3(1.4, 1.7, 1.4))
	return _mesh


## Round below, pointed above. UV2.x tells the shader which one it is.
static func _add_drop(surface: SurfaceTool, rings: int, corners: int, number: int) -> void:
	for ring: int in rings:
		for corner: int in corners:
			for at: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)] as Array[Vector2i]:
				var up: float = float(ring + at.x) / rings
				var turn: float = TAU * (corner + at.y) / corners
				var out := Vector3(cos(turn), 0.0, sin(turn))
				var slope: float = (_get_radius(up + 0.01) - _get_radius(up - 0.01)) / 0.02
				surface.set_normal((out - Vector3.UP * slope).normalized())
				surface.set_uv(Vector2(float(corner + at.y) / corners, up))
				surface.set_uv2(Vector2(number, 0.0))
				surface.add_vertex(out * _get_radius(up) + Vector3.UP * up)


static func _get_radius(up: float) -> float:
	var at: float = clampf(up, 0.0, 1.0)
	return 1.12 * sqrt(at + 0.03) * pow(1.0 - at, 1.15)
