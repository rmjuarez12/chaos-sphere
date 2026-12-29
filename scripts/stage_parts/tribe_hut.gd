@tool
class_name TribeHut
extends TribePiece
## Round hut of the river village, with a roof of dry leaves, on a deck with
## stilts. Its door is on the +Z side. Origin: middle of the deck.

const CANES: Material = preload("res://materials/stages/tribe_canes.tres")
const THATCH: Material = preload("res://materials/stages/tribe_thatch.tres")
const PLANKS: Material = preload("res://materials/stages/tribe_planks.tres")
const POST: Material = preload("res://materials/stages/tribe_wood.tres")

@export_range(1.0, 12.0, 0.1, "suffix:m") var radius: float = 3.0:
	set(value):
		radius = value
		queue_rebuild()
@export_range(1.0, 10.0, 0.1, "suffix:m") var wall_height: float = 2.8:
	set(value):
		wall_height = value
		queue_rebuild()
@export_range(0.5, 100.0, 0.5, "suffix:m") var depth: float = 30.0:
	set(value):
		depth = value
		queue_rebuild()
## The chief's has a second roof and feathers over the door.
@export var is_chief: bool = false:
	set(value):
		is_chief = value
		queue_rebuild()


func _build() -> void:
	var deck: float = radius + 1.6
	_cone(deck, deck, -0.35, 0.0, PLANKS, Vector3.ZERO, 20)
	for i: int in 7:
		var turn: float = TAU * i / 7.0 + 0.3
		_cone(0.22, 0.22, -depth, -0.3, POST, Vector3(sin(turn), 0.0, cos(turn)) * (deck - 0.5), 8)
	_cone(radius, radius, 0.0, wall_height, CANES, Vector3.ZERO, 20)
	_cone(radius + 0.1, radius + 0.1, wall_height * 0.66, wall_height * 0.66 + 0.22, FADED_RED, Vector3.ZERO, 20)
	_cone(radius + 0.1, radius + 0.1, 0.02, 0.28, POST, Vector3.ZERO, 20)
	var tall: float = radius * 1.15
	_cone(radius + 1.2, 0.35, wall_height - 0.45, wall_height + tall, THATCH, Vector3.ZERO, 20)
	var top: float = wall_height + tall
	if is_chief:
		_cone(radius * 0.72, radius * 0.72, wall_height + tall * 0.3, top - 0.2, CANES, Vector3.ZERO, 16)
		_cone(radius * 0.72 + 0.9, 0.3, top - 0.6, top + tall * 0.75, THATCH, Vector3.ZERO, 20)
		top += tall * 0.75
	_cone(0.12, 0.12, top - 0.4, top + 0.9, POST, Vector3.ZERO, 6)
	_ball(0.3, Vector3.UP * (top + 1.0), GOLD)
	# The door in its frame, with light inside.
	var door: float = wall_height * 0.72
	_box(Vector3(1.5, door, 0.3), Vector3(0.0, door * 0.5, radius - 0.02), EYE)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.26, door + 0.2, 0.5), Vector3(side * 0.86, door * 0.5 + 0.1, radius), POST)
		# Round shields next to it.
		var turn: float = side * 0.75
		var out := Vector3(sin(turn), 0.0, cos(turn))
		var at: Vector3 = out * radius + Vector3.UP * wall_height * 0.45
		_cone_between(at, at + out * 0.2, 0.55, 0.55, TEAL, 12)
		_cone_between(at, at + out * 0.27, 0.27, 0.27, GOLD, 10)
	_box(Vector3(2.1, 0.28, 0.56), Vector3(0.0, door + 0.24, radius), POST)
	if is_chief:
		for feather: int in 7:
			var turn: float = (feather - 3) * 0.4
			_box(Vector3(0.6, 2.2, 0.3), Vector3(sin(turn) * 1.6, wall_height + 0.9 + cos(turn) * 1.3, radius + 1.2 - (feather % 2) * 0.05),
				PAINTS[feather % 3], Basis(Vector3.FORWARD, turn))
		_ball(0.55, Vector3(0.0, wall_height + 0.8, radius + 1.25), JEWEL)
