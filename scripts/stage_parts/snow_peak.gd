@tool
class_name SnowPeak
extends CampPiece
## Steep mountain with snow on top. Solid: nobody flies through it.
## Origin: middle of its foot. The rock goes on below and ends in a point.

@export_range(2.0, 100.0, 0.5, "suffix:m") var height: float = 18.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(1.0, 60.0, 0.5, "suffix:m") var radius: float = 8.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(1.0, 80.0, 0.5, "suffix:m") var depth: float = 12.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	_peak(Vector3.ZERO, 1.0)
	_peak(Vector3(radius * 0.55, 0.0, radius * 0.25), 0.62)
	_peak(Vector3(-radius * 0.5, 0.0, radius * 0.3), 0.5)
	_cone(0.0, radius, -depth, 0.0, ROCK, Vector3.ZERO, 7)


func _peak(at: Vector3, share: float) -> void:
	var tall: float = height * share
	var wide: float = radius * lerpf(share, 1.0, 0.15)
	_no_shadow(_cone(wide, 0.0, 0.0, tall, _material(), at, 7))


## No shadow: it's so tall that half of the stage would lie in the dark.
func _no_shadow(part: MeshInstance3D) -> void:
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _default_material() -> Material:
	return preload("res://materials/stages/snow_peak.tres")
