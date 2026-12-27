class_name Avalanche
extends Chase
## Avalanche that chases the ball down a part of the stage (see Chase), as snow
## that tumbles along and closes in from the edges of the screen.

const PUFF_COUNT: int = 120
## For puffs that are still above the way or already past its end.
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

@export_group("Look")
@export_range(1.0, 40.0, 0.5, "suffix:m") var width: float = 13.0
@export_range(0.5, 20.0, 0.5, "suffix:m") var height: float = 4.5

## Of each puff: how far behind the front, how far to the side, how high (all
## 0 to 1, side -1 to 1) and its size.
var _puffs: Array[Vector4] = []

@onready var _snow: MultiMeshInstance3D = $Snow
@onready var _powder: GPUParticles3D = $Powder


func _create_look() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5  # looks the same every time
	for i in PUFF_COUNT:
		# More of them, and larger ones, at the front.
		var behind: float = pow(float(i) / PUFF_COUNT, 1.5)
		_puffs.append(Vector4(behind, random.randf_range(-1.0, 1.0), random.randf(), random.randf_range(0.8, 1.5) * (1.3 - behind * 0.5)))
	_snow.multimesh = _snow.multimesh.duplicate()
	_snow.multimesh.instance_count = PUFF_COUNT


## Tumbles them along the way, over every edge and around every bend.
func _place_look() -> void:
	var time: float = Time.get_ticks_msec() * 0.001
	for i in PUFF_COUNT:
		var puff: Vector4 = _puffs[i]
		var tumble: float = time * (3.0 + puff.w) + i * 2.4
		var offset: float = front - puff.x * length + sin(tumble) * 0.8
		if offset <= 0.0 or offset >= _way_length:
			_snow.multimesh.set_instance_transform(i, HIDDEN)
			continue
		var here: Vector3 = way.sample_baked(offset)
		var ahead: Vector3 = way.sample_baked(minf(offset + 0.5, _way_length)) - way.sample_baked(maxf(offset - 0.5, 0.0))
		var side: Vector3 = ahead.cross(Vector3.UP).normalized()
		# Round on top, seen from the front.
		var top: float = height * sqrt(1.0 - puff.y * puff.y * 0.8)
		var place: Vector3 = here + side * puff.y * width * 0.5 + Vector3.UP * (puff.z * top + cos(tumble) * 0.5)
		_snow.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, tumble).scaled(Vector3.ONE * puff.w), place))
	_powder.emitting = is_moving and front < _way_length
	_powder.global_position = way.sample_baked(minf(front, _way_length)) + Vector3.UP * height * 0.4


func _show_look(is_shown: bool) -> void:
	_snow.visible = is_shown
	_powder.emitting = is_shown
