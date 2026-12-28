@tool
class_name ForgeGate
extends ForgePiece
## Gate of the smiths' city: two towers with a beam across the way, an anvil on
## top of it and fire behind the windows. The way runs along Z.
## Origin: middle of the way, at the height of its floor.

## Free space between the towers.
@export_range(2.0, 40.0, 0.1, "suffix:m") var width: float = 10.0:
	set(value):
		width = value
		queue_rebuild()
## Free space below the beam.
@export_range(2.0, 40.0, 0.1, "suffix:m") var height: float = 7.0:
	set(value):
		height = value
		queue_rebuild()
## How far the towers go down below the floor.
@export_range(0.0, 80.0, 0.5, "suffix:m") var depth: float = 4.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	var tower: float = 4.0
	var top: float = height + 3.6
	for side: float in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 + tower * 0.5)
		_box(Vector3(tower, top + depth, tower), Vector3(x, (top - depth) * 0.5, 0.0), BRICK)
		_box(Vector3(tower + 0.8, 0.6, tower + 0.8), Vector3(x, top + 0.3, 0.0), BRONZE)
		_cone(2.9, 0.4, top + 0.6, top + 3.2, DARK, Vector3(x, 0.0, 0.0), 4)
		_ball(0.5, Vector3(x, top + 3.4, 0.0), GLOW)
		for face: float in [-1.0, 1.0]:
			_box(Vector3(1.3, 2.2, 0.3), Vector3(x, height * 0.55, face * tower * 0.5), GLOW)
			_box(Vector3(1.9, 0.4, 0.6), Vector3(x, height * 0.55 + 1.3, face * tower * 0.5), BRONZE)
			_box(Vector3(1.9, 0.4, 0.6), Vector3(x, height * 0.55 - 1.3, face * tower * 0.5), BRONZE)
	_box(Vector3(width + 0.2, 2.2, 3.0), Vector3(0.0, height + 1.1, 0.0), BRICK)
	_box(Vector3(width + 0.2, 0.4, 3.5), Vector3(0.0, height + 2.4, 0.0), BRONZE)
	# The anvil on top.
	var up: float = height + 2.6
	_box(Vector3(2.6, 0.7, 1.7), Vector3(0.0, up + 0.35, 0.0), IRON)
	_box(Vector3(1.3, 1.0, 1.0), Vector3(0.0, up + 1.2, 0.0), IRON)
	_box(Vector3(3.2, 0.9, 1.5), Vector3(0.0, up + 2.15, 0.0), IRON)
	_cone_between(Vector3(1.6, up + 2.2, 0.0), Vector3(3.3, up + 2.4, 0.0), 0.55, 0.06, IRON, 10)
