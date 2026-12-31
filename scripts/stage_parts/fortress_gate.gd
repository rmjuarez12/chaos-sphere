@tool
class_name FortressGate
extends FortressPiece
## Gatehouse in a wall of the fortress: two legs with a high storey across them, with
## room for a Portcullis inside. Solid: the only way is through the opening.
## Origin: middle of the opening, at the height of the path, which runs along Z.

## How far the stones around the opening stand out from the brick, also inside of it.
## Any closer and the two would flicker.
const TRIM: float = 0.06

@export_range(2.0, 60.0, 0.1, "suffix:m") var opening_width: float = 6.0:
	set(value):
		opening_width = value
		queue_rebuild()
@export_range(2.0, 60.0, 0.1, "suffix:m") var opening_height: float = 6.0:
	set(value):
		opening_height = value
		queue_rebuild()
@export_range(0.5, 60.0, 0.1, "suffix:m") var leg_width: float = 4.0:
	set(value):
		leg_width = value
		queue_rebuild()
## Along the path.
@export_range(0.5, 60.0, 0.1, "suffix:m") var thickness: float = 4.0:
	set(value):
		thickness = value
		queue_rebuild()
## All of it, up to the battlements.
@export_range(3.0, 100.0, 0.1, "suffix:m") var height: float = 14.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 100.0, 0.5, "suffix:m") var depth: float = 4.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	var half: float = opening_width * 0.5
	var full: float = opening_width + leg_width * 2.0
	for side: float in [-1.0, 1.0]:
		_box(Vector3(leg_width, height + depth, thickness), Vector3(side * (half + leg_width * 0.5), (height - depth) * 0.5, 0.0), BRICK)
		# The stones around the opening stand out a little.
		_box(Vector3(0.7, opening_height + depth + 0.7, thickness + 0.3), Vector3(side * (half + 0.35 - TRIM), (opening_height + 0.7 - depth) * 0.5, 0.0), STONE)
	# Both flush with the legs: the ink outline of a tiny step would flicker.
	_box(Vector3(opening_width, height - opening_height, thickness), Vector3(0.0, (height + opening_height) * 0.5, 0.0), BRICK)
	_box(Vector3(opening_width - TRIM * 2.0, 0.7 + TRIM, thickness + 0.3), Vector3(0.0, opening_height + (0.7 - TRIM) * 0.5, 0.0), STONE)
	_box(Vector3(full + 0.6, 0.7, thickness + 0.6), Vector3(0.0, height, 0.0), STONE)
	var tooth: float = minf(1.5, full / 5.0)
	var count: int = maxi(3, roundi((full / tooth + 0.9) / 2.0))
	for i: int in count:
		_box(Vector3(tooth, tooth, thickness + 0.3), Vector3(lerpf(-0.5, 0.5, float(i) / (count - 1)) * (full - tooth), height + 0.3 + tooth * 0.5, 0.0), BRICK)
