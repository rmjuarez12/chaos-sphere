@tool
class_name LavaFall
extends FrozenWaterfall
## Lava pouring over an edge, in front of a solid rock face. Put a LavaPool behind
## the edge, starting LIP back, and one below for whatever drops in. The bottom
## strands end up to RAGGED_END higher, so hang it that much deeper than the lava.
## Touching it costs HP (Level.fire_damage) and throws the ball back.
## Origin: middle of the top edge, at the height of the upper lava. It faces +Z.

## Emitted every time it burns the ball (hook for damage or effects).
signal burned(ball: Ball)

## The rock is this far below the lava on top, so nothing can stand on the brink.
const BRINK_DEPTH: float = 1.2

@export_group("Burn")
## Speed the ball is thrown back at (times Ball.knockback).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var push_speed: float = 5.0
## Minimum time between two burns.
@export_range(0.05, 5.0, 0.05, "suffix:s") var cooldown: float = 0.7

var _cooldown_left: float = 0.0

@onready var _heat: Area3D = $Heat


func _ready() -> void:
	super()
	set_physics_process(not Engine.is_editor_hint())


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _cooldown_left > 0.0:
		return
	for body: Node3D in _heat.get_overlapping_bodies():
		# A held ball (fallen in, game over) can't be thrown.
		if body is Ball and not (body as Ball).freeze:
			_burn(body as Ball)


## Straight back from the wall, keeping its speed in every other direction.
func _burn(ball: Ball) -> void:
	var away: Vector3 = global_basis.z.normalized()
	var missing_speed: float = push_speed * ball.knockback - ball.linear_velocity.dot(away)
	if missing_speed > 0.0:
		ball.apply_central_impulse(away * missing_speed * ball.mass)
	_cooldown_left = cooldown
	ball.take_hit()
	burned.emit(ball)


func _build() -> void:
	super()
	var rock := _generated_nodes[0] as CollisionShape3D
	rock.position.y -= BRINK_DEPTH
	var brink := get_node_or_null("Brink") as FallZone
	if brink != null:
		brink.size = Vector3(size.x, 0.6, LIP)
		brink.position = Vector3(0.0, 0.3 - BRINK_DEPTH, -LIP * 0.5)
	var heat_shape := get_node_or_null("Heat/CollisionShape3D") as CollisionShape3D
	if heat_shape != null:
		# A little in front of the rock, so the ball can't touch that without it.
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, size.y, 0.6)
		heat_shape.shape = box
		heat_shape.position = Vector3(0.0, -size.y * 0.5, bulge - 0.15)


func _default_material() -> Material:
	return preload("res://materials/stages/lava_fall.tres")
