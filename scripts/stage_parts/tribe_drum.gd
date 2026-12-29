@tool
class_name TribeDrum
extends TribePiece
## Painted drum with a skin on top. Origin: middle of its foot.

const POST: Material = preload("res://materials/stages/tribe_wood.tres")
const HIDE: Material = preload("res://materials/stages/tribe_hide.tres")

@export_range(0.3, 6.0, 0.1, "suffix:m") var height: float = 1.3:
	set(value):
		height = value
		queue_rebuild()
@export_range(0, 2, 1) var paint: int = 0:
	set(value):
		paint = value
		queue_rebuild()


func _build() -> void:
	var r: float = height * 0.42
	_cone(r * 0.75, r * 0.6, 0.0, height * 0.35, POST, Vector3.ZERO, 12)
	_cone(r * 0.6, r, height * 0.35, height * 0.9, PAINTS[paint], Vector3.ZERO, 12)
	_cone(r * 1.08, r * 1.08, height * 0.86, height * 0.95, GOLD, Vector3.ZERO, 12)
	_cone(r, r * 0.94, height * 0.94, height, HIDE, Vector3.ZERO, 12)
	for i: int in 6:
		var turn: float = TAU * i / 6.0
		var out := Vector3(sin(turn), 0.0, cos(turn))
		_cone_between(out * r * 0.68 + Vector3.UP * height * 0.4, out * r * 1.06 + Vector3.UP * height * 0.88, 0.035, 0.035, HIDE, 5)
