@tool
class_name CampSled
extends CampPiece
## Sled packed with the expedition's things. Its front is at -Z. Origin: middle, on the ground.


func _build() -> void:
	for side: float in [-0.5, 0.5]:
		_box(Vector3(0.1, 0.12, 2.6), Vector3(side, 0.06, 0.0), DARK_WOOD)
		_cone_between(Vector3(side, 0.06, -1.28), Vector3(side, 0.6, -1.65), 0.07, 0.06, DARK_WOOD, 8)
		for z: float in [-0.9, 0.0, 0.9]:
			_box(Vector3(0.09, 0.35, 0.09), Vector3(side, 0.25, z), DARK_WOOD)
	_box(Vector3(1.25, 0.1, 2.5), Vector3(0.0, 0.45, 0.0), WOOD)
	_box(Vector3(0.95, 0.75, 0.9), Vector3(0.0, 0.87, 0.65), WOOD)
	_box(Vector3(1.02, 0.12, 0.2), Vector3(0.0, 1.0, 0.65), DARK_WOOD)
	_box(Vector3(0.75, 0.55, 0.75), Vector3(-0.1, 0.77, -0.35), RED, Basis(Vector3.UP, 0.25))
	_box(Vector3(0.9, 0.12, 0.85), Vector3(0.0, 1.3, 0.65), SNOW)
	_cone_between(Vector3(-0.5, 0.65, -0.95), Vector3(0.5, 0.65, -0.95), 0.2, 0.2, preload("res://materials/stages/camp_pine.tres"), 10)
