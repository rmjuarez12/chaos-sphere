@tool
class_name HoleFrame
extends TreePiece
## Painted stones that arch over one of the holes the serpent strikes from. They leave
## out what's near the floor, where the ball rolls.
## Origin: middle of the hole, on the wall. It looks toward +Z.

const STONES: int = 11

## Up to the inner side of the stones.
@export_range(0.5, 10.0, 0.05, "suffix:m") var radius: float = 2.35:
	set(value):
		radius = value
		queue_rebuild()
## How far they go down on both sides: 90 = to the middle of the hole.
@export_range(30.0, 170.0, 1.0, "suffix:°") var half_angle: float = 98.0:
	set(value):
		half_angle = value
		queue_rebuild()


func _build() -> void:
	var step: float = deg_to_rad(half_angle) * 2.0 / STONES
	for i: int in STONES:
		var turn: float = (i - (STONES - 1) * 0.5) * step
		var is_top: bool = i == STONES / 2
		var tall: float = 0.95 if is_top else 0.62
		var pose := Transform3D(Basis(Vector3.FORWARD, turn), Vector3(sin(turn), cos(turn), 0.0) * (radius + tall * 0.5))
		var size := Vector3((radius + 0.3) * step * 0.93, tall, 0.5 if is_top else 0.36)
		_draw_box(size, pose, STONE if i % 2 == 0 else PAINTS[(i / 2) % 2])
		_add_solid_box(size, pose)
	_draw_box(Vector3(0.42, 0.42, 0.16), Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0.0, radius + 0.5, 0.26)), JEWEL)
	_finish_drawing()
