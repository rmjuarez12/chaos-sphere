@tool
class_name CampTent
extends CampPiece
## Tent of the expedition, open towards +Z with light inside. Origin: middle of its floor.

@export var size := Vector3(3.0, 2.2, 3.6):
	set(value):
		size = value
		queue_rebuild()


func _build() -> void:
	_gable(size.x, size.y, size.z, 0.0, _material())
	_roof_slabs(size.x, size.y, size.z + 0.3, 0.0, 0.08, 0.15, _material())
	# The opening: light in a dark frame, flat on the front.
	for part: Array in [[0.62, 0.002, DARK_WOOD], [0.46, 0.004, LIGHT]]:
		var mesh := PrismMesh.new()
		mesh.size = Vector3(size.x * part[0], size.y * part[0], 0.1)
		mesh.material = part[2]
		_add_shape_and_mesh(MeshBuilder.create_convex_shape(mesh), mesh, Transform3D(Basis.IDENTITY, Vector3(0.0, mesh.size.y * 0.5, size.z * 0.5 - 0.05 + part[1])))
	for z: float in [-0.5, 0.5]:
		_cone(0.06, 0.06, 0.0, size.y + 0.4, DARK_WOOD, Vector3(0.0, 0.0, (size.z + 0.3) * z))
	# Snow along both sides.
	for side: float in [-1.0, 1.0]:
		_cone_between(Vector3(side * size.x * 0.52, 0.0, -size.z * 0.5), Vector3(side * size.x * 0.52, 0.0, size.z * 0.5), 0.28, 0.28, SNOW, 8)


func _default_material() -> Material:
	return RED
