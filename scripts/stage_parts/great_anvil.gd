@tool
class_name GreatAnvil
extends ForgePiece
## Anvil as big as a house, with a glowing sword on it that a huge hammer keeps
## pounding. The hot metal costs HP (Level.fire_damage) and throws the ball off.
## The horn points towards +X. Origin: middle of the foot; it goes on below that.

## Emitted every time the hot metal burns the ball (hook for damage or effects).
signal burned(ball: Ball)

## Where the hammer hangs from, above the origin.
@export_range(17.0, 60.0, 0.1, "suffix:m") var ceiling: float = 22.0:
	set(value):
		ceiling = value
		queue_rebuild()

@export_group("Burn")
## Speed the ball leaves the anvil at (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 6.0
## Minimum time between two burns.
@export_range(0.05, 5.0, 0.05, "suffix:s") var cooldown: float = 0.7

@export_group("Sound")
## As the hammer strikes. Swap for any AudioStream, or clear it for none.
@export var strike_sound: AudioStream = preload("res://assets/audio/golem_slam.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var strike_volume_db: float = -14.0

var _cooldown_left: float = 0.0


func _ready() -> void:
	super()
	set_physics_process(not Engine.is_editor_hint())
	if not Engine.is_editor_hint():
		($Hammer as TripHammer).struck.connect(_on_hammer_struck)


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _cooldown_left > 0.0:
		return
	for body: Node3D in ($Heat as Area3D).get_overlapping_bodies():
		# A held ball (fallen in, game over) can't be thrown.
		if body is Ball and not (body as Ball).freeze:
			_burn(body as Ball)


## Off the nearer long side, keeping its speed in every other direction.
func _burn(ball: Ball) -> void:
	var side: float = 1.0 if to_local(ball.global_position).z >= 0.0 else -1.0
	var away: Vector3 = (global_basis.z * side).normalized()
	var missing_speed: float = push_speed * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	_cooldown_left = cooldown
	ball.take_hit()
	burned.emit(ball)


func _on_hammer_struck() -> void:
	($Sparks as GPUParticles3D).restart()
	if strike_sound == null:
		return
	var player := $Sound as AudioStreamPlayer3D
	player.stream = strike_sound
	player.volume_db = strike_volume_db
	player.play()


func _build() -> void:
	_box(Vector3(6.2, 6.0, 4.4), Vector3(0.0, 0.0, 0.0), BRICK)
	_box(Vector3(6.6, 0.5, 4.8), Vector3(0.0, 3.1, 0.0), BRONZE)
	# The anvil.
	_box(Vector3(5.2, 0.9, 3.4), Vector3(0.0, 3.75, 0.0), IRON)
	_box(Vector3(2.8, 1.4, 2.2), Vector3(0.0, 4.8, 0.0), IRON)
	_box(Vector3(6.6, 1.6, 3.0), Vector3(0.0, 6.2, 0.0), IRON)
	_cone_between(Vector3(3.2, 6.25, 0.0), Vector3(6.4, 6.75, 0.0), 0.75, 0.08, IRON, 12)
	# The sword on it.
	_box(Vector3(5.6, 0.24, 0.85), Vector3(0.6, 7.1, 0.0), GLOW)
	_box(Vector3(0.6, 0.22, 0.6), Vector3(3.4, 7.1, 0.0), GLOW, Basis(Vector3.UP, PI * 0.25))
	_box(Vector3(0.45, 0.5, 2.3), Vector3(-2.4, 7.22, 0.0), BRONZE)
	_cone_between(Vector3(-2.5, 7.25, 0.0), Vector3(-4.3, 7.25, 0.0), 0.22, 0.22, DARK_WOOD, 10)
	_ball(0.38, Vector3(-4.4, 7.25, 0.0), BRONZE)
	# What the hammer's shaft slides in.
	_cone_between(Vector3(0.0, 15.0, 0.0), Vector3(0.0, ceiling, 0.0), 0.95, 0.95, DARK, 14)
	_cone_between(Vector3(0.0, 14.8, 0.0), Vector3(0.0, 15.5, 0.0), 1.2, 1.2, BRONZE, 14)
	_cone_between(Vector3(0.0, ceiling - 0.8, 0.0), Vector3(0.0, ceiling + 0.1, 0.0), 1.3, 1.7, BRONZE, 14)
