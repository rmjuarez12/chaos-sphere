@tool
class_name WardenThrone
extends FortressPiece
## Throne for a giant of 10 m: black stone and old gold, with a broken Chaos Sphere
## above its back. Faces +Z. Origin: middle of the seat's front edge, on the floor.

const SEAT: float = 2.2


func _build() -> void:
	_box(Vector3(5.2, SEAT, 3.4), Vector3(0.0, SEAT * 0.5, -1.7), STONE)
	_box(Vector3(5.4, 0.3, 0.5), Vector3(0.0, SEAT - 0.4, -0.05), GOLD)
	_box(Vector3(6.6, 11.0, 1.4), Vector3(0.0, 5.5, -4.1), BRICK)
	_box(Vector3(4.2, 6.0, 0.4), Vector3(0.0, 7.2, -3.3), IRON)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(1.2, 1.5, 3.8), Vector3(side * 3.2, SEAT + 0.6, -1.5), STONE)
		_box(Vector3(1.2, SEAT - 0.15, 3.8), Vector3(side * 3.2, (SEAT - 0.15) * 0.5, -1.5), BRICK)
		_ball(0.75, Vector3(side * 3.2, SEAT + 1.5, 0.3), GOLD)
		_box(Vector3(1.0, 13.0, 1.8), Vector3(side * 3.6, 6.5, -4.1), STONE)
		_cone_between(Vector3(side * 3.6, 13.0, -4.1), Vector3(side * 3.6, 16.0, -4.1), 0.8, 0.03, GOLD, 6)
	# The sphere in its ring, with the crack that every world has left.
	_cone_between(Vector3(0.0, 11.0, -4.1), Vector3(0.0, 12.2, -4.1), 1.4, 0.7, GOLD, 8)
	_ball(2.0, Vector3(0.0, 13.7, -4.1), IRON)
	for i: int in 5:
		var turn: Basis = Basis(Vector3.BACK, TAU * i / 5.0 + 0.3)
		_box(Vector3(0.22, 1.5, 0.3), Vector3(0.0, 13.7, -2.35) + turn * Vector3(0.0, 0.75, 0.0) + Vector3.FORWARD * 0.28, GLOW, turn * Basis(Vector3.RIGHT, -0.4))
