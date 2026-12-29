@tool
class_name SmithStatue
extends ForgePiece
## Huge stone statue of a smith, leaning on his hammer, with embers for eyes.
## Looks towards +Z. Origin: middle of the plinth's foot.

@export_range(2.0, 60.0, 0.5, "suffix:m") var height: float = 14.0:
	set(value):
		height = value
		queue_rebuild()
## How far the plinth goes down below the origin.
@export_range(0.0, 40.0, 0.5, "suffix:m") var depth: float = 0.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	var s: float = height / 10.0
	# The plinth.
	_box(Vector3(5.6, 1.0 + depth / s, 4.6) * s, Vector3(0.0, 0.5 - depth / s * 0.5, 0.0) * s, BRICK)
	_box(Vector3(5.0, 0.4, 4.0) * s, Vector3(0.0, 1.2, 0.0) * s, BRONZE)
	# Boots, coat and apron.
	for side: float in [-1.0, 1.0]:
		_box(Vector3(1.25, 0.9, 1.7) * s, Vector3(side * 0.85, 1.8, 0.35) * s, DARK)
		_cone_between(Vector3(side * 0.8, 2.1, 0.0) * s, Vector3(side * 0.7, 3.6, 0.0) * s, 0.62 * s, 0.75 * s, STONE, 10)
	_cone_between(Vector3(0.0, 3.2, 0.0) * s, Vector3(0.0, 5.0, 0.0) * s, 1.75 * s, 1.5 * s, STONE, 12)
	_cone_between(Vector3(0.0, 5.0, 0.0) * s, Vector3(0.0, 6.9, 0.0) * s, 1.5 * s, 1.95 * s, STONE, 12)
	_box(Vector3(2.0, 2.7, 0.4) * s, Vector3(0.0, 3.9, 1.55) * s, DARK)
	_cone_between(Vector3(0.0, 4.8, 0.0) * s, Vector3(0.0, 5.25, 0.0) * s, 1.78 * s, 1.78 * s, BRONZE, 12)
	# Shoulders and arms, both hands on the hammer.
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * 2.0, 6.5, 0.0)
		var elbow := Vector3(side * 2.35, 4.9, 0.9)
		var hand := Vector3(side * 0.45, 4.75 + side * 0.25, 2.55)
		_ball(0.95 * s, shoulder * s, BRONZE)
		_cone_between(shoulder * s, elbow * s, 0.68 * s, 0.6 * s, STONE, 10)
		_cone_between(elbow * s, hand * s, 0.62 * s, 0.5 * s, STONE, 10)
		_ball(0.62 * s, hand * s, STONE)
	# The hammer, head down.
	_cone_between(Vector3(0.0, 1.6, 2.55) * s, Vector3(0.0, 5.9, 2.55) * s, 0.24 * s, 0.24 * s, DARK, 10)
	_box(Vector3(2.7, 1.25, 1.3) * s, Vector3(0.0, 0.9, 2.95) * s, IRON)
	# The head: a helmet with a brim, eyes and a long beard.
	_ball(1.4 * s, Vector3(0.0, 7.9, 0.2) * s, STONE)
	_cone_between(Vector3(0.0, 8.5, 0.1) * s, Vector3(0.0, 9.5, 0.0) * s, 1.5 * s, 0.95 * s, IRON, 12)
	_cone_between(Vector3(0.0, 9.5, 0.0) * s, Vector3(0.0, 10.0, 0.0) * s, 0.95 * s, 0.3 * s, IRON, 12)
	_cone_between(Vector3(0.0, 8.35, 0.1) * s, Vector3(0.0, 8.65, 0.1) * s, 1.62 * s, 1.62 * s, BRONZE, 12)
	for side: float in [-1.0, 1.0]:
		_ball(0.27 * s, Vector3(side * 0.52, 8.02, 1.4) * s, GLOW)
	_ball(0.3 * s, Vector3(0.0, 7.65, 1.62) * s, STONE)
	_cone_between(Vector3(0.0, 7.5, 0.85) * s, Vector3(0.0, 5.3, 1.9) * s, 1.2 * s, 0.12 * s, BRONZE, 9)
