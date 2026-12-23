class_name ImpactFeedback
extends Node3D
## Visual and audio feedback for the ball's impacts (Ball.impacted): a cartoon
## flash, spinning stars and dust from the contact point, and a "clank". Both scale with
## how hard the hit was, so routine bumps stay small and big hits read big.
## Purely cosmetic: it never affects the ball.
##
## Hierarchy:  ImpactFeedback  ->  StarBurst (GPUParticles3D template, copied into a pool)
##                                    ->  Puffs, Flash (the same)
##                             ->  ImpactSound (AudioStreamPlayer3D)

@export_group("References")
## The ball to listen to. Empty = the parent node, if it is a Ball.
@export var ball: Ball

@export_group("Strength")
## Impact strength (m/s) that gets the full effect. Weaker hits are scaled down
## from here to Ball.impact_min_speed.
@export_range(1.0, 60.0, 0.5, "suffix:m/s") var full_strength: float = 14.0

@export_group("Stars")
## Share of the burst's star count used by the weakest impact (1 = always all).
@export_range(0.0, 1.0, 0.01) var min_star_ratio: float = 0.3
## Size of the flash for the weakest impact, as a share of the full size.
@export_range(0.0, 1.0, 0.01) var min_flash_size: float = 0.35
## Bursts that can play at once (quick hits in a row each get their own).
@export_range(1, 8, 1) var burst_pool_size: int = 3
## How far the burst starts off the surface, so stars don't spawn inside it.
@export_range(0.0, 1.0, 0.01, "suffix:m") var surface_offset: float = 0.08

@export_group("Sound")
## The impact sound. Swap it for any AudioStream (wav, ogg, mp3), or clear it for none.
@export var impact_sound: AudioStream = preload("res://assets/audio/impact_clank.wav")
## Volume of the weakest impact; the strongest plays at max_volume_db.
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var min_volume_db: float = -14.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var max_volume_db: float = 0.0
## Random pitch spread, so repeated hits don't sound identical.
@export_range(0.0, 0.5, 0.01) var pitch_variation: float = 0.08
## Harder hits play slightly lower (heavier); 0 = same pitch for all.
@export_range(0.0, 0.5, 0.01) var heavy_pitch_drop: float = 0.12
## Audio bus for the sound. Falls back to Master if the bus doesn't exist.
@export var audio_bus: StringName = &"Sounds"

var _bursts: Array[GPUParticles3D] = []
var _next_burst: int = 0

@onready var _burst_template: GPUParticles3D = $StarBurst
@onready var _sound_player: AudioStreamPlayer3D = $ImpactSound


func _ready() -> void:
	# Effects stay where the hit happened while the ball rolls on.
	top_level = true
	# Bursts and the sound jump straight to each new hit. With physics
	# interpolation on, they would be drawn sliding over from the previous hit
	# for a tick, which is exactly when the stars are emitted.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if ball == null:
		ball = get_parent() as Ball
	assert(ball != null, "ImpactFeedback: 'ball' is not assigned and the parent is not a Ball.")
	ball.impacted.connect(_on_ball_impacted)
	_build_burst_pool()
	_sound_player.top_level = true
	_sound_player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sound_player.bus = audio_bus if AudioServer.get_bus_index(audio_bus) >= 0 else &"Master"


## Plays the feedback for one impact. Called from Ball.impacted; callable by
## hand too (e.g. to preview it).
func play_impact(contact_position: Vector3, normal: Vector3, strength: float) -> void:
	var weight: float = _strength_weight(strength)
	_emit_stars(contact_position, normal, weight)
	_play_sound(contact_position, weight)


## The burst that played last (for tests and tools).
func get_last_burst() -> GPUParticles3D:
	return _bursts[(_next_burst - 1 + _bursts.size()) % _bursts.size()]


func _on_ball_impacted(contact_position: Vector3, normal: Vector3, strength: float) -> void:
	play_impact(contact_position, normal, strength)


## 0 for the weakest counted impact, 1 at full_strength and above.
func _strength_weight(strength: float) -> float:
	var weakest: float = ball.impact_min_speed
	return clampf((strength - weakest) / maxf(full_strength - weakest, 0.001), 0.0, 1.0)


func _build_burst_pool() -> void:
	_burst_template.emitting = false
	_bursts.append(_burst_template)
	for i in burst_pool_size - 1:
		var copy := _burst_template.duplicate() as GPUParticles3D
		add_child(copy)
		_bursts.append(copy)
	for burst: GPUParticles3D in _bursts:
		burst.top_level = true
		burst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _emit_stars(contact_position: Vector3, normal: Vector3, weight: float) -> void:
	var burst: GPUParticles3D = _bursts[_next_burst]
	_next_burst = (_next_burst + 1) % _bursts.size()
	var up: Vector3 = normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	# Stars fly out along the burst's local +Y, so point it away from the surface.
	burst.global_transform = Transform3D(_basis_with_up(up), contact_position + up * surface_offset)
	burst.amount_ratio = lerpf(min_star_ratio, 1.0, weight)
	burst.restart()
	var puffs: GPUParticles3D = burst.get_node("Puffs")
	puffs.amount_ratio = burst.amount_ratio
	puffs.restart()
	var flash: GPUParticles3D = burst.get_node("Flash")
	flash.scale = Vector3.ONE * lerpf(min_flash_size, 1.0, weight)
	flash.restart()


func _play_sound(contact_position: Vector3, weight: float) -> void:
	if impact_sound == null:
		return
	_sound_player.stream = impact_sound
	_sound_player.global_position = contact_position
	_sound_player.volume_db = lerpf(min_volume_db, max_volume_db, weight)
	_sound_player.pitch_scale = (1.0 - heavy_pitch_drop * weight) \
		* (1.0 + randf_range(-pitch_variation, pitch_variation))
	_sound_player.play()


## Any basis whose Y axis is `up`.
func _basis_with_up(up: Vector3) -> Basis:
	var side: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x_axis: Vector3 = side.cross(up).normalized()
	var z_axis: Vector3 = x_axis.cross(up).normalized()
	return Basis(x_axis, up, z_axis)
