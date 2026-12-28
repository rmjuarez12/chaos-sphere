@tool
class_name GlowCrystals
extends ForgePiece
## Cluster of big crystals that glow, for a cave. Lean it to let them grow out of
## a wall. Origin: middle of its foot.

const COLORS: Array[Material] = [
	preload("res://materials/stages/crystal_pink.tres"),
	preload("res://materials/stages/crystal_violet.tres"),
	preload("res://materials/stages/crystal_mint.tres")]

@export_range(0.5, 30.0, 0.1, "suffix:m") var height: float = 3.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(1, 16, 1) var count: int = 6:
	set(value):
		count = value
		queue_rebuild()
## Which colour the biggest one has.
@export_range(0, 2, 1) var first_color: int = 0:
	set(value):
		first_color = value
		queue_rebuild()


func _build() -> void:
	for i: int in count:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i * 0.382)
		var tall: float = height * (1.0 if i == 0 else 0.78 - 0.4 * i / count)
		var lean: Vector3 = (Vector3.UP + out * (0.0 if i == 0 else 0.55 + 0.12 * (i % 3))).normalized()
		var foot: Vector3 = out * (0.0 if i == 0 else height * 0.13) + Vector3.DOWN * height * 0.12
		var wide: float = tall * 0.12
		var color: Material = COLORS[(first_color + (0 if i % 3 != 2 else 1)) % COLORS.size()]
		_cone_between(foot, foot + lean * tall * 0.78, wide * 0.75, wide, color, 6)
		_cone_between(foot + lean * tall * 0.78, foot + lean * tall, wide, 0.0, color, 6)
