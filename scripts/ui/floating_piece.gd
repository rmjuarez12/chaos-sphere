class_name FloatingPiece
extends Node3D
## Hangs in the air: goes up and down and sways a little, with everything on it.

@export_range(0.0, 2.0, 0.005, "suffix:m") var height: float = 0.03
## For once up and down.
@export_range(0.5, 20.0, 0.1, "suffix:s") var period: float = 4.0
@export_range(0.0, 20.0, 0.1, "suffix:°") var sway: float = 0.0
## Where it starts, so that several don't move together.
@export_range(0.0, 1.0, 0.01) var phase: float = 0.0

var _age: float = 0.0

@onready var _rest: Transform3D = transform


func _process(delta: float) -> void:
	_age += delta
	var turn: float = TAU * (_age / period + phase)
	transform = _rest.translated(Vector3.UP * height * sin(turn))
	rotate_object_local(Vector3.FORWARD, deg_to_rad(sway) * sin(turn * 0.7))
