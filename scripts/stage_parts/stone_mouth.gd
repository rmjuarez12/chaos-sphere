@tool
class_name StoneMouth
extends StagePiece
## Carved serpent's face with its mouth wide open, at the top of a BoulderRun.
## Nobody can roll into it.
## Origin: middle of the floor in the opening. The face looks toward -Z.

const DEPTH: float = 3.0

## Of the opening. A boulder has to fit through.
@export_range(1.0, 20.0, 0.1, "suffix:m") var width: float = 4.2:
	set(value):
		width = value
		queue_rebuild()
@export_range(1.0, 20.0, 0.1, "suffix:m") var height: float = 4.2:
	set(value):
		height = value
		queue_rebuild()
## Stone on either side of the opening.
@export_range(0.2, 10.0, 0.1, "suffix:m") var side_width: float = 1.4:
	set(value):
		side_width = value
		queue_rebuild()
@export var eye_material: Material = preload("res://materials/stages/temple_light.tres")
@export var dark_material: Material = preload("res://materials/stages/temple_dark.tres")
@export var fang_material: Material = preload("res://materials/stages/plant_teeth.tres")


func _build() -> void:
	var brow: float = 2.6
	for side: float in [-1.0, 1.0]:
		_add_box(Vector3(side_width, height, DEPTH), _at(side * (width + side_width) * 0.5, height * 0.5, DEPTH * 0.5))
		# Eyes, set into the brow, and nostrils between them.
		_add_box(Vector3(width * 0.24, 0.75, 0.3), Transform3D(Basis(Vector3.BACK, side * 0.3), Vector3(side * width * 0.36, height + 1.35, -0.3)), eye_material)
		_add_box(Vector3(width * 0.36, 0.35, 0.9), Transform3D(Basis(Vector3.BACK, side * 0.3), Vector3(side * width * 0.37, height + 2.0, -0.4)))
		_add_box(Vector3(0.3, 0.3, 0.14), _at(side * width * 0.1, height + 0.6, -0.72), dark_material)
		var fang := CylinderMesh.new()
		fang.top_radius = 0.3
		fang.bottom_radius = 0.02
		fang.height = 0.95
		fang.radial_segments = 8
		fang.material = fang_material
		var fang_shape := CylinderShape3D.new()
		fang_shape.radius = 0.2
		fang_shape.height = 0.8
		_add_shape_and_mesh(fang_shape, fang, _at(side * width * 0.4, height - 0.42, -0.35))
	_add_box(Vector3(width + side_width * 2.0, brow, DEPTH), _at(0.0, height + brow * 0.5, DEPTH * 0.5))
	_add_box(Vector3(width * 0.55, 1.0, 0.8), _at(0.0, height + 0.5, -0.3))
	# The darkness. Boulders come through it, but nothing else does.
	_add_box(Vector3(width, height, 0.2), _at(0.0, height * 0.5, 0.7), dark_material)


func _at(right: float, up: float, back: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(right, up, back))


func _default_material() -> Material:
	return preload("res://materials/stages/temple_wall.tres")
