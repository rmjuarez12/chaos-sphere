class_name StarShard
extends Area3D
## The stage's special collectible: one per stage, optional (the goal never
## waits for it), and only secured when the stage is cleared while holding it.
## Like Coin, it only reports the pickup and plays its feedback; the level
## owns the rules and GameProgress remembers which stages are done.
##
## Ghost mode (set by the level once this stage's shard is secured): it
## still floats and can be picked up again, but see-through and dimmed, so the
## player can tell it's already theirs.
##
## Hierarchy:  StarShard (trigger)  ->  Visual (spins and bobs)  ->  crystal meshes
##                                      ->  Glow (OmniLight3D)
##                                      ->  PickupSound

signal collected(shard: StarShard)

@export_group("Idle")
## Turns per second around the vertical axis.
@export_range(0.0, 5.0, 0.05) var spin_speed: float = 0.25
## Height of the up-and-down float.
@export_range(0.0, 1.0, 0.01, "suffix:m") var bob_height: float = 0.15
@export_range(0.1, 10.0, 0.05, "suffix:s") var bob_period: float = 2.4
## Slow side-to-side rock, so it reads as floating rather than spinning on a pin.
@export_range(0.0, 45.0, 0.5, "suffix:°") var tilt_degrees: float = 10.0

@export_group("Pickup")
@export_range(0.05, 3.0, 0.01, "suffix:s") var pickup_duration: float = 0.5
@export_range(0.0, 5.0, 0.05, "suffix:m") var pickup_rise: float = 1.2
## The pickup sound. Swap for any AudioStream, or clear it for none.
@export var pickup_sound: AudioStream = preload("res://assets/audio/shard_chime.wav")

@export_group("Ghost")
## How see-through the ghost is (0 = solid, 1 = invisible).
@export_range(0.0, 1.0, 0.01) var ghost_transparency: float = 0.65
## Glow brightness of the ghost, as a share of the normal glow.
@export_range(0.0, 1.0, 0.01) var ghost_glow_share: float = 0.25

var is_collected: bool = false
var is_ghost: bool = false

var _time: float = 0.0
var _pickup_tween: Tween
var _glow_energy: float = 1.0

@onready var _visual: Node3D = $Visual
@onready var _glow: OmniLight3D = $Glow
@onready var _sound_player: AudioStreamPlayer3D = $PickupSound


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# Animated every frame in _process; physics interpolation would only add lag.
	_visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_glow_energy = _glow.light_energy
	_apply_ghost()


## Brings it back (start of every attempt).
func reset() -> void:
	if _pickup_tween != null:
		_pickup_tween.kill()
	is_collected = false
	_visual.show()
	_glow.show()
	_visual.scale = Vector3.ONE
	set_deferred("monitoring", true)


## Ghost look for a shard this stage has already given up.
func set_ghost(ghost: bool) -> void:
	is_ghost = ghost
	if is_node_ready():
		_apply_ghost()


func _process(delta: float) -> void:
	if is_collected:
		return
	_time += delta
	var wave: float = sin(_time / bob_period * TAU)
	_visual.position.y = wave * bob_height
	_visual.rotation = Vector3(0.0, fposmod(_time * spin_speed * TAU, TAU),
		deg_to_rad(tilt_degrees) * cos(_time / bob_period * TAU))


func _on_body_entered(body: Node3D) -> void:
	if is_collected or not body is Ball:
		return
	is_collected = true
	set_deferred("monitoring", false)  # not allowed inside an Area signal
	_play_pickup()
	collected.emit(self)


func _apply_ghost() -> void:
	for mesh: Node in _visual.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).transparency = ghost_transparency if is_ghost else 0.0
	_glow.light_energy = _glow_energy * (ghost_glow_share if is_ghost else 1.0)


func _play_pickup() -> void:
	if pickup_sound != null:
		_sound_player.stream = pickup_sound
		_sound_player.play()
	if _pickup_tween != null:
		_pickup_tween.kill()
	_pickup_tween = create_tween().set_parallel(true)
	_pickup_tween.tween_property(_visual, "position:y", _visual.position.y + pickup_rise, pickup_duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_property(_visual, "rotation:y", _visual.rotation.y + TAU * 3.0, pickup_duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_pickup_tween.tween_property(_visual, "scale", Vector3.ONE * 0.1, pickup_duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_pickup_tween.chain().tween_callback(func() -> void:
		_visual.hide()
		_glow.hide())
