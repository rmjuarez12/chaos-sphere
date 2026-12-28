@tool
class_name MineTower
extends ForgePiece
## Tower over a mine's shaft, with the wheel that winds the lift up and down.
## Origin: middle, on the ground.

@export_range(4.0, 60.0, 0.1, "suffix:m") var height: float = 14.0:
	set(value):
		height = value
		queue_rebuild()


func _build() -> void:
	var foot: float = height * 0.24
	var top: float = height * 0.09
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_cone_between(Vector3(x * foot, -0.3, z * foot), Vector3(x * top, height, z * top), 0.32, 0.24, WOOD, 6)
	for level: int in 3:
		var low: float = height * (0.06 + 0.3 * level)
		var high: float = low + height * 0.28
		for turn: int in 4:
			var facing := Basis(Vector3.UP, TAU * turn / 4.0)
			var a: float = lerpf(foot, top, low / height)
			var b: float = lerpf(foot, top, high / height)
			_cone_between(facing * Vector3(-a, low, a), facing * Vector3(b, high, b), 0.13, 0.13, DARK_WOOD, 6)
			_cone_between(facing * Vector3(-b, high, b), facing * Vector3(b, high, b), 0.15, 0.15, DARK_WOOD, 6)
	_box(Vector3(top * 2.0 + 1.6, 0.4, top * 2.0 + 1.6), Vector3.UP * height, IRON)
	# The wheel, and the rope over it that goes down into the shaft.
	var radius: float = height * 0.15
	var hub: Vector3 = Vector3.UP * (height + radius + 0.7)
	for side: float in [-1.0, 1.0]:
		_cone_between(Vector3(side * 0.55, height, 0.9), hub + Vector3.RIGHT * side * 0.55, 0.14, 0.14, DARK_WOOD, 6)
		_cone_between(Vector3(side * 0.55, height, -0.9), hub + Vector3.RIGHT * side * 0.55, 0.14, 0.14, DARK_WOOD, 6)
	_cone_between(hub + Vector3.LEFT * 0.75, hub + Vector3.RIGHT * 0.75, 0.2, 0.2, IRON, 10)
	var spokes: int = 12
	for i: int in spokes:
		var here: Vector3 = Vector3.UP.rotated(Vector3.RIGHT, TAU * i / spokes) * radius
		var next: Vector3 = Vector3.UP.rotated(Vector3.RIGHT, TAU * (i + 1) / spokes) * radius
		_cone_between(hub + here, hub + next, 0.17, 0.17, BRONZE, 8)
		if i % 2 == 0:
			_cone_between(hub, hub + here, 0.09, 0.09, IRON, 6)
	var rope: Vector3 = hub + Vector3.FORWARD * radius
	_cone_between(Vector3(0.0, 0.5, rope.z), rope, 0.07, 0.07, IRON, 6)
	# The rim around the shaft.
	_cone(1.9 + radius, 1.7 + radius, -0.3, 0.7, BRICK, Vector3.ZERO, 12)
	_cone(1.3 + radius, 1.3 + radius, 0.68, 0.74, DARK, Vector3.ZERO, 12)
