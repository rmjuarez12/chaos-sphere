@tool
class_name SluiceGate
extends ForgePiece
## Iron plate that held back the lava, pulled up over an opening in a wall, with
## the wheel that moves it. It is on the +Z side of the wall.
## Origin: middle of the plate's lower edge, on the wall.

@export_range(1.0, 40.0, 0.1, "suffix:m") var width: float = 8.0:
	set(value):
		width = value
		queue_rebuild()
@export_range(0.5, 20.0, 0.1, "suffix:m") var height: float = 3.4:
	set(value):
		height = value
		queue_rebuild()


func _build() -> void:
	_box(Vector3(width, height, 0.4), Vector3(0.0, height * 0.5, 0.2), IRON)
	for up: float in [0.12, 0.88]:
		_box(Vector3(width + 0.1, 0.36, 0.56), Vector3(0.0, height * up, 0.27), BRONZE)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.7, height * 2.0, 0.8), Vector3(side * (width * 0.5 + 0.3), height, 0.38), DARK)
		_box(Vector3(0.3, height, 0.3), Vector3(side * width * 0.25, height * 1.5, 0.3), IRON)
	_box(Vector3(width + 2.0, 0.6, 1.0), Vector3(0.0, height * 2.0, 0.44), DARK)
	for i: int in 5:
		_ball(0.17, Vector3((i - 2) * width * 0.2, height * 0.5, 0.4), BRONZE)
	# The wheel, in the middle of the plate's frame.
	var hub := Vector3(0.0, height * 1.5, 0.55)
	var rim: float = height * 0.36
	_cone_between(Vector3(hub.x, hub.y, -0.1), hub + Vector3.BACK * 0.25, 0.22, 0.22, IRON, 10)
	for i: int in 8:
		var here: Vector3 = Vector3.UP.rotated(Vector3.BACK, TAU * i / 8.0) * rim
		var next: Vector3 = Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / 8.0) * rim
		_cone_between(hub + here, hub + next, 0.13, 0.13, BRONZE, 6)
		if i % 2 == 0:
			_cone_between(hub, hub + here, 0.09, 0.09, IRON, 6)
