@tool
class_name RockPillar
extends StagePiece
## Rough pillar of rock to steer around, from the floor of a cave to its roof.
## Origin: middle, on the floor. It goes a little way down, for an uneven floor.

const SUNK: float = 1.0

@export_range(0.3, 10.0, 0.05, "suffix:m") var radius: float = 1.1:
	set(value):
		radius = value
		queue_rebuild()
## Make it longer than the cave is high.
@export_range(1.0, 30.0, 0.1, "suffix:m") var height: float = 8.0:
	set(value):
		height = value
		queue_rebuild()
## Another number is another shape.
@export var rock_seed: int = 1:
	set(value):
		rock_seed = value
		queue_rebuild()


## Thinner in the middle, where the ball goes by.
func _build() -> void:
	for part: Array in [[-SUNK, height * 0.35, 1.25, 0.85], [height * 0.35, height, 0.85, 1.5]]:
		var outlines: Array[Vector4] = [
			Vector4(radius * part[2], radius * part[2], 0.0, part[0]), Vector4(radius * part[3], radius * part[3], 0.0, part[1])]
		# Stacked upward instead of along Z. The same corners where the two meet.
		var rings: Array[PackedVector3Array] = RockHull.outline_corners(outlines, Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), 0.0, rock_seed)
		var mesh: MeshInstance3D = _add_shape_and_mesh(RockHull.create_shape(rings), RockHull.create_mesh(rings, _material()),
			Transform3D(Basis(Vector3.UP, rock_seed * 1.1), Vector3.ZERO))
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _default_material() -> Material:
	return preload("res://materials/stages/golem_rock.tres")
