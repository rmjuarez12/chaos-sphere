@tool
class_name Brazier
extends ForgePiece
## Bowl of fire on an iron post, for the corners of the floors, over the rails.
## Its flames flicker. Origin: middle, at the height of the floor.

@export_range(0.6, 20.0, 0.1, "suffix:m") var height: float = 2.2:
	set(value):
		height = value
		queue_rebuild()
## How far its foot goes down along the side of the floor.
@export_range(0.0, 10.0, 0.05, "suffix:m") var depth: float = 1.0:
	set(value):
		depth = value
		queue_rebuild()

const FLAME: Material = preload("res://materials/stages/camp_flame.tres")

var _flames: Array[MeshInstance3D] = []
var _time: float = 0.0


func _build() -> void:
	_flames.clear()
	_cone(0.3, 0.3, -depth, 0.5, BRICK)
	_cone(0.13, 0.13, 0.5, height - 0.5, IRON)
	_cone(0.2, 0.55, height - 0.5, height, BRONZE)
	_cone(0.46, 0.46, height - 0.1, height + 0.05, GLOW)
	_flames.append(_cone(0.38, 0.0, height, height + 1.0, FLAME, Vector3.ZERO, 7))
	_flames.append(_cone(0.22, 0.0, height, height + 0.75, GLOW, Vector3(0.14, 0.0, 0.16), 7))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	for i: int in _flames.size():
		var flicker: float = 1.0 + 0.1 * sin(_time * (7.0 + i * 2.3) + i * 2.0) + 0.06 * sin(_time * 13.7 + i)
		_flames[i].scale = Vector3(2.0 - flicker, flicker, 2.0 - flicker)
