@tool
class_name TribeTotem
extends TribePiece
## Carved post: faces on top of each other, below a serpent or a bird.
## Looks towards +Z. Origin: middle of the foot.

## Of one face.
const FACE_HEIGHT: float = 1.5

@export_range(1, 6, 1) var faces: int = 3:
	set(value):
		faces = value
		queue_rebuild()
@export_range(0.4, 4.0, 0.1, "suffix:m") var width: float = 1.3:
	set(value):
		width = value
		queue_rebuild()
@export var has_bird: bool = false:
	set(value):
		has_bird = value
		queue_rebuild()
## Another number is another row of faces.
@export var totem_seed: int = 1:
	set(value):
		totem_seed = value
		queue_rebuild()


func _build() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = totem_seed
	_box(Vector3(width * 1.5, 0.45, width * 1.5), Vector3.UP * 0.225, WALL)
	var up: float = 0.45
	var paint: int = random.randi_range(0, 2)
	for i: int in faces:
		_add_face(up, PAINTS[(paint + i) % 3], random.randi_range(0, 2), 1.0 if i % 2 == 0 else 0.88)
		up += FACE_HEIGHT * width / 1.3
	if has_bird:
		_add_bird(up)
	else:
		_add_serpent(up)


func _add_face(up: float, paint: Material, kind: int, wide: float) -> void:
	var s: float = width / 1.3
	var half: float = width * 0.5 * wide
	_box(Vector3(half * 2.0, FACE_HEIGHT * s - 0.12, half * 2.0), Vector3(0.0, up + FACE_HEIGHT * s * 0.5, 0.0), STONE)
	# A painted band closes off each face.
	_box(Vector3(half * 2.0 + 0.16, 0.16, half * 2.0 + 0.16), Vector3(0.0, up + FACE_HEIGHT * s - 0.08, 0.0), paint)
	var front: float = half
	_box(Vector3(half * 1.8, 0.2 * s, 0.24 * s), Vector3(0.0, up + 1.14 * s, front + 0.06), paint)
	_box(Vector3(0.26, 0.5, 0.3) * s, Vector3(0.0, up + 0.8 * s, front + 0.1), STONE)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.3, 0.24, 0.1) * s, Vector3(side * half * 0.52, up + 0.92 * s, front + 0.02), EYE if kind == 0 else GOLD)
		_box(Vector3(0.13, 0.15, 0.06) * s, Vector3(side * half * 0.52, up + 0.9 * s, front + 0.07), DARK)
		if kind != 1:
			_box(Vector3(0.24, 0.62, 0.42) * s, Vector3(side * (half + 0.08), up + 0.78 * s, 0.0), paint)
	_box(Vector3(half * 1.3, 0.3 * s, 0.08), Vector3(0.0, up + 0.34 * s, front + 0.01), DARK)
	for tooth: int in 4:
		_box(Vector3(0.13, 0.15, 0.08) * s, Vector3((tooth - 1.5) * half * 0.32, up + (0.41 if kind != 2 else 0.27) * s, front + 0.05), STONE)


func _add_bird(up: float) -> void:
	var s: float = width / 1.3
	_box(Vector3(0.8, 0.95, 0.8) * s, Vector3(0.0, up + 0.45 * s, 0.0), TEAL)
	_cone_between(Vector3(0.0, up + 0.55 * s, 0.35 * s), Vector3(0.0, up + 0.4 * s, 1.15 * s), 0.26 * s, 0.03 * s, GOLD, 8)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.1, 0.2, 0.2) * s, Vector3(side * 0.4, up / s + 0.65, 0.18) * s, EYE)
		for feather: int in 3:
			_box(Vector3(1.5 - feather * 0.3, 0.26, 0.16) * s, Vector3(side * (0.95 - feather * 0.1) * s, up + (0.75 - feather * 0.27) * s, -0.1 * s - feather * 0.02),
				PAINTS[feather], Basis(Vector3.BACK, side * 0.35))


func _add_serpent(up: float) -> void:
	var s: float = width / 1.3
	_box(Vector3(0.6, 0.9, 0.6) * s, Vector3(0.0, up + 0.42 * s, -0.15 * s), STONE)
	_box(Vector3(0.95, 0.5, 1.35) * s, Vector3(0.0, up + 1.05 * s, 0.25 * s), STONE)
	_box(Vector3(0.8, 0.14, 1.0) * s, Vector3(0.0, up + 0.74 * s, 0.35 * s), FADED_RED)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.12, 0.2, 0.24) * s, Vector3(side * 0.46 * s, up + 1.12 * s, 0.45 * s), EYE)
	for feather: int in 5:
		var turn: float = (feather - 2) * 0.42
		_box(Vector3(0.24, 1.0, 0.12) * s, Vector3(sin(turn) * 0.7 * s, up + (1.25 + cos(turn) * 0.6) * s, -0.42 * s - (feather % 2) * 0.04),
			PAINTS[feather % 3], Basis(Vector3.FORWARD, turn))
