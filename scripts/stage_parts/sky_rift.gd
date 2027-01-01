class_name SkyRift
extends Node3D
## A hole torn in the sky of a world, with the next world behind it.
## It isn't there until open() lets it. Seen from +Z. Origin: its middle. Nothing in it is
## solid: keep it out of reach.

## What lies behind it.
enum View { FORTRESS, PEAKS, JUNGLE, VOLCANO }

## The sky in there, at the top and at the bottom.
const SKIES: Dictionary[View, Array] = {
	View.FORTRESS: [Color(0.1, 0.05, 0.22), Color(0.42, 0.22, 0.66)],
	View.PEAKS: [Color(0.14, 0.4, 0.82), Color(0.8, 0.925, 0.985)],
	View.JUNGLE: [Color(0.1, 0.42, 0.5), Color(0.75, 0.93, 0.7)],
	View.VOLCANO: [Color(0.16, 0.07, 0.16), Color(0.86, 0.34, 0.18)],
}
const PEAK: PackedScene = preload("res://scenes/stage_parts/snow_peak.tscn")
const TREE: PackedScene = preload("res://scenes/stage_parts/jungle_tree.tscn")
const GRASS: Material = preload("res://materials/stages/jungle_moss.tres")
const LAVA_ROCK: Material = preload("res://materials/stages/golem_cold.tres")
const LAVA: Material = preload("res://materials/stages/forge_glow.tres")
const SMOKE := Color(0.33, 0.2, 0.26)
const LIGHT: Material = SkyCrack.LIGHT
## Plain: lines between bricks would be all that's left of them this far away.
const STONE: Material = preload("res://materials/stages/fortress_stone.tres")
const CORNERS: int = 26

@export var view: View = View.FORTRESS
@export var size := Vector2(120.0, 78.0)
## How wide the light around it is.
@export_range(0.5, 20.0, 0.5, "suffix:m") var rim: float = 4.0
## Another number is another hole.
@export var rift_seed: int = 3

var _parts := Node3D.new()


func _ready() -> void:
	add_child(_parts)
	var random := RandomNumberGenerator.new()
	random.seed = rift_seed
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for i: int in CORNERS:
		var way := Vector2.from_angle(TAU * i / CORNERS)
		# Jagged, and pointed at both ends.
		var out: float = (0.5 if i % 2 == 0 else 0.42) * random.randf_range(0.93, 1.05) * (1.0 + 0.16 * pow(absf(way.x), 6.0))
		inner.append(way * size * out)
		outer.append(way * (size * out + Vector2.ONE * rim * random.randf_range(0.7, 1.4)))
	var night := StandardMaterial3D.new()
	night.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	night.vertex_color_use_as_albedo = true
	night.vertex_color_is_srgb = true
	_add_flat(outer, 0.0, LIGHT)
	_add_flat(inner, 0.5, night)
	for i: int in 6:
		var crack := SkyCrack.new()
		crack.length = size.x * random.randf_range(0.5, 0.8)
		crack.width = rim * 1.1
		crack.branches = 3
		crack.crack_seed = rift_seed + i
		var way := Vector2.from_angle(TAU * (i + 0.5) / 6.0)
		crack.position = Vector3(way.x * size.x * 0.62, way.y * size.y * 0.62, -0.5)
		crack.rotation.z = way.angle()
		_parts.add_child(crack)
	match view:
		View.FORTRESS:
			_build_fortress()
		View.PEAKS:
			_build_peaks()
		View.JUNGLE:
			_build_jungle()
		View.VOLCANO:
			_build_volcano()
	open(0.0)


## 0 = there's nothing, a bit more = a slit, 1 = wide open.
func open(share: float) -> void:
	visible = share > 0.0
	_parts.scale = Vector3(lerpf(0.55, 1.0, share), maxf(share, 0.01), 1.0)


## All around its middle.
func _add_flat(points: PackedVector2Array, forward: float, material: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in points.size():
		for point: Vector2 in [Vector2.ZERO, points[(i + 1) % points.size()], points[i]]:
			surface.set_normal(Vector3.BACK)
			surface.set_color((SKIES[view][1] as Color).lerp(SKIES[view][0], clampf(0.5 + point.y / size.y, 0.0, 1.0)))
			surface.add_vertex(Vector3(point.x, point.y, forward))
	surface.set_material(material)
	var instance := MeshInstance3D.new()
	instance.mesh = surface.commit()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts.add_child(instance)


## Its towers on a floating rock.
func _build_fortress() -> void:
	var unit: float = size.y * 0.5
	_add_rock(unit, STONE)
	for place: Vector4 in ChaosBall.TOWERS:
		var tower := ChaosBall.TOWER.instantiate() as CastleTower
		tower.radius = place.z * unit
		tower.height = place.w * unit
		tower.depth = 0.5
		tower.roof_height = place.z * unit * 2.0
		tower.window_rows = 2
		tower.surface_material = STONE
		tower.roof_material = ChaosBall.ROOF
		tower.window_material = ChaosBall.WINDOW
		tower.position = Vector3(place.x * unit, -unit * 0.37, (place.y + 0.8) * unit)
		_add_looks(tower)


## Floating mountains: place, radius and height of each, as shares of half the hole's height.
func _build_peaks() -> void:
	var unit: float = size.y * 0.5
	for place: Vector4 in [Vector4(0.05, 0.55, 0.4, 1.05), Vector4(-0.55, 0.75, 0.3, 0.7), Vector4(0.62, 0.8, 0.32, 0.78), Vector4(-0.2, 1.0, 0.2, 0.36), Vector4(0.34, 1.05, 0.17, 0.3)]:
		var peak := PEAK.instantiate() as SnowPeak
		peak.radius = place.z * unit
		peak.height = place.w * unit
		peak.depth = place.z * unit * 0.9
		peak.position = Vector3(place.x, -0.42, place.y) * unit
		_add_looks(peak)


## One giant tree among others.
func _build_jungle() -> void:
	var unit: float = size.y * 0.5
	_add_rock(unit, GRASS)
	for place: Vector4 in [Vector4(0.0, 0.55, 0.42, 0.72), Vector4(-0.5, 0.75, 0.27, 0.34), Vector4(0.52, 0.72, 0.28, 0.4), Vector4(-0.24, 1.15, 0.17, 0.16), Vector4(0.3, 1.2, 0.18, 0.2)]:
		var tree := TREE.instantiate() as JungleTree
		tree.radius = place.z * unit * 0.2
		tree.height = place.w * unit
		tree.depth = 0.5
		tree.crown_radius = place.z * unit
		tree.tree_seed = roundi(place.z * 100.0)
		tree.position = Vector3(place.x, -0.37, place.y) * unit
		_add_looks(tree)


## It smokes, and lava runs down its side.
func _build_volcano() -> void:
	var unit: float = size.y * 0.5
	var foot := Vector3(0.0, -0.5, 0.8) * unit
	_add_cone(foot + Vector3.UP * 0.45 * unit, 0.17 * unit, 0.85 * unit, 0.9 * unit, LAVA_ROCK)
	_add_cone(foot + Vector3.UP * 0.9 * unit, 0.13 * unit, 0.13 * unit, 0.03 * unit, LAVA)
	_add_cone(foot + Vector3.DOWN * 0.15 * unit, 0.85 * unit, 0.15 * unit, 0.3 * unit, LAVA_ROCK)
	# Down the slope: turn around the mountain, length and width.
	for stream: Vector3 in [Vector3(-0.35, 0.62, 0.09), Vector3(0.18, 0.85, 0.12), Vector3(0.72, 0.5, 0.08)]:
		var box := BoxMesh.new()
		box.size = Vector3(stream.z, stream.y, 0.03) * unit
		var lava: MeshInstance3D = _add_mesh(box, LAVA)
		var slope: float = atan2(0.68, 0.9)
		var middle: float = stream.y * 0.5
		lava.basis = Basis(Vector3.UP, stream.x) * Basis(Vector3.RIGHT, -slope)
		lava.position = foot + Basis(Vector3.UP, stream.x) * Vector3(0.0, 0.9 - middle * cos(slope), 0.17 + middle * sin(slope)) * unit
	var smoke := StandardMaterial3D.new()
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.albedo_color = SMOKE
	for puff: Vector3 in [Vector3(0.02, 1.0, 0.12), Vector3(0.12, 1.14, 0.16), Vector3(0.27, 1.26, 0.2), Vector3(0.48, 1.33, 0.17)]:
		var ball := SphereMesh.new()
		ball.radius = puff.z * unit
		ball.height = puff.z * unit * 2.0
		_add_mesh(ball, smoke).position = foot + Vector3(puff.x, puff.y, 0.0) * unit


## What it all stands on.
func _add_rock(unit: float, material: Material) -> void:
	_add_cone(Vector3(0.0, -unit * 0.55, unit * 0.8), unit * 0.78, unit * 0.1, unit * 0.36, material)


func _add_cone(middle: Vector3, top: float, bottom: float, height: float, material: Material) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = top
	cone.bottom_radius = bottom
	cone.height = height
	cone.radial_segments = 9
	_add_mesh(cone, material).position = middle


func _add_mesh(shape: PrimitiveMesh, material: Material) -> MeshInstance3D:
	shape.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts.add_child(instance)
	return instance


## Only how a stage part looks: solid parts can't be squeezed.
func _add_looks(part: Node3D) -> void:
	_parts.add_child(part)
	for node: Node in part.find_children("*", "MeshInstance3D", true, false):
		var look := node.duplicate() as MeshInstance3D
		look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		look.transform = part.transform * (node as MeshInstance3D).transform
		_parts.add_child(look)
	part.free()
