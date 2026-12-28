@tool
class_name CastleWall
extends CampPiece
## Wall of the ice castle with battlements. Origin: start of its middle line, at
## the height of the floor beside it. It runs toward -Z.

@export_range(1.0, 200.0, 0.1, "suffix:m") var length: float = 20.0:
	set(value):
		length = value
		queue_rebuild()
## Up to the battlements, and down below the origin.
@export_range(0.1, 40.0, 0.1, "suffix:m") var height: float = 2.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 100.0, 0.1, "suffix:m") var depth: float = 4.0:
	set(value):
		depth = value
		queue_rebuild()
@export_range(0.1, 10.0, 0.1, "suffix:m") var thickness: float = 1.6:
	set(value):
		thickness = value
		queue_rebuild()
## Height of a merlon. They are about as wide, with gaps like that in between.
@export_range(0.2, 6.0, 0.1, "suffix:m") var merlon: float = 1.4:
	set(value):
		merlon = value
		queue_rebuild()


func _build() -> void:
	_box(Vector3(thickness, height + depth, length), Vector3(0.0, (height - depth) * 0.5, -length * 0.5), _material())
	var count: int = maxi(1, roundi((length / merlon + 0.9) / 2.1))
	for i: int in count:
		var at: float = length * (i + 0.5) / count
		# Sunk in, and thinner than the wall, so that no two faces lie in one plane.
		_box(Vector3(thickness - 0.12, merlon + 0.2, merlon * 1.15), Vector3(0.0, height + merlon * 0.5 - 0.1, -at), _material())


func _default_material() -> Material:
	return preload("res://materials/stages/castle_brick.tres")
