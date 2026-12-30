@tool
class_name TowerShell
extends FortressPiece
## Wall of a great round tower, seen from the inside: brick with ribs, ledges and high
## windows. It isn't finished: its top is jagged. It casts no shadow, or it would be dark
## in there. Origin: middle of the tower. Side 0 is toward -Z, and it goes to the left.

## From the middle to the inside of the wall.
@export_range(5.0, 100.0, 0.5, "suffix:m") var radius: float = 32.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(6, 48, 1) var sides: int = 24:
	set(value):
		sides = value
		queue_rebuild()
@export_range(5.0, 200.0, 0.5, "suffix:m") var height: float = 50.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 100.0, 0.5, "suffix:m") var depth: float = 30.0:
	set(value):
		depth = value
		queue_rebuild()
@export_range(0.5, 10.0, 0.1, "suffix:m") var thickness: float = 2.4:
	set(value):
		thickness = value
		queue_rebuild()
## How much lower the lowest side ends.
@export_range(0.0, 60.0, 0.5, "suffix:m") var ruin: float = 14.0:
	set(value):
		ruin = value
		queue_rebuild()
## Holes: side, from which height, how tall. For a gate to be put in.
@export var holes: PackedVector3Array = []:
	set(value):
		holes = value
		queue_rebuild()
## From one row of windows to the next. 0 = none.
@export_range(0.0, 60.0, 0.5, "suffix:m") var window_spacing: float = 13.0:
	set(value):
		window_spacing = value
		queue_rebuild()


## How wide each side is, on the inside.
func get_side_width() -> float:
	return 2.0 * radius * tan(PI / sides)


func _build() -> void:
	var wide: float = 2.0 * (radius + thickness) * tan(PI / sides)
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for i: int in sides:
		var turn := Basis(Vector3.UP, TAU * i / sides)
		var out: Vector3 = turn * Vector3.FORWARD
		var top: float = height - ruin * random.randf()
		var from: float = -depth
		var here: Array[Vector3] = []
		for hole: Vector3 in holes:
			if int(hole.x) == i:
				here.append(hole)
		here.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
		for hole: Vector3 in here:
			_wall(turn, out, wide, from, hole.y)
			from = hole.y + hole.z
		_wall(turn, out, wide, from, top)
		var tooth: float = wide * 0.24
		for side: float in [-1.0, 1.0]:
			_wall_box(Vector3(tooth, tooth, thickness - 0.2), turn, out * (radius + thickness * 0.5) + turn.x * side * wide * 0.27 + Vector3.UP * (top + tooth * 0.4), BRICK)
		# A rib in every other corner.
		if i % 2 == 0:
			var corner := Basis(Vector3.UP, TAU * (i + 0.5) / sides)
			_wall_box(Vector3(1.3, top - 1.0 + depth, 1.2), corner, corner * Vector3.FORWARD * (radius / cos(PI / sides)) + Vector3.UP * (top - 1.0 - depth) * 0.5, STONE)
		elif window_spacing > 0.0:
			var at: float = window_spacing * 0.6 + (window_spacing * 0.5 if i % 4 == 1 else 0.0)
			while at + 5.0 < top:
				var is_free: bool = true
				for hole: Vector3 in here:
					is_free = is_free and (at + 5.0 < hole.y or at - 5.0 > hole.y + hole.z)
				if is_free:
					_wall_box(Vector3(3.2, 7.5, 0.3), turn, out * (radius + 0.02) + Vector3.UP * at, preload("res://materials/stages/fortress_window.tres"))
				at += window_spacing


func _wall(turn: Basis, out: Vector3, wide: float, from: float, to: float) -> void:
	_wall_box(Vector3(wide, to - from, thickness), turn, out * (radius + thickness * 0.5) + Vector3.UP * (from + to) * 0.5, BRICK)


func _wall_box(size: Vector3, turn: Basis, at: Vector3, material: Material) -> void:
	_box(size, at, material, turn).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
