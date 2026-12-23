class_name Collectible
extends Area3D
## Base for small items the ball picks up (Coin, HealthItem). Reports the pickup
## and plays its own feedback; the level decides what collecting it means and
## when it comes back.
##
## Hierarchy:  Item (trigger)  ->  Visual (spins and bobs)  ->  meshes
##                             ->  PickupSound

signal collected(item: Collectible)

@export_group("Idle")
## Turns per second around the vertical axis.
@export_range(0.0, 5.0, 0.05) var spin_speed: float = 0.6
## Height of the up-and-down bob.
@export_range(0.0, 1.0, 0.01, "suffix:m") var bob_height: float = 0.1
@export_range(0.1, 10.0, 0.05, "suffix:s") var bob_period: float = 1.6

@export_group("Pickup")
## How long the pop-and-vanish animation takes.
@export_range(0.05, 2.0, 0.01, "suffix:s") var pickup_duration: float = 0.25
## How far the item jumps up as it vanishes.
@export_range(0.0, 3.0, 0.05, "suffix:m") var pickup_rise: float = 0.6
## The pickup sound. Swap for any AudioStream, or clear it for none.
@export var pickup_sound: AudioStream = preload("res://assets/audio/coin_ding.wav")

var is_collected: bool = false

var _time: float = 0.0
var _pickup_tween: Tween

@onready var _visual: Node3D = $Visual
@onready var _sound_player: AudioStreamPlayer3D = $PickupSound


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# Animated every frame in _process; physics interpolation would only add lag.
	_visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Start each item at a different point of its bob so rows don't move in lockstep.
	_time = fposmod(global_position.x * 0.37 + global_position.z * 0.61, bob_period)


## Brings the item back, ready to be collected again.
func reset() -> void:
	if _pickup_tween != null:
		_pickup_tween.kill()
	is_collected = false
	_visual.show()
	_visual.scale = Vector3.ONE
	set_deferred("monitoring", true)


func _process(delta: float) -> void:
	if is_collected:
		return
	_time += delta
	_visual.position.y = sin(_time / bob_period * TAU) * bob_height
	_visual.rotation.y = fposmod(_time * spin_speed * TAU, TAU)


func _on_body_entered(body: Node3D) -> void:
	if is_collected or not body is Ball:
		return
	is_collected = true
	# Deferred: changing monitoring inside an Area signal is not allowed.
	set_deferred("monitoring", false)
	_play_pickup()
	collected.emit(self)


func _play_pickup() -> void:
	if pickup_sound != null:
		_sound_player.stream = pickup_sound
		_sound_player.play()
	if _pickup_tween != null:
		_pickup_tween.kill()
	_pickup_tween = create_tween().set_parallel(true)
	_pickup_tween.tween_property(_visual, "position:y", _visual.position.y + pickup_rise, pickup_duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_property(_visual, "rotation:y", _visual.rotation.y + TAU * 2.0, pickup_duration)
	_pickup_tween.tween_property(_visual, "scale", Vector3.ONE * 0.2, pickup_duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_pickup_tween.chain().tween_callback(_visual.hide)
