@tool
class_name Bastion
extends FortressPiece
## Round tower of the fortress with a flat top, for a cannon or something to find.
## Solid. Origin: middle of the top, which its battlements stand around.

const SIDES: int = 24

@export_range(1.0, 30.0, 0.1, "suffix:m") var radius: float = 4.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(1.0, 120.0, 0.5, "suffix:m") var depth: float = 30.0:
	set(value):
		depth = value
		queue_rebuild()
## Of the wall around the top, without its teeth. 0 = no wall.
@export_range(0.0, 5.0, 0.1, "suffix:m") var wall_height: float = 0.8:
	set(value):
		wall_height = value
		queue_rebuild()


func _build() -> void:
	_drum(radius, radius, -depth, -radius * 0.45)
	_drum(radius, radius * 1.18, -radius * 0.45, -radius * 0.2)
	_drum(radius * 1.18, radius * 1.18, -radius * 0.2, 0.0)
	if wall_height <= 0.0:
		return
	var out: float = radius * 1.18 - 0.3
	var width: float = TAU * out / SIDES
	for i: int in SIDES:
		var turn := Basis(Vector3.UP, TAU * i / SIDES)
		var tooth: float = 0.9 if i % 2 == 0 else 0.0
		var tall: float = wall_height + tooth
		_box(Vector3(width * 1.06, tall + 0.1, 0.6 if i % 2 == 0 else 0.5), turn * Vector3(0.0, tall * 0.5 - 0.05, out), BRICK, turn)


func _drum(bottom: float, top: float, from: float, to: float) -> void:
	var drum: MeshInstance3D = _cone(bottom, top, from, to, BRICK, Vector3.ZERO, SIDES)
	drum.set_instance_shader_parameter(&"round_radius", maxf(bottom, top))
