@tool
class_name LogCabin
extends CampPiece
## Log cabin with light in its windows, snow on the roof and a chimney.
## Origin: middle of its floor. The door is on the +Z side, or with
## door_on_side under the eaves, on the +X side.

@export var size := Vector3(6.0, 2.8, 5.0):
	set(value):
		size = value
		queue_rebuild()
@export_range(0.5, 12.0, 0.1, "suffix:m") var roof_height: float = 2.2:
	set(value):
		roof_height = value
		queue_rebuild()
@export var door_on_side: bool = false:
	set(value):
		door_on_side = value
		queue_rebuild()
## Rows of windows, one above the other.
@export_range(1, 3, 1) var storeys: int = 1:
	set(value):
		storeys = value
		queue_rebuild()

const WINDOW: Material = preload("res://materials/stages/camp_window.tres")
const DOOR: Material = preload("res://materials/stages/camp_door.tres")
## Barely out of the wall, so that the ink outline doesn't catch their edges.
const OPENING_DEPTH: float = 0.004


func _build() -> void:
	# Down into the snow, and a bit wider than the corner posts.
	_box(Vector3(size.x + 0.56, 1.4, size.z + 0.56), Vector3.DOWN * 0.55, ROCK)
	_box(size, Vector3.UP * size.y * 0.5, _material())
	_gable(size.x, roof_height, size.z, size.y, _material())
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			_box(Vector3(0.4, size.y, 0.4), Vector3(size.x * x, size.y * 0.5, size.z * z), DARK_WOOD)
	_roof_slabs(size.x, roof_height, size.z + 1.0, size.y, 0.2, 0.7, DARK_WOOD)
	_roof_slabs(size.x, roof_height + 0.2, size.z + 1.2, size.y, 0.35, 0.8, SNOW)
	var chimney: float = size.y + roof_height + 0.7
	_box(Vector3(0.8, chimney - size.y, 0.8), Vector3(size.x * 0.24, (chimney + size.y) * 0.5, -size.z * 0.2), ROCK)
	_box(Vector3(1.05, 0.25, 1.05), Vector3(size.x * 0.24, chimney, -size.z * 0.2), SNOW)
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var wide: float = size.x if side % 2 == 0 else size.z
		var out: float = (size.z if side % 2 == 0 else size.x) * 0.5
		var has_door: bool = side == (1 if door_on_side else 0)
		if has_door:
			_box(Vector3(1.5, 2.2, OPENING_DEPTH), turn * Vector3(0.0, 1.1, out), DOOR, turn)
		var storey: float = size.y / storeys
		var count: int = maxi(1, int(wide / 3.0))
		for row: int in storeys:
			for i: int in count:
				var along: float = wide * ((i + 0.5) / count - 0.5)
				if not (has_door and row == 0 and absf(along) < 1.4):
					_window(turn, Vector3(along, storey * (row + 0.55), out))
	if roof_height > 1.6:
		_window(Basis.IDENTITY, Vector3(0.0, size.y + roof_height * 0.35, size.z * 0.5))


func _window(turn: Basis, at: Vector3) -> void:
	_box(Vector3(1.2, 1.1, OPENING_DEPTH), turn * at, WINDOW, turn)
	_box(Vector3(1.3, 0.14, 0.4), turn * (at + Vector3.DOWN * 0.58), SNOW, turn)


func _default_material() -> Material:
	return preload("res://materials/stages/camp_logs.tres")
