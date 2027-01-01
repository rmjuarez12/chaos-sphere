class_name Avalanche
extends Chase
## Avalanche that chases the ball down a part of the stage (see Chase): a breaking wave of
## snow (see SnowWake) with lumps that roll down its front, clouds of powder towering over
## it, and blocks and trees it has torn off. Some blocks leap past the ball, outside of the
## rails, so that it can be seen coming without looking back. It closes in from the edges of
## the screen, too.

## Blocks never fly this close to the camera: they would hide the ball.
const CAMERA_ROOM: float = 6.5
## For those that aren't there at the moment.
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

@export_group("Look")
@export_range(1.0, 40.0, 0.5, "suffix:m") var width: float = 13.0
@export_range(0.5, 20.0, 0.5, "suffix:m") var height: float = 4.5
@export_range(0, 1000, 10) var lump_count: int = 190
@export_range(0, 1000, 10) var cloud_count: int = 110
@export_range(0, 200, 1) var block_count: int = 20
## Blocks that leap ahead on both sides.
@export_range(0, 200, 1) var leaping_count: int = 14
@export_range(0.0, 60.0, 0.5, "suffix:m") var leap: float = 26.0
## Torn off and tumbling along.
@export var torn_scene: PackedScene
@export_range(0, 50, 1) var torn_count: int = 7
## How far it shakes the camera when it's right behind the ball.
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.07

## Seeds of each: to the side (-1 to 1), two more from 0 to 1, and its size.
var _lumps: Array[Vector4] = []
var _clouds: Array[Vector4] = []
var _blocks: Array[Vector4] = []
var _torn: Array[Node3D] = []
var _age: float = 0.0

@onready var _wake: SnowWake = $Wake
@onready var _lump_mesh: MultiMeshInstance3D = $Snow
@onready var _cloud_mesh: MultiMeshInstance3D = $Clouds
@onready var _block_mesh: MultiMeshInstance3D = $Blocks
@onready var _powder: GPUParticles3D = $Powder


func _create_look() -> void:
	# All of it is placed anew for each frame.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var random := RandomNumberGenerator.new()
	random.seed = 5  # looks the same every time
	_lumps = _scatter(_lump_mesh, lump_count, random, Vector2(0.7, 1.9))
	_clouds = _scatter(_cloud_mesh, cloud_count, random, Vector2(1.6, 4.2))
	_blocks = _scatter(_block_mesh, block_count + leaping_count, random, Vector2(0.5, 1.3))
	for i: int in torn_count if torn_scene != null else 0:
		var thing: Node3D = torn_scene.instantiate()
		if thing is CollisionObject3D:
			(thing as CollisionObject3D).collision_layer = 0
		thing.visible = false
		add_child(thing)
		_torn.append(thing)
	_wake.setup(self, width, height)


func _scatter(into: MultiMeshInstance3D, count: int, random: RandomNumberGenerator, sizes: Vector2) -> Array[Vector4]:
	into.multimesh = into.multimesh.duplicate()
	into.multimesh.instance_count = count
	var seeds: Array[Vector4] = []
	for i: int in count:
		seeds.append(Vector4(random.randf_range(-1.0, 1.0), random.randf(), random.randf(), random.randf_range(sizes.x, sizes.y)))
	return seeds


func _place_look() -> void:
	_age += get_process_delta_time()
	_place_lumps()
	_place_clouds()
	_place_blocks()
	_place_torn()
	_powder.emitting = is_moving and front < _way_length
	_powder.global_transform = _get_frame(front + 1.0).translated_local(Vector3.UP * height * 0.3)
	var lead: float = get_lead()
	if is_moving and not is_inf(lead) and _level != null and _is_player_in_control() and lead < warning_distance:
		_level.camera_rig.shake(shake * (1.0 - maxf(lead, 0.0) / warning_distance), 0.3)


## They come over the crest and roll down the front, again and again.
func _place_lumps() -> void:
	for i: int in _lumps.size():
		var seeds: Vector4 = _lumps[i]
		var share: float = fposmod(seeds.y + _age * lerpf(0.5, 0.8, seeds.z), 1.0)
		var behind: float = lerpf(13.0, -1.2, share)
		var size: float = seeds.w * sin(PI * clampf(share * 1.05, 0.0, 1.0))
		_put(_lump_mesh, i, behind, Vector2(seeds.x * width * 0.5, _get_crest(behind, seeds.x) - size * 0.25), size, -share * 9.0 - i)


## Thrown up by the front, they grow and stay behind.
func _place_clouds() -> void:
	for i: int in _clouds.size():
		var seeds: Vector4 = _clouds[i]
		var share: float = fposmod(seeds.y + _age * 0.34, 1.0)
		var behind: float = 1.0 + share * (length + 8.0)
		var size: float = seeds.w * sqrt(share) * (1.0 - smoothstep(0.65, 1.0, share)) * 1.5
		var up: float = _get_crest(behind, seeds.x * 0.7) * 0.75 + (0.5 + seeds.z) * height * 0.9 * sqrt(share)
		size *= 1.0 - 0.75 * _get_fall(front - behind)
		_put(_cloud_mesh, i, behind, Vector2(seeds.x * width * (0.4 + 0.3 * share), up), size, -_age * 0.6 - i)


func _place_blocks() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	for i: int in _blocks.size():
		var seeds: Vector4 = _blocks[i]
		if i < block_count:
			# In the wave, in and out of the snow.
			var hop: float = fposmod(seeds.y + _age * 0.7, 1.0)
			var behind: float = lerpf(8.0, -2.0, hop)
			_put(_block_mesh, i, behind, Vector2(seeds.x * width * 0.48, _get_crest(maxf(behind, 1.5), seeds.x) * (1.0 - hop * hop) + sin(PI * hop) * 1.5), seeds.w, -_age * 5.0 - i)
			_keep_clear(i, camera)
			continue
		# Over the rails, past the ball and down into the depths.
		var share: float = fposmod(seeds.y + _age * lerpf(0.36, 0.5, seeds.z), 1.0)
		var aside: float = signf(seeds.x) * (width * 0.5 + absf(seeds.x) * 5.0 + share * 4.0 * seeds.z)
		_put(_block_mesh, i, 3.0 - share * leap, Vector2(aside, height * (0.2 + 0.6 * seeds.y) + 7.0 * share - 17.0 * share * share), seeds.w, -_age * 6.0 - i)
		_keep_clear(i, camera)


func _keep_clear(index: int, camera: Camera3D) -> void:
	if camera != null and _block_mesh.multimesh.get_instance_transform(index).origin.distance_to(camera.global_position) < CAMERA_ROOM:
		_block_mesh.multimesh.set_instance_transform(index, HIDDEN)


func _place_torn() -> void:
	for i: int in _torn.size():
		var hop: float = fposmod(i * 0.37 + _age * 0.3, 1.0)
		var across: float = sin(i * 2.4) * 0.75
		var behind: float = lerpf(12.0, -1.0, hop)
		var offset: float = front - behind
		_torn[i].visible = is_moving and offset > 0.0 and offset < _way_length - plunge * 0.5 and hop < 0.94
		_torn[i].global_transform = _get_frame(offset).translated_local(Vector3(across * width * 0.5, _get_crest(behind, across) - 0.6, 0.0)) \
			* Transform3D(Basis(Vector3.UP, i * 1.9) * Basis(Vector3.RIGHT, -_age * 2.6 - i), Vector3.ZERO)


## How high the wave is there, like in avalanche_body.gdshader.
func _get_crest(behind: float, across: float) -> float:
	return smoothstep(-1.5, 3.5, behind) * height * (1.0 - 0.45 * smoothstep(4.0, length, behind)) * sqrt(maxf(1.0 - across * across, 0.0))


## 0 on the way, 1 well past its edge. The way drops steeply there, so what towers over it
## would reach across to the far side.
func _get_fall(offset: float) -> float:
	return smoothstep(0.0, 12.0, offset - _safe_at)


## `place`: to the side and up.
func _put(into: MultiMeshInstance3D, index: int, behind: float, place: Vector2, size: float, turn: float) -> void:
	var offset: float = front - behind
	if size <= 0.01 or offset <= 0.0 or offset >= _way_length:
		into.multimesh.set_instance_transform(index, HIDDEN)
		return
	into.multimesh.set_instance_transform(index, _get_frame(offset).translated_local(Vector3(place.x, place.y * (1.0 - 0.85 * _get_fall(offset)), 0.0))
		* Transform3D(Basis(Vector3(1.0, sin(index * 1.7) * 0.6, cos(index * 2.9) * 0.6).normalized(), turn).scaled(Vector3.ONE * size), Vector3.ZERO))


## On the way, looking along it, upright against its slope.
func _get_frame(offset: float) -> Transform3D:
	var at: float = clampf(offset, 0.0, _way_length)
	var ahead: Vector3 = (way.sample_baked(minf(at + 2.0, _way_length)) - way.sample_baked(maxf(at - 2.0, 0.0))).normalized()
	var side: Vector3 = ahead.cross(Vector3.UP).normalized()
	return Transform3D(Basis(side, side.cross(ahead), -ahead), way.sample_baked(at))


func _show_look(is_shown: bool) -> void:
	for part: Node3D in [_lump_mesh, _cloud_mesh, _block_mesh]:
		part.visible = is_shown
	if not is_shown:
		for thing: Node3D in _torn:
			thing.visible = false
	_powder.emitting = is_shown
