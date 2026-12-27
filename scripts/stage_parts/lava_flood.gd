class_name LavaFlood
extends Chase
## Lava that comes down a tunnel behind the ball (see Chase): a stream that fills
## it from wall to wall and lights it up. It stays behind its front, and once it's
## at the end it goes on pouring into the abyss.

const STRIPS: int = 12

@export_group("Look")
## How wide it is along the way, as in WindingTunnel. A bit wider than the tunnel,
## so that it ends inside the walls.
@export var widths: PackedVector2Array = [Vector2(0.0, 9.0)]
## Keep it below the camera, which is ahead of it, 3 m above the ball.
@export_range(0.5, 10.0, 0.1, "suffix:m") var height: float = 2.0
@export_group("Sound")
@export var catch_sound: AudioStream = preload("res://assets/audio/lava_splash.wav")

var _material: ShaderMaterial

@onready var _stream: MeshInstance3D = $Stream
@onready var _drops: GPUParticles3D = $Drops
@onready var _light: OmniLight3D = $Light
@onready var _splash: AudioStreamPlayer = $Splash


## It covers the ball where it stands.
func _catch() -> void:
	ball.hold_still()
	if catch_sound != null:
		_splash.stream = catch_sound
		_splash.play()


## It never ends.
func _finish() -> void:
	front = _way_length + length


func _create_look() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = ceili(_way_length)
	for i in steps:
		for strip in STRIPS:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)] as Array[Vector2i]:
				_add_point(surface, (strip + corner.x) * 2.0 / STRIPS - 1.0, _way_length * (i + corner.y) / steps)
	_material = (_stream.material_override as ShaderMaterial).duplicate()
	_material.set_shader_parameter(&"height", height)
	_stream.material_override = _material
	_stream.mesh = surface.commit()


## `side`: -1 left to 1 right.
func _add_point(surface: SurfaceTool, side: float, offset: float) -> void:
	var ahead: Vector3 = (way.sample_baked(minf(offset + 0.6, _way_length)) - way.sample_baked(maxf(offset - 0.6, 0.0))).normalized()
	var flat: Vector3 = _heading_at(offset)
	var across: Vector3 = flat.cross(Vector3.UP)
	var aside: float = side * WindingTunnel.width_at(widths, offset) * 0.5
	surface.set_normal(across.cross(ahead))
	surface.set_uv(Vector2(aside, offset))
	surface.add_vertex(way.sample_baked(offset) + across * aside)


## Level. It's worked out over some distance, as it may go almost straight down.
func _heading_at(offset: float) -> Vector3:
	var ahead: Vector3 = way.sample_baked(minf(offset + 1.0, _way_length)) - way.sample_baked(maxf(offset - 1.0, 0.0))
	return (ahead * Vector3(1.0, 0.0, 1.0)).normalized()


func _show_look(is_shown: bool) -> void:
	_stream.visible = is_shown
	_light.visible = is_shown
	_drops.emitting = is_shown


func _place_look() -> void:
	_material.set_shader_parameter(&"front", front)
	var nose: Vector3 = way.sample_baked(minf(front, _way_length))
	_light.global_position = nose + Vector3.UP * 3.2
	_drops.emitting = front < _way_length
	_drops.global_position = nose + Vector3.UP * height * 0.6
