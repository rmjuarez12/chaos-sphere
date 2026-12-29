@tool
class_name GearRack
extends StagePiece
## Beam with teeth along its top, which cogwheels roll on: the tracks of moving
## platforms. Origin: its middle. It lies along Z, its teeth toward +Y.

@export_range(0.5, 200.0, 0.1, "suffix:m") var length: float = 10.0:
	set(value):
		length = value
		queue_rebuild()
@export_range(0.05, 5.0, 0.05, "suffix:m") var width: float = 0.4:
	set(value):
		width = value
		queue_rebuild()
@export_range(0.05, 5.0, 0.05, "suffix:m") var height: float = 0.35:
	set(value):
		height = value
		queue_rebuild()
## From one tooth to the next.
@export_range(0.1, 5.0, 0.01, "suffix:m") var tooth_spacing: float = 0.44:
	set(value):
		tooth_spacing = value
		queue_rebuild()


func _build() -> void:
	var tooth_height: float = height * 0.4
	var beam: float = height - tooth_height
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	box.size = Vector3(width, beam, length)
	MeshBuilder.append(surface, box, Transform3D(Basis.IDENTITY, Vector3.DOWN * tooth_height * 0.5))
	var tooth := BoxMesh.new()
	tooth.size = Vector3(width, tooth_height, tooth_spacing * 0.5)
	var count: int = floori(length / tooth_spacing)
	for i: int in count:
		MeshBuilder.append(surface, tooth, Transform3D(Basis.IDENTITY, Vector3(0.0, beam * 0.5, (i - (count - 1) * 0.5) * tooth_spacing)))
	surface.set_material(_material())
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, length)
	_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)


func _default_material() -> Material:
	return preload("res://materials/stages/clock_iron.tres")
