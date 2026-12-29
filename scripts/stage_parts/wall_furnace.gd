@tool
class_name WallFurnace
extends ForgePiece
## Furnace built into a wall: a brick arch with fire behind it. When it isn't lit,
## the arch is open, for a way through a hole of the same size in the wall.
## Faces +Z. Origin: middle of the opening's foot, on the wall.

## Of the opening.
@export_range(1.0, 20.0, 0.1, "suffix:m") var width: float = 3.6:
	set(value):
		width = value
		queue_rebuild()
@export_range(1.0, 20.0, 0.1, "suffix:m") var height: float = 4.0:
	set(value):
		height = value
		queue_rebuild()
@export var is_lit: bool = true:
	set(value):
		is_lit = value
		queue_rebuild()


func _build() -> void:
	var radius: float = width * 0.5
	var spring: float = height - radius
	var rim: float = radius * 0.5
	for side: float in [-1.0, 1.0]:
		_box(Vector3(rim, spring, 0.6), Vector3(side * (radius + rim * 0.5), spring * 0.5, 0.29), BRICK)
		_box(Vector3(rim + 0.24, 0.3, 0.8), Vector3(side * (radius + rim * 0.5), spring, 0.38), BRONZE)
	var stones: int = 7
	for i: int in stones:
		var angle: float = PI * (i + 0.5) / stones
		var out := Vector3(cos(angle), sin(angle), 0.0)
		var is_keystone: bool = i == stones / 2
		var stone := Vector3(rim * (1.25 if is_keystone else 1.0), 2.0 * (radius + rim) * tan(PI * 0.5 / stones) - 0.04, 0.8 if is_keystone else 0.6)
		_box(stone, Vector3(0.0, spring, stone.z * 0.5 - (0.03 if is_keystone else 0.01)) + out * (radius + stone.x * 0.5), BRONZE if is_keystone else BRICK, Basis(Vector3.BACK, angle))
	if not is_lit:
		return
	_box(Vector3(width, spring, 0.12), Vector3(0.0, spring * 0.5, 0.05), GLOW)
	_cone_between(Vector3(0.0, spring, 0.0), Vector3(0.0, spring, 0.11), radius, radius, GLOW, 24)
	for i: int in 4:
		var x: float = width * (i - 1.5) * 0.24
		var top: float = spring + sqrt(radius * radius - x * x)
		_box(Vector3(0.16, top, 0.16), Vector3(x, top * 0.5, 0.24), IRON)
	_box(Vector3(width, 0.22, 0.24), Vector3(0.0, spring * 0.7, 0.27), IRON)
