@tool
class_name TempleRuin
extends TribePiece
## Remains of what the people of the serpent built along their way to the temple.
## Origin: middle of the bottom. It looks towards +Z.

enum Kind { COLUMN, ARCH, WALL, ROAD }

@export var kind: Kind = Kind.COLUMN:
	set(value):
		kind = value
		queue_rebuild()
## Of the arch's opening, or the length of the wall or road.
@export_range(0.5, 60.0, 0.1, "suffix:m") var width: float = 1.8:
	set(value):
		width = value
		queue_rebuild()
## Of the arch's opening, or how far the rest goes up.
@export_range(0.2, 60.0, 0.1, "suffix:m") var height: float = 6.0:
	set(value):
		height = value
		queue_rebuild()
## How far it goes down below the origin.
@export_range(0.0, 100.0, 0.5, "suffix:m") var depth: float = 0.0:
	set(value):
		depth = value
		queue_rebuild()
@export var is_broken: bool = true:
	set(value):
		is_broken = value
		queue_rebuild()


func _build() -> void:
	match kind:
		Kind.COLUMN:
			_build_column()
		Kind.ARCH:
			_build_arch()
		Kind.WALL:
			_build_wall()
		Kind.ROAD:
			_build_road()


func _build_column() -> void:
	var half: float = width * 0.5
	_box(Vector3(width * 1.35, 0.5 + depth, width * 1.35), Vector3(0.0, (0.5 - depth) * 0.5, 0.0), WALL)
	var drums: int = maxi(1, roundi(height / 1.7))
	var drum: float = height / drums
	for i: int in drums:
		var from: float = 0.5 + i * drum
		# Each lies a bit off the one below.
		var at := Vector3(sin(i * 2.3), 0.0, cos(i * 1.7)) * half * 0.09 * i
		_cone(half * 0.94, half * 0.94, from, from + drum - 0.1, STONE, at, 12)
		_cone(half * 0.8, half * 0.8, from + drum - 0.12, from + drum + 0.02, SHADE, at, 12)
	var top := Vector3(sin(drums * 2.3), 0.0, cos(drums * 1.7)) * half * 0.09 * (drums - 1)
	if is_broken:
		_box(Vector3(width * 0.8, 0.7, width * 0.7), top + Vector3.UP * (0.6 + height), STONE, Basis(Vector3(1.0, 0.0, 0.4).normalized(), 0.35))
	else:
		_box(Vector3(width * 1.25, 0.5, width * 1.25), top + Vector3.UP * (0.77 + height), GOLD)
		_box(Vector3(width * 1.5, 0.45, width * 1.5), top + Vector3.UP * (1.24 + height), WALL)


func _build_arch() -> void:
	var post: float = 1.7
	for side: float in [-1.0, 1.0]:
		var x: float = side * (width + post) * 0.5
		_box(Vector3(post, height + depth, 1.8), Vector3(x, (height - depth) * 0.5, 0.0), WALL)
		_box(Vector3(post + 0.24, 0.35, 2.04), Vector3(x, height * 0.86, 0.0), FADED_RED)
		_box(Vector3(post * 0.6, 0.9, 0.2), Vector3(x, height * 0.6, 0.93), TEAL)
	_box(Vector3(width + post * 2.0 + 1.0, 1.3, 2.2), Vector3(0.0, height + 0.65, 0.0), WALL)
	_box(Vector3(width + post * 1.2, 0.4, 1.8), Vector3(0.0, height + 1.5, 0.0), GOLD)
	# The serpent over the middle: brow, eyes, snout and feathers.
	_box(Vector3(2.6, 1.7, 0.7), Vector3(0.0, height + 0.95, 1.2), STONE)
	_box(Vector3(1.5, 0.7, 0.6), Vector3(0.0, height + 0.5, 1.7), STONE)
	_ball(0.3, Vector3(0.0, height + 1.55, 1.5), JEWEL)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.62, 0.36, 0.2), Vector3(side * 0.75, height + 1.15, 1.52), EYE, Basis(Vector3.BACK, side * 0.25))
		_cone(0.02, 0.2, height - 0.45, height + 0.2, SNOW, Vector3(side * 0.5, 0.0, 1.8), 8)
	for feather: int in 7:
		if is_broken and feather == 5:
			continue  # it fell off long ago
		var turn: float = (feather - 3) * 0.36
		_box(Vector3(0.75, 2.6, 0.4), Vector3(sin(turn) * 1.9, height + 1.5 + cos(turn) * 1.5, 0.5 - (feather % 2) * 0.06),
			PAINTS[feather % 3], Basis(Vector3.FORWARD, turn))


func _build_wall() -> void:
	# Lower and lower blocks toward the end that has crumbled away.
	var parts: int = maxi(2, roundi(width / 2.4))
	var part: float = width / parts
	for i: int in parts:
		var tall: float = height * (1.0 - (0.55 * i / (parts - 1) + 0.1 * (i % 2) if is_broken else 0.0))
		_box(Vector3(part - 0.02, tall + depth, 1.4 + 0.06 * (i % 2)), Vector3((i + 0.5) * part - width * 0.5, (tall - depth) * 0.5, 0.0), WALL)
		if i % 2 == 0:
			_box(Vector3(part * 0.55, 0.5, 0.16), Vector3((i + 0.5) * part - width * 0.5, tall * 0.62, 0.74), PAINTS[(i / 2) % 3])


## A piece of the old road on its pillar. Origin: middle of its top.
func _build_road() -> void:
	_box(Vector3(5.0, 1.2, width), Vector3.DOWN * 0.6, WALL)
	_box(Vector3(3.6, depth, minf(width * 0.45, 5.0)), Vector3.DOWN * (1.2 + depth * 0.5), WALL)
	for side: float in [-1.0, 1.0]:
		var stones: int = maxi(1, roundi(width / 2.6))
		for i: int in stones:
			if is_broken and (i + int(side)) % 3 == 0:
				continue
			_box(Vector3(0.7, 0.8, 1.3), Vector3(side * 2.1, 0.4, ((i + 0.5) / stones - 0.5) * width), STONE)
