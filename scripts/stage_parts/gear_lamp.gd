@tool
class_name GearLamp
extends StagePiece
## Lamp post with a cogwheel at its foot. Goes on the corner of a floor, over the
## rails. Origin: middle, at the height of the floor.

@export_range(1.0, 20.0, 0.1, "suffix:m") var height: float = 3.0:
	set(value):
		height = value
		queue_rebuild()
## How far its foot goes down along the side of the floor.
@export_range(0.0, 10.0, 0.05, "suffix:m") var depth: float = 1.0:
	set(value):
		depth = value
		queue_rebuild()
@export var light_material: Material = preload("res://materials/stages/clock_lamp.tres")
@export var iron_material: Material = preload("res://materials/stages/clock_iron.tres")


func _build() -> void:
	_part(0.3, 0.3, -depth, 0.85, _material())
	_part(0.1, 0.14, 0.85, height - 0.75, iron_material)
	_part(0.3, 0.12, height - 0.75, height - 0.6, _material())
	_part(0.32, 0.24, height - 0.6, height, light_material)
	_part(0.0, 0.46, height, height + 0.38, _material())
	var foot := CylinderShape3D.new()
	foot.radius = 0.5
	foot.height = 0.16
	var gear: MeshInstance3D = _add_shape_and_mesh(foot, GearMesh.create(0.5, 0.16, 10, 0, _material()), Transform3D(Basis.IDENTITY, Vector3.UP * 0.75))
	gear.basis = Basis(Vector3.RIGHT, PI * 0.5)


func _part(top: float, bottom: float, from: float, to: float, material: Material) -> void:
	var part: MeshInstance3D = _add_cylinder(maxf(top, bottom), to - from, Transform3D(Basis.IDENTITY, Vector3.UP * (from + to) * 0.5), material)
	(part.mesh as CylinderMesh).top_radius = top
	(part.mesh as CylinderMesh).bottom_radius = bottom
	(part.mesh as CylinderMesh).radial_segments = 12


func _default_material() -> Material:
	return preload("res://materials/stages/clock_brass.tres")
