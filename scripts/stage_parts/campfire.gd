@tool
class_name Campfire
extends CampPiece
## Campfire in a ring of stones. Its flames flicker. Origin: middle, on the ground.

const FLAME: Material = preload("res://materials/stages/camp_flame.tres")
const EMBER: Material = preload("res://materials/stages/camp_light.tres")

var _flames: Array[MeshInstance3D] = []
var _time: float = 0.0


func _build() -> void:
	_flames.clear()
	for i: int in 7:
		_ball(0.26, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 7.0) * 0.85 + Vector3.UP * 0.1, ROCK)
	for i: int in 4:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 4.0 + 0.4)
		_cone_between(out * 0.65 + Vector3.UP * 0.05, -out * 0.1 + Vector3.UP * 0.75, 0.12, 0.1, DARK_WOOD, 8)
	_flames.append(_cone(0.42, 0.0, 0.2, 1.7, FLAME, Vector3.ZERO, 7))
	_flames.append(_cone(0.3, 0.0, 0.2, 1.2, EMBER, Vector3(0.18, 0.0, 0.22), 7))
	_flames.append(_cone(0.26, 0.0, 0.2, 1.0, FLAME, Vector3(-0.3, 0.0, 0.05), 7))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	for i: int in _flames.size():
		var flicker: float = 1.0 + 0.1 * sin(_time * (7.0 + i * 2.3) + i * 2.0) + 0.06 * sin(_time * 13.7 + i)
		_flames[i].scale = Vector3(2.0 - flicker, flicker, 2.0 - flicker)
