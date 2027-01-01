class_name ChaosBall
extends Node3D
## The Chaos Ball seen from the outside: a huge ball of glass with a night of its own
## inside, and the Warden's fortress in the middle of it. It cracks, and breaks to pieces.
## Origin: its middle.

const SHELL_SHADER: Shader = preload("res://materials/ball_shell.gdshader")
const CRACK_SHADER: Shader = preload("res://materials/sphere_crack.gdshader")
const TOWER: PackedScene = preload("res://scenes/stage_parts/castle_tower.tscn")
const BRICK: Material = preload("res://materials/stages/fortress_brick.tres")
const ROOF: Material = preload("res://materials/stages/fortress_roof.tres")
const WINDOW: Material = preload("res://materials/stages/fortress_window.tres")
const TINT := Color(0.42, 0.18, 0.85)
const SECOND_TINT := Color(0.72, 0.5, 1.0)
const NIGHT := Color(0.13, 0.06, 0.27)
const MAIN_CRACKS: int = 9
## How far around the ball they go, in radians.
const CRACK_REACH: float = 2.3
## The fortress inside: place, radius and height of each tower, as shares of the radius.
const TOWERS: Array[Vector4] = [Vector4(0.0, 0.0, 0.15, 0.62), Vector4(-0.32, 0.12, 0.11, 0.34), Vector4(0.33, 0.1, 0.11, 0.4),
	Vector4(-0.16, 0.36, 0.09, 0.2), Vector4(0.17, 0.38, 0.09, 0.16), Vector4(0.52, -0.1, 0.08, 0.2), Vector4(-0.52, -0.08, 0.08, 0.24)]

@export_range(1.0, 50.0, 0.5, "suffix:m") var radius: float = 9.0
## How deep it lies in the ground.
@export_range(0.0, 10.0, 0.1, "suffix:m") var sunk: float = 0.6
## Where the cracks come from.
@export var crack_direction := Vector3(0.18, 0.6, 0.78)

var _whole := Node3D.new()
var _glass := ShaderMaterial.new()
var _cracks := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _shards := ShardBurst.new()
var _eyes := Node3D.new()


func _ready() -> void:
	add_child(_whole)
	_glass.shader = SHELL_SHADER
	_glass.set_shader_parameter(&"second_color", SECOND_TINT)
	_glass.set_shader_parameter(&"center_alpha", 0.2)
	_glass.set_shader_parameter(&"edge_alpha", 0.9)
	_glass.set_shader_parameter(&"ink_width", 0.008)
	_glass.set_shader_parameter(&"glint_size", 0.12)
	_add_sphere(radius, _glass).rotation = Vector3(0.25, 0.0, 0.3)
	var night := StandardMaterial3D.new()
	night.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	night.albedo_color = NIGHT
	night.cull_mode = BaseMaterial3D.CULL_FRONT
	_add_sphere(radius * 0.985, night)
	_build_fortress()
	_cracks.shader = CRACK_SHADER
	var lines := MeshInstance3D.new()
	lines.mesh = _create_cracks()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_whole.add_child(lines)
	_light.light_color = Color(0.85, 0.65, 1.0)
	_light.omni_range = radius * 4.0
	add_child(_light)
	add_child(_shards)
	_shards.setup(radius, 260, radius * 1.5, radius * 1.5, sunk - radius, radius * 1.5, 4)
	_build_eyes()
	show_cracks(0.0, 0.0)


## `share`: how far the cracks have come. `heat`: 1 = it's about to break.
func show_cracks(share: float, heat: float) -> void:
	_whole.show()
	_shards.set_age(-1.0)
	_cracks.set_shader_parameter(&"progress", share)
	_glass.set_shader_parameter(&"tint", TINT.lerp(Color(0.95, 0.85, 1.0), heat))
	_glass.set_shader_parameter(&"center_alpha", lerpf(0.2, 0.85, heat * heat))
	_light.light_energy = 1.5 * share + 5.0 * heat


## Before anything went wrong with it. `size`: 1 = its full size. `eyes`: how far they're
## open; they look toward its +Z. `glow`: how brightly it lights up what's around it.
func show_awake(size: float, eyes: float, glow: float) -> void:
	show_cracks(0.0, 0.0)
	scale = Vector3.ONE * size
	_eyes.visible = eyes > 0.0
	_eyes.scale = Vector3(1.0, maxf(eyes, 0.01), 1.0)
	_glass.set_shader_parameter(&"ink_width", lerpf(0.03, 0.008, size))
	_light.omni_range = lerpf(3.0, radius * 4.0, size)
	_light.light_energy = glow


## Seconds since it broke.
func show_broken(age: float) -> void:
	_whole.hide()
	_shards.set_age(age)
	_light.light_energy = 6.0 * maxf(1.0 - age, 0.0)


func _add_sphere(size: float, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 96
	mesh.rings = 48
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_whole.add_child(instance)
	return instance


## Two angry ones, in front of the fortress.
func _build_eyes() -> void:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.07, 0.0)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: float in [-1.0, 1.0]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		# From the inner corner to the outer one, which is higher.
		var corners: Array[Vector2] = [Vector2(0.1, 0.0), Vector2(0.3, 0.13), Vector2(0.46, 0.24), Vector2(0.43, 0.08), Vector2(0.31, -0.04), Vector2(0.18, -0.06)]
		for i: int in corners.size() - 2:
			for corner: Vector2 in [corners[0], corners[i + 1], corners[i + 2]]:
				surface.set_normal(Vector3.BACK)
				surface.add_vertex(Vector3(corner.x * side, corner.y, 0.0) * radius)
		surface.set_material(glow)
		var eye := MeshInstance3D.new()
		eye.mesh = surface.commit()
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_eyes.add_child(eye)
	_eyes.position = Vector3(0.0, 0.2, 0.76) * radius
	_eyes.hide()
	_whole.add_child(_eyes)


## On a rock that fills the bottom of the ball.
func _build_fortress() -> void:
	var rock := CylinderMesh.new()
	rock.top_radius = radius * 0.72
	rock.bottom_radius = radius * 0.3
	rock.height = radius * 0.4
	rock.radial_segments = 9
	rock.material = BRICK
	var ground := MeshInstance3D.new()
	ground.mesh = rock
	ground.position.y = -radius * 0.55
	_whole.add_child(ground)
	for place: Vector4 in TOWERS:
		var tower := TOWER.instantiate() as CastleTower
		tower.radius = place.z * radius
		tower.height = place.w * radius
		tower.depth = 0.5
		tower.roof_height = place.z * radius * 2.0
		tower.window_rows = 2
		tower.surface_material = BRICK
		tower.roof_material = ROOF
		tower.window_material = WINDOW
		tower.position = Vector3(place.x, -0.35, place.y) * radius
		_whole.add_child(tower)


## Jagged lines from one place on the ball to all sides, with branches.
func _create_cracks() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in MAIN_CRACKS:
		var turn: float = TAU * (i + random.randf_range(-0.25, 0.25)) / MAIN_CRACKS
		var reach: float = CRACK_REACH * random.randf_range(0.6, 1.0)
		var line: PackedVector2Array = _walk(Vector2.ZERO, Vector2.from_angle(turn), reach, 16, random)
		_add_line(surface, line, radius * 0.03)
		for side: float in [-1.0, 1.0]:
			var from: Vector2 = line[4 + random.randi() % 7]
			_add_line(surface, _walk(from, Vector2.from_angle(turn + side * random.randf_range(0.5, 0.9)), reach * 0.3, 6, random), radius * 0.016)
	surface.set_material(_cracks)
	return surface.commit()


## On a map of the ball: the distance from the middle is how far around the ball it is.
func _walk(from: Vector2, way: Vector2, length: float, steps: int, random: RandomNumberGenerator) -> PackedVector2Array:
	var points := PackedVector2Array([from])
	for i: int in steps:
		points.append(from + way * length * (i + 1.0) / steps + way.orthogonal() * random.randf_range(-0.07, 0.07))
	return points


func _add_line(surface: SurfaceTool, points: PackedVector2Array, width: float) -> void:
	var last: int = points.size() - 1
	for i: int in last:
		var corners: Array[Vector3] = []
		var shares: Array[float] = []
		for k: int in [i, i + 1]:
			var aside: Vector2 = (points[mini(k + 1, last)] - points[maxi(k - 1, 0)]).normalized().orthogonal()
			var half: float = width / radius * (1.0 - float(k) / last)
			corners.append(_to_ball(points[k] + aside * half))
			corners.append(_to_ball(points[k] - aside * half))
			shares.append(points[k].length() / CRACK_REACH)
		for index: int in [0, 1, 2, 1, 3, 2]:
			surface.set_uv(Vector2(shares[index / 2], 0.0))
			surface.set_normal(corners[index].normalized())
			surface.add_vertex(corners[index])


func _to_ball(point: Vector2) -> Vector3:
	var around: float = point.length()
	var from: Basis = Basis(Quaternion(Vector3.UP, crack_direction.normalized()))
	var flat := Vector3(point.x, 0.0, point.y).normalized() if around > 0.0 else Vector3.ZERO
	return from * (Vector3.UP * cos(around) + flat * sin(around)) * radius * 1.006
