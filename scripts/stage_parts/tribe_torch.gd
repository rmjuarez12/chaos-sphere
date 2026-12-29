@tool
class_name TribeTorch
extends TribePiece
## Burning torch on a carved post. Its flame flickers.
## Origin: middle, at the height of the floor beside it.

const POST: Material = preload("res://materials/stages/tribe_wood.tres")
const FLAME: Material = preload("res://materials/stages/camp_flame.tres")

@export_range(0.6, 20.0, 0.1, "suffix:m") var height: float = 2.4:
	set(value):
		height = value
		queue_rebuild()
## How far its foot goes down along the side of the floor.
@export_range(0.0, 60.0, 0.05, "suffix:m") var depth: float = 1.0:
	set(value):
		depth = value
		queue_rebuild()

var _flames: Array[MeshInstance3D] = []
var _time: float = 0.0


func _build() -> void:
	_flames.clear()
	_cone(0.17, 0.13, -depth, height - 0.4, POST, Vector3.ZERO, 8)
	_cone(0.24, 0.24, height * 0.55, height * 0.55 + 0.2, FADED_RED, Vector3.ZERO, 8)
	_cone(0.15, 0.4, height - 0.45, height, STONE, Vector3.ZERO, 8)
	_flames.append(_cone(0.34, 0.0, height - 0.05, height + 0.95, FLAME, Vector3.ZERO, 7))
	_flames.append(_cone(0.2, 0.0, height - 0.05, height + 0.65, EYE, Vector3(0.13, 0.0, 0.14), 7))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	for i: int in _flames.size():
		var flicker: float = 1.0 + 0.1 * sin(_time * (7.0 + i * 2.3) + i * 2.0) + 0.06 * sin(_time * 13.7 + i)
		_flames[i].scale = Vector3(2.0 - flicker, flicker, 2.0 - flicker)
