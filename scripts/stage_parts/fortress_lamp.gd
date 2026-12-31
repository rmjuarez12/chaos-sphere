@tool
class_name FortressLamp
extends FortressPiece
## Iron post with violet light in a cage. Origin: middle, at the height of the floor
## beside it.

@export_range(0.6, 20.0, 0.1, "suffix:m") var height: float = 3.0:
	set(value):
		height = value
		queue_rebuild()
## How far its foot goes down along the side of the floor.
@export_range(0.0, 10.0, 0.05, "suffix:m") var depth: float = 1.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	_cone(0.2, 0.12, -depth, height, IRON, Vector3.ZERO, 8)
	_cone(0.12, 0.42, height, height + 0.25, IRON, Vector3.ZERO, 6)
	_cone(0.3, 0.38, height + 0.25, height + 1.0, GLOW, Vector3.ZERO, 6)
	_cone(0.56, 0.06, height + 1.0, height + 1.5, IRON, Vector3.ZERO, 6)
	_ball(0.12, Vector3.UP * (height + 1.55), GOLD)
