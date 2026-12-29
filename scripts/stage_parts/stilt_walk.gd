@tool
class_name StiltWalk
extends TribePiece
## Deck or bridge of planks on stilts, in the river village.
## Origin: middle of the start edge, on top. It runs toward -Z.

const PLANKS: Material = preload("res://materials/stages/tribe_planks.tres")
const POST: Material = preload("res://materials/stages/tribe_wood.tres")
const THICKNESS: float = 0.35

@export_range(0.5, 100.0, 0.1, "suffix:m") var length: float = 8.0:
	set(value):
		length = value
		queue_rebuild()
@export_range(0.5, 30.0, 0.1, "suffix:m") var width: float = 3.0:
	set(value):
		width = value
		queue_rebuild()
## Pairs of stilts. 0 = none, for a bridge that hangs between two banks.
@export_range(0, 20, 1) var stilts: int = 2:
	set(value):
		stilts = value
		queue_rebuild()
@export_range(0.5, 100.0, 0.5, "suffix:m") var depth: float = 30.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	_box(Vector3(width, THICKNESS, length), Vector3(0.0, -THICKNESS * 0.5, -length * 0.5), PLANKS)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 - 0.3)
		_box(Vector3(0.28, 0.34, length - 0.1), Vector3(x, -THICKNESS - 0.16, -length * 0.5), POST)
		for i: int in stilts:
			var z: float = -length * 0.5 if stilts == 1 else lerpf(-0.5, 0.5 - length, float(i) / (stilts - 1))
			_cone(0.2, 0.2, -depth, -THICKNESS - 0.3, POST, Vector3(x, 0.0, z), 8)
