@tool
class_name WardenStatue
extends FortressPiece
## Statue of the Warden, who made the Chaos Sphere: a giant suit of armor that leans on
## its sword, with violet light behind the visor.
## Looks toward +Z. Origin: middle of the plinth's top, which goes down by `depth`.

@export_range(2.0, 60.0, 0.5, "suffix:m") var height: float = 9.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 80.0, 0.5, "suffix:m") var depth: float = 1.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	# Made for a height of 10.
	var s: float = height / 10.0
	if depth > 0.0:
		_box(Vector3(5.0 * s, depth, 4.6 * s), Vector3(0.0, -depth * 0.5, 0.3 * s), BRICK)
	_box(Vector3(5.6, 0.5, 5.2) * s, Vector3(0.0, 0.25, 0.3) * s, STONE)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(1.2, 0.6, 1.9) * s, Vector3(side * 0.95, 0.8, 0.4) * s, IRON)
		_cone_between(Vector3(side * 0.95, 0.9, 0.0) * s, Vector3(side * 0.8, 2.6, 0.1) * s, 0.55 * s, 0.7 * s, STEEL, 8)
		_ball(0.62 * s, Vector3(side * 0.82, 2.6, 0.35) * s, GOLD)
		_cone_between(Vector3(side * 0.82, 2.6, 0.0) * s, Vector3(side * 0.65, 4.3, 0.0) * s, 0.68 * s, 0.8 * s, STEEL, 8)
	# Skirt, breastplate and collar.
	_cone_between(Vector3(0.0, 3.5, 0.0) * s, Vector3(0.0, 4.9, 0.0) * s, 1.85 * s, 1.2 * s, IRON, 8)
	_cone_between(Vector3(0.0, 4.8, 0.0) * s, Vector3(0.0, 7.0, 0.0) * s, 1.15 * s, 1.95 * s, STEEL, 8)
	_cone_between(Vector3(0.0, 4.72, 0.0) * s, Vector3(0.0, 5.05, 0.0) * s, 1.3 * s, 1.3 * s, GOLD, 8)
	_cone_between(Vector3(0.0, 7.0, 0.0) * s, Vector3(0.0, 7.5, 0.0) * s, 1.95 * s, 0.75 * s, GOLD, 8)
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * 2.15, 6.8, 0.0)
		var elbow := Vector3(side * 2.3, 5.2, 0.9)
		var hand := Vector3(side * 0.35, 5.15 + side * 0.2, 2.2)
		_ball(1.05 * s, shoulder * s, STEEL)
		_cone_between((shoulder + Vector3(side * 0.4, 0.3, 0.0)) * s, (shoulder + Vector3(side * 1.0, 1.7, 0.0)) * s, 0.4 * s, 0.02 * s, GOLD, 6)
		_cone_between(shoulder * s, elbow * s, 0.6 * s, 0.5 * s, IRON, 8)
		_cone_between(elbow * s, hand * s, 0.62 * s, 0.46 * s, STEEL, 8)
		_ball(0.52 * s, hand * s, IRON)
	# The sword, point down.
	_box(Vector3(0.75, 4.1, 0.2) * s, Vector3(0.0, 2.55, 2.2) * s, STEEL)
	_box(Vector3(2.5, 0.32, 0.42) * s, Vector3(0.0, 4.7, 2.2) * s, GOLD)
	_cone_between(Vector3(0.0, 4.7, 2.2) * s, Vector3(0.0, 6.0, 2.2) * s, 0.17 * s, 0.17 * s, IRON, 8)
	_ball(0.34 * s, Vector3(0.0, 6.1, 2.2) * s, GLOW)
	# The helmet, with a slit and a crown.
	_cone_between(Vector3(0.0, 7.3, 0.1) * s, Vector3(0.0, 8.9, 0.1) * s, 0.85 * s, 1.0 * s, STEEL, 10)
	_cone_between(Vector3(0.0, 8.9, 0.1) * s, Vector3(0.0, 9.5, 0.1) * s, 1.0 * s, 0.3 * s, STEEL, 10)
	_box(Vector3(1.25, 0.24, 0.3) * s, Vector3(0.0, 8.35, 0.96) * s, GLOW)
	_box(Vector3(0.22, 1.5, 0.3) * s, Vector3(0.0, 8.05, 0.99) * s, GOLD)
	for i: int in 6:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0)
		_cone_between((Vector3(0.0, 8.85, 0.1) + out * 0.95) * s, (Vector3(0.0, 9.95, 0.1) + out * 1.2) * s, 0.24 * s, 0.02 * s, GOLD, 5)
