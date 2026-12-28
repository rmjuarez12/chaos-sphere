@tool
class_name MineLadder
extends ForgePiece
## Old ladder on a wall in front of it, towards -Z, that has broken in two: short
## stumps below, a crooked rest that hangs from the edge above, and nothing in
## between, so nobody takes it for a way up.
## Origin: its foot, on the floor.

@export_range(1.0, 40.0, 0.1, "suffix:m") var height: float = 6.0:
	set(value):
		height = value
		queue_rebuild()
## How far its top is ahead of its foot.
@export_range(0.0, 10.0, 0.1, "suffix:m") var lean: float = 1.0:
	set(value):
		lean = value
		queue_rebuild()


func _build() -> void:
	var up := Vector3(0.0, height, -lean)
	# What still stands below.
	_rail(Vector3.LEFT * 0.5 - up * 0.02, Vector3.LEFT * 0.62 + up * 0.2)
	_rail(Vector3.RIGHT * 0.5 - up * 0.02, Vector3.RIGHT * 0.5 + up * 0.11)
	_rung(up * 0.08 + Vector3.LEFT * 0.52, up * 0.06 + Vector3.RIGHT * 0.52)
	# What still hangs above, tilted to one side.
	var top: Vector3 = up * 1.05
	var down: Vector3 = (-up.normalized()).rotated(Vector3.BACK, 0.2)
	var across: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK, 0.2) * 0.5
	var left: float = minf(height * 0.36, 2.6)
	_rail(top - across, top - across + down * left)
	_rail(top + across, top + across + down * left * 0.66)
	_rung(top - across + down * 0.45, top + across + down * 0.45)
	_rung(top - across + down * 1.05, top + across + down * 1.05)
	# One end of this rung has come loose.
	_rung(top - across + down * left * 0.8, top - across * 0.3 + down * (left * 0.8 + 0.75))
	# What fell down.
	_rail(Vector3(-1.1, 0.09, 0.75), Vector3(0.7, 0.09, 1.0))
	_rung(Vector3(0.2, 0.07, 0.45), Vector3(1.15, 0.07, 0.7))


func _rail(from: Vector3, to: Vector3) -> void:
	_cone_between(from, to, 0.1, 0.1, WOOD, 6)
	# The splintered end.
	_cone_between(to, to + (to - from).normalized() * 0.28, 0.1, 0.0, DARK_WOOD, 5)


func _rung(from: Vector3, to: Vector3) -> void:
	_cone_between(from, to, 0.07, 0.07, DARK_WOOD, 6)
