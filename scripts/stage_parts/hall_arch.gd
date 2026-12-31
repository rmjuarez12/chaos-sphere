@tool
class_name HallArch
extends FortressPiece
## Rib of a great hall: two piers and a pointed arch from one to the other. The roof
## that it once carried is gone. Origin: middle of the floor. The arch spans local X.

const STONES: int = 9

## Between the middles of the piers.
@export_range(4.0, 120.0, 0.5, "suffix:m") var span: float = 46.0:
	set(value):
		span = value
		queue_rebuild()
## Where the arch starts.
@export_range(1.0, 60.0, 0.5, "suffix:m") var pier_height: float = 16.0:
	set(value):
		pier_height = value
		queue_rebuild()
@export_range(0.0, 100.0, 0.5, "suffix:m") var depth: float = 40.0:
	set(value):
		depth = value
		queue_rebuild()
@export_range(0.5, 8.0, 0.1, "suffix:m") var thickness: float = 2.4:
	set(value):
		thickness = value
		queue_rebuild()
## How far across each side still reaches, for one that is broken. 1 = all the way.
@export var whole := Vector2.ONE:
	set(value):
		whole = value
		queue_rebuild()


func _build() -> void:
	var half: float = span * 0.5
	# Each side is part of a circle around a place beyond the middle.
	var radius: float = span * 0.68
	var middle: float = radius - half
	var end: float = acos(middle / radius)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(thickness, pier_height + depth, thickness), Vector3(side * half, (pier_height - depth) * 0.5, 0.0), BRICK)
		_box(Vector3(thickness + 0.8, 1.0, thickness + 0.8), Vector3(side * half, pier_height, 0.0), GOLD)
		_box(Vector3(thickness + 0.9, 1.2, thickness + 0.9), Vector3(side * half, 0.6, 0.0), STONE)
		var count: int = roundi(STONES * (whole.x if side < 0.0 else whole.y))
		for i: int in count:
			var angle: float = end * (i + 0.5) / STONES
			var at := Vector3(side * (cos(angle) * radius - middle), pier_height + sin(angle) * radius, 0.0)
			# Every other one is a little larger, so that no two faces lie in one plane.
			var more: float = 0.16 * (i % 2)
			_box(Vector3(thickness * 0.8 + more, end * radius / STONES + 0.5, thickness * 0.8 + more), at, STONE if i % 2 == 0 else BRICK, Basis(Vector3.BACK, side * angle))
	if whole == Vector2.ONE:
		_box(Vector3(2.2, 3.0, 2.6), Vector3(0.0, pier_height + sin(end) * radius, 0.0), GOLD)
