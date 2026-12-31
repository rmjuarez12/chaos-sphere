class_name SkyRift
extends Node3D
## A hole torn in the sky of a world, with the Warden's fortress in the night behind it.
## It isn't there until open() lets it. Seen from +Z. Origin: its middle. Nothing in it is
## solid: keep it out of reach.

const LIGHT: Material = SkyCrack.LIGHT
## Plain: lines between bricks would be all that's left of them this far away.
const STONE: Material = preload("res://materials/stages/fortress_stone.tres")
const CORNERS: int = 26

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
	_build_fortress()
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
			surface.set_color(Color(0.42, 0.22, 0.66).lerp(Color(0.1, 0.05, 0.22), clampf(0.5 + point.y / size.y, 0.0, 1.0)))
			surface.add_vertex(Vector3(point.x, point.y, forward))
	surface.set_material(material)
	var instance := MeshInstance3D.new()
	instance.mesh = surface.commit()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts.add_child(instance)


## Its towers on a floating rock. Only their looks: solid parts can't be squeezed.
func _build_fortress() -> void:
	var unit: float = size.y * 0.5
	var rock := CylinderMesh.new()
	rock.top_radius = unit * 0.78
	rock.bottom_radius = unit * 0.1
	rock.height = unit * 0.36
	rock.radial_segments = 9
	rock.material = STONE
	var ground := MeshInstance3D.new()
	ground.mesh = rock
	ground.position = Vector3(0.0, -unit * 0.55, unit * 0.8)
	_parts.add_child(ground)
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
		_parts.add_child(tower)
		for node: Node in tower.find_children("*", "MeshInstance3D", true, false):
			var look := node.duplicate() as MeshInstance3D
			look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			look.transform = tower.transform * (node as MeshInstance3D).transform
			_parts.add_child(look)
		tower.free()
