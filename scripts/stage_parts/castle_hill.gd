@tool
class_name CastleHill
extends CampPiece
## Steep square rock that the ice castle stands on. Too steep to stay on.
## Origin: middle of its top.

## Half the width of the top.
@export_range(1.0, 100.0, 0.5, "suffix:m") var half_width: float = 28.0:
	set(value):
		half_width = value
		queue_rebuild()
@export_range(1.0, 200.0, 0.5, "suffix:m") var depth: float = 60.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	_side(half_width, half_width * 1.12, 0.0, depth * 0.2, 0.0)
	_side(half_width * 1.05, half_width * 1.35, depth * 0.14, depth * 0.5, 9.0)
	_side(half_width * 1.2, half_width * 1.9, depth * 0.42, depth, -7.0)


## A square block that gets wider below.
func _side(top: float, bottom: float, from: float, to: float, turn_degrees: float) -> void:
	var rock: MeshInstance3D = _cone(bottom * sqrt(2.0), top * sqrt(2.0), -to, -from, _material(), Vector3.ZERO, 4)
	var turn := Basis(Vector3.UP, PI * 0.25 + deg_to_rad(turn_degrees))
	for part: Node in [rock, _generated_nodes[-2]]:
		(part as Node3D).basis = turn
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _default_material() -> Material:
	return preload("res://materials/stages/castle_hill.tres")
