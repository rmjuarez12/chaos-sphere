class_name SerpentChase
extends Chase
## Giant serpent that chases the ball along a part of the stage (see Chase) and
## swallows it when it catches it. Its body winds along the way behind its head,
## which it carries high, but low when it's close, to stay out of the camera's view.
## The way begins on a trunk it's coiled around, and may end with a climb up
## another one (the `plunge`): there its middle runs along the way, elsewhere the
## way is the floor below it.

const RINGS: int = 72
const CORNERS: int = 14
## The head reaches this far back from the front.
const HEAD_LENGTH: float = 2.6

@export_group("Look")
## At its thickest.
@export_range(0.3, 5.0, 0.05, "suffix:m") var girth: float = 1.2
## How far it winds to either side, and how long each bend is.
@export_range(0.0, 5.0, 0.05, "suffix:m") var winding: float = 1.0
@export_range(2.0, 40.0, 0.5, "suffix:m") var winding_length: float = 11.0
## It's coiled around the trunk up to here on its way.
@export_range(0.0, 200.0, 0.5, "suffix:m") var coiled_until: float = 0.0
## How high it carries its head, far from the ball and close to it.
@export_range(0.0, 10.0, 0.1, "suffix:m") var far_head_height: float = 2.6
@export_range(0.0, 10.0, 0.1, "suffix:m") var near_head_height: float = 0.5

@export_group("Sound")
@export var hiss_sound: AudioStream = preload("res://assets/audio/serpent_hiss.wav")
@export var bite_sound: AudioStream = preload("res://assets/audio/serpent_bite.wav")

## An opening scene can make it rear up higher than usual. NAN = as usual.
var rear_height: float = NAN
## And open its mouth: 0 to 1. NAN = as usual.
var gape: float = NAN

var _mesh := ArrayMesh.new()
var _indices := PackedInt32Array()
var _uvs := PackedVector2Array()
var _head_height: float = 0.0
var _mouth: float = 0.0
var _has_hissed: bool = false

@onready var _body: MeshInstance3D = $Body
@onready var _head: Node3D = $Head
@onready var _jaw: Node3D = $Head/Jaw
@onready var _voice: AudioStreamPlayer = $Voice


func reset() -> void:
	super()
	_head_height = far_head_height
	_mouth = 0.0
	_has_hissed = false


func hiss() -> void:
	_play(hiss_sound)


func get_head_position() -> Vector3:
	return _middle(HEAD_LENGTH * 0.5)


## The jaws close over the ball where it is.
func _catch() -> void:
	ball.hold_still()
	_play(bite_sound)


func _play(sound: AudioStream) -> void:
	if sound != null:
		_voice.stream = sound
		_voice.play()


func _create_look() -> void:
	for ring: int in RINGS:
		for corner: int in CORNERS:
			var here: int = ring * (CORNERS + 1) + corner
			var behind: int = here + CORNERS + 1
			_indices.append_array([here, here + 1, behind, here + 1, behind + 1, behind])
	for ring: int in RINGS + 1:
		for corner: int in CORNERS + 1:
			_uvs.append(Vector2(float(corner) / CORNERS, _distance_of(ring)))
	_body.mesh = _mesh


func _show_look(is_shown: bool) -> void:
	_body.visible = is_shown
	_head.visible = is_shown


func _process(delta: float) -> void:
	if _is_shown:
		_move_head(delta)
	super(delta)


func _move_head(delta: float) -> void:
	var lead: float = get_lead()
	var closeness: float = 0.0 if is_inf(lead) else 1.0 - smoothstep(6.0, 15.0, lead)
	var height: float = lerpf(far_head_height, near_head_height, closeness) if is_nan(rear_height) else rear_height
	_head_height = lerpf(_head_height, height, 1.0 - exp(-5.0 * delta))
	var mouth: float = gape
	if is_nan(mouth):
		mouth = 0.12 + 0.88 * closeness
		if has_caught:
			mouth = 0.0
	_mouth = lerpf(_mouth, mouth, 1.0 - exp((-22.0 if has_caught else -7.0) * delta))
	# Once each time it gets close.
	if is_moving and closeness > 0.45 and not _has_hissed and not has_caught:
		_has_hissed = true
		hiss()
	elif closeness < 0.1:
		_has_hissed = false


func _place_look() -> void:
	var middles := PackedVector3Array()
	for ring: int in RINGS + 1:
		middles.append(_middle(_distance_of(ring)))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for ring: int in RINGS + 1:
		var ahead: Vector3 = (middles[maxi(ring - 1, 0)] - middles[mini(ring + 1, RINGS)]).normalized()
		if ahead.is_zero_approx():
			ahead = Vector3.FORWARD
		var side: Vector3 = ahead.cross(Vector3.UP).normalized()
		var up: Vector3 = side.cross(ahead)
		var thickness: float = _thickness(_distance_of(ring))
		for corner: int in CORNERS + 1:
			# From below and around, so that the belly is at both ends of UV.x.
			var turn: float = TAU * corner / CORNERS
			var out: Vector3 = side * sin(turn) - up * cos(turn)
			normals.append(out)
			points.append(middles[ring] + out * thickness)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_INDEX] = _indices
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var neck: Vector3 = _middle(HEAD_LENGTH)
	var nose: Vector3 = _middle(0.0)
	_head.global_position = _middle(HEAD_LENGTH * 0.75)
	if not nose.is_equal_approx(neck):
		_head.global_basis = Basis.looking_at(nose - neck)
	_jaw.rotation.x = -deg_to_rad(4.0 + 46.0 * _mouth)


## Of a ring behind the front. They're closer together at the neck, which bends most.
func _distance_of(ring: int) -> float:
	var share: float = float(ring) / RINGS
	return HEAD_LENGTH * 0.6 + (length - HEAD_LENGTH * 0.6) * (share * 0.65 + share * share * 0.35)


## The middle of its body, this far behind the front.
func _middle(behind: float) -> Vector3:
	var offset: float = clampf(front - behind, 0.0, _way_length)
	# 0 while it's around a trunk, 1 on the floor.
	var on_floor: float = smoothstep(coiled_until - 1.0, coiled_until + 5.0, offset) * (1.0 - smoothstep(_safe_at, _safe_at + 8.0, offset))
	var place: Vector3 = way.sample_baked(offset, true)
	var ahead: Vector3 = way.sample_baked(minf(offset + 1.0, _way_length)) - way.sample_baked(maxf(offset - 1.0, 0.0))
	var side: Vector3 = ahead.cross(Vector3.UP).normalized()
	# It winds in the same places all along, like a real one. The head goes straighter.
	var bend: float = sin(offset / winding_length * TAU) * winding * (0.35 + 0.65 * smoothstep(1.0, 9.0, behind))
	var raised: float = _head_height * (1.0 - smoothstep(HEAD_LENGTH * 0.8, 8.0, behind))
	return place + (side * bend + Vector3.UP * (maxf(_thickness(behind), 0.6) + raised)) * on_floor


func _thickness(behind: float) -> float:
	if front - behind <= 0.0 or front - behind >= _way_length:
		return 0.0
	var neck: float = lerpf(0.62, 1.0, smoothstep(2.0, 11.0, behind))
	return girth * neck * sqrt(1.0 - smoothstep(0.55, 1.0, behind / length) * 0.995)
