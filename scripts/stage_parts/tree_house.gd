@tool
class_name TreeHouse
extends TreePiece
## Round hut up in a tree, built around its trunk or on its own, with a roof of dry
## leaves and lanterns under it. Its door is on the +Z side.
## Origin: middle of its floor. Put it at the middle of the trunk.

## Of the walls.
@export_range(1.0, 12.0, 0.1, "suffix:m") var radius: float = 4.2:
	set(value):
		radius = value
		queue_rebuild()
@export_range(1.0, 10.0, 0.1, "suffix:m") var wall_height: float = 2.8:
	set(value):
		wall_height = value
		queue_rebuild()
## Of the trunk that comes out of its roof. 0 = none.
@export_range(0.0, 12.0, 0.1, "suffix:m") var trunk_radius: float = 3.0:
	set(value):
		trunk_radius = value
		queue_rebuild()
## Of the deck around it, with a railing and beams that hold it up. 0 = none, for a
## hut on somebody else's floor.
@export_range(0.0, 20.0, 0.1, "suffix:m") var deck_radius: float = 6.4:
	set(value):
		deck_radius = value
		queue_rebuild()
## Where bridges reach the deck: no railing there. 0 = the door's side, going
## toward +X.
@export var openings: PackedFloat32Array = []:
	set(value):
		openings = value
		queue_rebuild()
@export_range(0, 12, 1) var lanterns: int = 5:
	set(value):
		lanterns = value
		queue_rebuild()


func _build() -> void:
	if deck_radius > 0.0:
		_build_deck()
	_draw_solid_cone(Vector3.ZERO, Vector3.UP * wall_height, radius, radius, CANES, 20)
	_draw_cone(Vector3.UP * 0.02, Vector3.UP * 0.28, radius + 0.1, radius + 0.1, POST, 20)
	_draw_cone(Vector3.UP * wall_height * 0.66, Vector3.UP * (wall_height * 0.66 + 0.22), radius + 0.1, radius + 0.1, FADED_RED, 20)
	var top: float = wall_height + maxf(radius - trunk_radius, 1.6) * 1.1
	_draw_solid_cone(Vector3.UP * (wall_height - 0.45), Vector3.UP * top, radius + 1.2, trunk_radius + 0.25, THATCH, 20)
	if trunk_radius <= 0.0:
		_draw_cone(Vector3.UP * (top - 0.4), Vector3.UP * (top + 0.8), 0.1, 0.1, POST)
		_draw_cone(Vector3.UP * (top + 0.7), Vector3.UP * (top + 1.2), 0.28, 0.05, GOLD, 8)
	else:
		# Where the roof is tied to the trunk.
		_draw_cone(Vector3.UP * (top - 0.15), Vector3.UP * (top + 0.25), trunk_radius + 0.32, trunk_radius + 0.32, ROPE, 20)
	_build_door()
	for side: float in [-1.0, 1.0]:
		var out: Vector3 = _out(side * 1.35)
		_draw_solid_cone(out * (radius - 0.1) + Vector3.UP * wall_height * 0.4, out * (radius + 0.14) + Vector3.UP * wall_height * 0.4, 0.62, 0.62, POST, 12)
		_draw_cone(out * radius + Vector3.UP * wall_height * 0.4, out * (radius + 0.2) + Vector3.UP * wall_height * 0.4, 0.46, 0.46, EYE, 12)
	for i: int in lanterns:
		_draw_lantern(_out(TAU * (i + 0.5) / lanterns) * (radius + 0.85) + Vector3.UP * (wall_height - 0.2), 0.3, 0.55, PAINTS[i % PAINTS.size()])
	_finish_drawing()


func _build_door() -> void:
	var door: float = wall_height * 0.72
	_draw_box(Vector3(1.5, door, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, door * 0.5, radius - 0.02)), EYE)
	for side: float in [-1.0, 1.0]:
		_draw_box(Vector3(0.26, door + 0.2, 0.5), Transform3D(Basis.IDENTITY, Vector3(side * 0.86, door * 0.5 + 0.1, radius)), POST)
	_draw_box(Vector3(2.1, 0.28, 0.56), Transform3D(Basis.IDENTITY, Vector3(0.0, door + 0.24, radius)), POST)
	_add_solid_box(Vector3(2.1, door + 0.4, 0.56), Transform3D(Basis.IDENTITY, Vector3(0.0, door * 0.5 + 0.2, radius)))


func _build_deck() -> void:
	_draw_solid_cone(Vector3.DOWN * 0.35, Vector3.ZERO, deck_radius, deck_radius, PLANKS, 28)
	for i: int in 8:
		var out: Vector3 = _out(TAU * i / 8.0 + 0.2)
		_draw_solid_cone(out * maxf(trunk_radius - 0.2, 0.0) + Vector3.DOWN * deck_radius * 0.6, out * (deck_radius - 0.4) + Vector3.DOWN * 0.3, 0.2, 0.2, POST)
	var posts: int = roundi(deck_radius * 3.2)
	var edge: float = deck_radius - 0.2
	for i: int in posts:
		var turn: float = TAU * i / posts
		if _is_open(turn):
			continue
		var post: Vector3 = _out(turn) * edge
		_draw_cone(post, post + Vector3.UP * 1.05, 0.09, 0.09, POST)
		var next: float = TAU * (i + 1) / posts
		if _is_open(next):
			continue
		var to: Vector3 = _out(next) * edge
		for height: float in [0.55, 0.95]:
			_draw_cone(post + Vector3.UP * height, to + Vector3.UP * height, 0.05, 0.05, ROPE)
		_add_solid_box(Vector3(post.distance_to(to), 1.05, 0.16), Transform3D(Basis(Vector3.UP, (turn + next) * 0.5), (post + to) * 0.5 + Vector3.UP * 0.525))


func _is_open(turn: float) -> bool:
	for degrees: float in openings:
		if absf(angle_difference(turn, deg_to_rad(degrees))) * deck_radius < 1.3:
			return true
	return false


func _out(turn: float) -> Vector3:
	return Vector3(sin(turn), 0.0, cos(turn))
