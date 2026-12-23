class_name FallZone
extends Area3D
## Out-of-bounds volume placed below (or around) a stage. Reports when the ball
## enters it; the level decides what happens (respawn, lose HP, ...).

signal ball_fell(ball: Ball)

## Size of the detection box. Each instance gets its own shape.
@export var size: Vector3 = Vector3(200.0, 4.0, 200.0):
	set(value):
		size = value
		_update_shape()


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_update_shape()


func _update_shape() -> void:
	var collision_shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision_shape == null:
		return
	var box := BoxShape3D.new()
	box.size = size
	collision_shape.shape = box


func _on_body_entered(body: Node3D) -> void:
	if body is Ball:
		ball_fell.emit(body)
