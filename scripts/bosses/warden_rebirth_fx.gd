class_name WardenRebirthFx
extends Node3D
## The light around the Warden as it takes on its second form: streams that fly out of the
## trophies into its chest, a glow that swells there until it bursts, and rings that run
## over the floor. Nothing here touches the ball.

const BEADS: int = 70
const STREAMS: int = 4
const FLIGHT_TIME: float = 0.75
const STREAM_TIME: float = 1.6
const RING_TIME: float = 0.75
const VIOLET := Color(0.78, 0.45, 1.0)

## Of the streams: where from, and how long ago; less than 0 = not yet.
var _froms: Array[Vector3] = []
var _colors: Array[Color] = []
var _ages: Array[float] = []
var _heart := Vector3.ZERO
var _glow_size: float = 0.0
var _burst_age: float = -1.0
var _ring_age: float = -1.0
var _beads := MultiMeshInstance3D.new()
var _glow := MeshInstance3D.new()
var _core := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _light := OmniLight3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Everything in it is placed in the world.
	top_level = true
	global_transform = Transform3D.IDENTITY
	var bead := SphereMesh.new()
	bead.radius = 0.5
	bead.height = 1.0
	bead.radial_segments = 10
	bead.rings = 5
	bead.material = _create_light_material(false)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = bead
	many.instance_count = BEADS * STREAMS
	many.visible_instance_count = 0
	_beads.multimesh = many
	# Never culled: they are placed in the world, wherever the hall is.
	_beads.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	var ball := SphereMesh.new()
	ball.material = _create_light_material(true)
	ball.radius = 1.0
	ball.height = 2.0
	_glow.mesh = ball
	var core := ball.duplicate() as SphereMesh
	core.material = _create_light_material(true)
	# Always on top of the glow around it.
	core.material.render_priority = 1
	_core.mesh = core
	_core.scale = Vector3.ONE * 0.62
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.add_child(_core)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.material = _create_light_material(true)
	_ring.mesh = torus
	_light.light_color = VIOLET
	_light.omni_range = 22.0
	for part: GeometryInstance3D in [_beads, _glow, _ring]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	add_child(_light)
	clear()


func clear() -> void:
	_froms.clear()
	_colors.clear()
	_ages.clear()
	_glow_size = 0.0
	_burst_age = -1.0
	_ring_age = -1.0
	_glow.hide()
	_ring.hide()
	_light.light_energy = 0.0
	_beads.multimesh.visible_instance_count = 0
	set_process(false)


## A stream starts there, in the world.
func draw_from(place: Vector3, color: Color) -> void:
	_froms.append(place)
	_colors.append(color)
	_ages.append(0.0)
	set_process(true)


## Where the streams go, and how big the glow is there: 1 = about to burst.
func set_heart(place: Vector3, size: float) -> void:
	_heart = place
	_glow_size = size


func burst() -> void:
	_burst_age = 0.0
	_glow_size = 0.0
	set_process(true)


## `place`: on the floor.
func send_ring(place: Vector3) -> void:
	_ring_age = 0.0
	_ring.global_position = place + Vector3.UP * 0.25
	set_process(true)


func _process(delta: float) -> void:
	var count: int = 0
	for stream: int in mini(_froms.size(), STREAMS):
		_ages[stream] += delta
		for i: int in BEADS:
			var age: float = _ages[stream] - STREAM_TIME * i / BEADS
			if age <= 0.0 or age >= FLIGHT_TIME:
				continue
			var share: float = age / FLIGHT_TIME
			share *= share
			var place: Vector3 = _froms[stream].lerp(_heart, share) + Vector3.UP * 14.0 * share * (1.0 - share)
			place += Vector3(sin(i * 2.4), cos(i * 1.7), sin(i * 3.1)) * 0.9 * sin(PI * share)
			var size: float = lerpf(1.0, 0.4, share) * (0.6 + 0.4 * absf(sin(i * 1.9))) * smoothstep(0.0, 0.15, share + 0.05)
			_beads.multimesh.set_instance_transform(count, Transform3D(Basis.from_scale(Vector3.ONE * size), place))
			_beads.multimesh.set_instance_color(count, _colors[stream])
			count += 1
	_beads.multimesh.visible_instance_count = count
	_show_glow(delta)
	if _ring_age >= 0.0:
		_ring_age += delta
		var share: float = _ring_age / RING_TIME
		_ring.visible = share < 1.0
		_ring.scale = Vector3(1.0, 1.4, 1.0) * lerpf(2.0, 17.0, 1.0 - pow(1.0 - minf(share, 1.0), 2.0))
		_fade(_ring, VIOLET, 0.85 * (1.0 - share))
		if share >= 1.0:
			_ring_age = -1.0


func _show_glow(delta: float) -> void:
	_glow.global_position = _heart
	_light.global_position = _heart
	if _burst_age < 0.0:
		_glow.visible = _glow_size > 0.01
		_glow.scale = Vector3.ONE * maxf(_glow_size * 2.6, 0.01)
		_fade(_glow, VIOLET, 0.5 * _glow_size)
		_fade(_core, Color(1.0, 0.92, 1.0), 0.85 * _glow_size)
		_core.scale = Vector3.ONE * (0.62 + 0.06 * sin(Time.get_ticks_msec() * 0.03))
		_light.light_energy = 5.0 * _glow_size
		return
	_burst_age += delta
	var share: float = minf(_burst_age / 0.7, 1.0)
	_glow.visible = share < 1.0
	_glow.scale = Vector3.ONE * lerpf(2.6, 13.0, 1.0 - pow(1.0 - share, 3.0))
	_fade(_glow, VIOLET.lerp(Color.WHITE, 0.6 * (1.0 - share)), 0.8 * (1.0 - share))
	_fade(_core, Color.WHITE, 0.7 * (1.0 - share * 1.6))
	_light.light_energy = 9.0 * (1.0 - share)


func _fade(what: MeshInstance3D, color: Color, alpha: float) -> void:
	var material := (what.mesh as PrimitiveMesh).material as StandardMaterial3D
	material.albedo_color = Color(color, clampf(alpha, 0.0, 1.0))


func _create_light_material(is_transparent: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = not is_transparent
	material.vertex_color_is_srgb = true
	if is_transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
