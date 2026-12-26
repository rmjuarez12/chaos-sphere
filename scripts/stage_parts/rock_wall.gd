@tool
class_name RockWall
extends StagePiece
## Wall of overgrown rock along something that can bend, like a river's gorge.
## Origin: start of the middle line it follows, at the height of its floor.

@export_range(0.5, 200.0, 0.1, "suffix:m") var length: float = 20.0:
	set(value):
		length = value
		queue_rebuild()
## Total turn over the length of the middle line: positive turns right.
@export_range(-360.0, 360.0, 1.0, "suffix:°") var turn_degrees: float = 0.0:
	set(value):
		turn_degrees = value
		queue_rebuild()
## Where its inner side is, from the middle line: positive = to the right.
@export_range(-60.0, 60.0, 0.1, "suffix:m") var offset: float = 4.0:
	set(value):
		offset = value
		queue_rebuild()
@export_range(0.1, 60.0, 0.1, "suffix:m") var thickness: float = 3.0:
	set(value):
		thickness = value
		queue_rebuild()
## Above the floor, and below it.
@export_range(0.1, 60.0, 0.1, "suffix:m") var height: float = 9.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 60.0, 0.1, "suffix:m") var depth: float = 3.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	var steps: int = maxi(1, ceili(absf(turn_degrees) / 11.25))
	var middle: float = offset + signf(offset) * thickness * 0.5
	var stretch: float = 1.0
	if steps > 1:
		# The outer side of a bend is longer than its middle line.
		var radius: float = length / deg_to_rad(turn_degrees)
		stretch = maxf(absf((radius - middle) / radius), absf((radius - middle - thickness * 0.5) / radius))
		stretch = maxf(stretch, absf((radius - middle + thickness * 0.5) / radius)) * 1.02
	for step: int in steps:
		var pose: Transform3D = BendLine.get_pose(length, turn_degrees, (step + 0.5) * length / steps)
		_add_box(Vector3(thickness, height + depth, length / steps * stretch),
			pose.translated_local(Vector3(middle, (height - depth) * 0.5, 0.0)))


func _default_material() -> Material:
	return preload("res://materials/stages/jungle_cliff.tres")
