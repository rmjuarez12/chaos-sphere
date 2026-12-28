@tool
class_name CastleWindow
extends CampPiece
## Pointed window on a wall of the ice castle, or a gate with another material.
## Origin: middle of the board, which faces +Z.

@export var size := Vector2(1.4, 3.0):
	set(value):
		size = value
		queue_rebuild()


func _build() -> void:
	_box(Vector3(size.x, size.y, 0.16), Vector3.ZERO, _material())


func _default_material() -> Material:
	return preload("res://materials/stages/castle_window.tres")
