@tool
class_name RockBlock
extends StagePiece
## Solid block of rock, for the walls of a cave. It casts no shadow, so a cave
## isn't dark inside, unless it should.
## Origin: middle of the bottom.

@export var size: Vector3 = Vector3(4.0, 4.0, 4.0):
	set(value):
		size = value
		queue_rebuild()

@export var casts_shadow: bool = false:
	set(value):
		casts_shadow = value
		queue_rebuild()


func _build() -> void:
	var mesh: MeshInstance3D = _add_box(size, Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5))
	if not casts_shadow:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _default_material() -> Material:
	return preload("res://materials/stages/cave_rock.tres")
