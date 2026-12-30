@tool
class_name FishRack
extends TribePiece
## Two poles with a line of fish hung up to dry. Origin: middle, on the floor. The
## line runs along local X.

const POST: Material = preload("res://materials/stages/tribe_wood.tres")
const FISH: Material = preload("res://materials/stages/tribe_fish.tres")

@export_range(0.5, 20.0, 0.1, "suffix:m") var length: float = 3.0:
	set(value):
		length = value
		queue_rebuild()
@export_range(0.5, 10.0, 0.1, "suffix:m") var height: float = 2.2:
	set(value):
		height = value
		queue_rebuild()


func _build() -> void:
	for side: float in [-1.0, 1.0]:
		for lean: float in [-1.0, 1.0]:
			_cone_between(Vector3(side * length * 0.5, 0.0, lean * 0.55), Vector3(side * length * 0.5, height + 0.25, -lean * 0.12), 0.09, 0.07, POST, 6)
	_cone_between(Vector3(-length * 0.5 - 0.3, height, 0.0), Vector3(length * 0.5 + 0.3, height, 0.0), 0.07, 0.07, POST, 6)
	var count: int = maxi(1, roundi(length / 0.6))
	for i: int in count:
		var x: float = ((i + 0.5) / count - 0.5) * (length - 0.4)
		var from: float = height - 0.12
		_cone_between(Vector3(x, from, 0.0), Vector3(x, from - 0.24, 0.0), 0.2, 0.05, FISH if i % 3 != 1 else FADED_RED, 6)
		_cone_between(Vector3(x, from - 0.22, 0.0), Vector3(x, from - 0.62, 0.0), 0.06, 0.17, FISH if i % 3 != 1 else FADED_RED, 6)
		_cone_between(Vector3(x, from - 0.62, 0.0), Vector3(x, from - 0.9, 0.0), 0.17, 0.03, FISH if i % 3 != 1 else FADED_RED, 6)
