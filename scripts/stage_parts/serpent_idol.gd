@tool
class_name SerpentIdol
extends TribePiece
## Huge stone serpent on a pillar of rock. Its mouth stands open: the way leads
## through its head, into the nest that its body coils around. Below, the rest of it
## winds around the pillar. The floors in the mouth and the nest aren't part of it.
## Looks towards +Z. Origin: middle of the floor under its head.

## Of the way through the head.
const MOUTH_WIDTH: float = 4.6
const MOUTH_HEIGHT: float = 4.6
const HALF_WIDTH: float = 5.5
const FRONT: float = 6.0
const BACK: float = -6.0
## Middle of the nest, and of the floor in it.
const NEST: Vector3 = Vector3(0.0, 0.0, -10.6)
const NEST_RADIUS: float = 5.2
const COIL_RADIUS: float = 7.0
const PILLAR: Vector3 = Vector3(0.0, 0.0, -4.0)
const BODY: float = 1.9
const CORNERS: int = 16

@export_range(10.0, 100.0, 0.5, "suffix:m") var depth: float = 60.0:
	set(value):
		depth = value
		queue_rebuild()
@export var skin_material: Material = preload("res://materials/stages/tribe_serpent.tres")


func _build() -> void:
	_build_pillar()
	_build_head()
	_build_crest()
	_build_body()


func _build_pillar() -> void:
	# Under the jaw and the nest, then the pillar itself.
	_edged_cone(7.2, 7.6, -3.4, -0.14, NEST)
	_edged_cone(5.0, 7.4, -9.0, -3.2, NEST + Vector3.BACK * 2.0)
	_edged_cone(6.0, 7.4, -depth, -3.9, PILLAR)


func _edged_cone(bottom: float, top: float, from: float, to: float, at: Vector3) -> void:
	_cone(bottom, top, from, to, WALL, at, 20).set_instance_shader_parameter(&"half_size", Vector3(top, (to - from) * 0.5, top))


func _build_head() -> void:
	var length: float = FRONT - BACK
	var cheek: float = HALF_WIDTH - MOUTH_WIDTH * 0.5
	# The lower jaw: rounded in front, with teeth.
	_box(Vector3(HALF_WIDTH * 2.0 - 0.3, 3.0, length), Vector3(0.0, -2.56, 0.0), WALL)
	_cone(4.4, 5.2, -4.0, -0.05, STONE, Vector3(0.0, 0.0, FRONT - 0.2), 24)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(cheek, MOUTH_HEIGHT + 1.1, length - 0.1), Vector3(side * (HALF_WIDTH - cheek * 0.5), MOUTH_HEIGHT * 0.5 - 0.55, 0.0), WALL)
		_box(Vector3(0.5, 0.7, length * 0.8), Vector3(side * HALF_WIDTH, MOUTH_HEIGHT + 0.1, -0.4), FADED_RED)
		# Eyes under heavy brows, and nostrils.
		_ball(1.25, Vector3(side * 3.3, 8.2, 5.2), EYE)
		_box(Vector3(0.34, 1.5, 0.5), Vector3(side * 3.2, 8.2, 6.3), DARK)
		_box(Vector3(3.5, 0.9, 3.6), Vector3(side * 3.6, 9.6, 4.7), STONE, Basis(Vector3.BACK, side * 0.28))
		_box(Vector3(0.7, 0.55, 0.5), Vector3(side * 1.5, 5.9, FRONT + 3.8), DARK, Basis(Vector3.UP, side * 0.3))
		# Fangs beside the way in.
		_cone(0.06, 0.62, 2.0, MOUTH_HEIGHT + 0.1, SNOW, Vector3(side * 2.75, 0.0, FRONT + 2.6), 12)
		for tooth: int in 2:
			_cone(0.42, 0.05, -0.1, 1.3 - tooth * 0.25, SNOW, Vector3(side * (3.3 + tooth * 0.9), 0.0, FRONT + 3.2 - tooth * 1.3), 10)
	# The upper jaw, up to the snout and the forehead.
	_box(Vector3(HALF_WIDTH * 2.0, 3.0, length - 0.4), Vector3(0.0, MOUTH_HEIGHT + 1.5, 0.0), WALL)
	_cone(5.4, 3.9, MOUTH_HEIGHT + 0.02, MOUTH_HEIGHT + 2.1, STONE, Vector3(0.0, 0.0, FRONT - 0.4), 24)
	_cone(5.46, 5.4, MOUTH_HEIGHT - 0.3, MOUTH_HEIGHT + 0.3, FADED_RED, Vector3(0.0, 0.0, FRONT - 0.42), 24)
	_box(Vector3(7.0, 1.6, 8.0), Vector3(0.0, MOUTH_HEIGHT + 3.6, -0.8), WALL)
	_box(Vector3(2.2, 1.0, 3.0), Vector3(0.0, MOUTH_HEIGHT + 3.2, 4.0), GOLD)
	_ball(1.0, Vector3(0.0, MOUTH_HEIGHT + 3.8, 4.6), JEWEL)


## A fan of stone feathers.
func _build_crest() -> void:
	for feather: int in 9:
		if feather == 7:
			continue  # it broke off
		var turn: float = (feather - 4) * 0.33
		var reach: float = 7.2 - absf(feather - 4.0) * 0.45
		var out := Vector3(sin(turn), cos(turn), 0.0)
		var lean := Basis(Vector3.RIGHT, -0.28) * Basis(Vector3.FORWARD, turn)
		var foot := Vector3(0.0, 6.4, -3.6 - (feather % 2) * 0.12)
		_box(Vector3(1.9, reach, 0.7), foot + Basis(Vector3.RIGHT, -0.28) * out * (reach * 0.5 + 1.8), PAINTS[feather % 3], lean)
		_box(Vector3(0.5, reach * 0.8, 0.9), foot + Basis(Vector3.RIGHT, -0.28) * out * (reach * 0.5 + 1.6), STONE, lean)


## Out of the back of its head, around the nest, and down around the pillar.
func _build_body() -> void:
	var line := Curve3D.new()
	line.bake_interval = 0.5
	var places: Array[Vector3] = [Vector3(-4.2, 1.6, -3.0), Vector3(-5.6, 1.4, -6.0)]
	for i: int in 9:
		var turn: float = deg_to_rad(-30.0 + i * 30.0)
		places.append(NEST + Vector3(-cos(turn) * COIL_RADIUS, 1.0, -sin(turn) * COIL_RADIUS))
	# Now it's on the right side, on its way to the front.
	var spin: float = 0.0
	var up: float = -1.2
	while up > -depth * 0.55:
		places.append(PILLAR + Vector3(cos(spin) * 9.3, up, sin(spin) * 9.3))
		spin += TAU / 12.0
		up -= 1.95 if spin < TAU * 0.3 else 0.72
	for i: int in places.size():
		var before: Vector3 = places[maxi(i - 1, 0)]
		var after: Vector3 = places[mini(i + 1, places.size() - 1)]
		line.add_point(places[i], (before - after) / 6.0, (after - before) / 6.0)
	var total: float = line.get_baked_length()
	var rings: int = roundi(total / 0.9)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in rings:
		for corner: int in CORNERS:
			for at: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var along: float = total * (ring + at.x) / rings
				var middle: Vector3 = line.sample_baked(along)
				var ahead: Vector3 = (line.sample_baked(minf(along + 0.3, total)) - line.sample_baked(maxf(along - 0.3, 0.0))).normalized()
				var side: Vector3 = ahead.cross(Vector3.UP).normalized()
				var turn: float = TAU * (corner + at.y) / CORNERS
				var out: Vector3 = side * sin(turn) - side.cross(ahead) * cos(turn)
				surface.set_normal(out)
				surface.set_uv(Vector2(float(corner + at.y) / CORNERS, along))
				# It ends in a thin tail.
				surface.add_vertex(middle + out * BODY * clampf((total - along) / 16.0, 0.04, 1.0))
	surface.set_material(skin_material)
	var shape: ConcavePolygonShape3D = MeshBuilder.create_trimesh_shape([surface])
	_add_shape_and_mesh(shape, surface.commit(), Transform3D.IDENTITY)
