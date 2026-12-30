@tool
class_name Portcullis
extends PlateDriven
## Iron gate of the fortress, which a PressurePlate lifts for a while. It never comes
## down on the ball. Put it in a gateway with room for it above (see FortressGate).
## Not to be confused with SectionGate, which opens once all coins are collected.

const IRON: Material = preload("res://materials/stages/fortress_iron.tres")
const GOLD: Material = preload("res://materials/stages/fortress_gold.tres")
const BAR: float = 0.2

@export_range(1.0, 40.0, 0.1, "suffix:m") var height: float = 6.0:
	set(value):
		height = value
		queue_rebuild()

var _below: Area3D


func _pose_at(share: float) -> Transform3D:
	return _rest * Transform3D(Basis.IDENTITY, Vector3.UP * height * 0.97 * smoothstep(0.0, 1.0, share))


func _is_blocked() -> bool:
	return _has_ball(_below)


func _build() -> void:
	_add_solid(Vector3(width, height, 0.4), Vector3.UP * height * 0.5)
	var count: int = maxi(2, roundi(width / 0.95))
	for i: int in count:
		var x: float = lerpf(-0.5, 0.5, (i + 0.5) / count) * width
		_add_mesh(Vector3(BAR, height - 0.35, BAR), Vector3(x, height * 0.5 + 0.17, 0.0), IRON)
		var tip := CylinderMesh.new()
		tip.top_radius = BAR * 0.7
		tip.bottom_radius = 0.0
		tip.height = 0.34
		tip.radial_segments = 4
		tip.rings = 0
		tip.material = GOLD
		var point := MeshInstance3D.new()
		point.mesh = tip
		point.position = Vector3(x, 0.18, 0.0)
		_add_generated(point)
	var rows: int = maxi(2, roundi(height / 1.3))
	for i: int in rows:
		_add_mesh(Vector3(width, BAR * 1.2, BAR * 1.5), Vector3(0.0, lerpf(0.75, height - 0.2, float(i) / (rows - 1)), 0.0), IRON)
	_below = _create_area(Vector3(width, 2.4, 2.4))
	_add_fixed(_below, Transform3D(Basis.IDENTITY, Vector3.UP * 1.2))
