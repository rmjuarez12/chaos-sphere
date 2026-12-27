@tool
class_name LostTemple
extends Node3D
## Step pyramid in the distance, with a stairway and a lit doorway on its +Z
## side. Only scenery, so keep it well away from where the ball goes.
## Origin: middle of the bottom.

@export_range(10.0, 300.0, 1.0, "suffix:m") var width: float = 90.0
@export_range(2, 20, 1) var steps: int = 7
@export_range(1.0, 30.0, 0.5, "suffix:m") var step_height: float = 8.0
@export var stone_material: Material = preload("res://materials/stages/temple_stone.tres")
@export var moss_material: Material = preload("res://materials/stages/temple_moss.tres")
@export var light_material: Material = preload("res://materials/stages/temple_light.tres")


func _ready() -> void:
	add_to_group(StageBackdrop.SCENERY_GROUP)
	var shrink: float = width * 0.76 / steps
	for step: int in steps:
		var wide: float = width - shrink * step
		var up: float = step * step_height
		_add_box(Vector3(wide, step_height, wide), Vector3.UP * (up + step_height * 0.5), stone_material)
		_add_box(Vector3(wide + 1.2, step_height * 0.16, wide + 1.2), Vector3.UP * (up + step_height * 0.94), moss_material)
		# The stairway, one block per step.
		_add_box(Vector3(width * 0.16, step_height * 0.5, shrink * 0.5 + 1.5),
			Vector3(0.0, up + step_height * 0.25, wide * 0.5 + shrink * 0.12), moss_material)
	var top: float = steps * step_height
	var hall: float = width * 0.17
	_add_box(Vector3(hall, hall * 0.8, hall), Vector3.UP * (top + hall * 0.4), stone_material)
	_add_box(Vector3(hall * 1.25, hall * 0.18, hall * 1.25), Vector3.UP * (top + hall * 0.88), moss_material)
	_add_box(Vector3(hall * 0.34, hall * 0.52, 0.6), Vector3(0.0, top + hall * 0.26, hall * 0.5), light_material)


func _add_box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
