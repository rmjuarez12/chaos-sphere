@tool
class_name ClockGate
extends StagePiece
## Gatehouse that a path runs through: two thick legs with a storey across them,
## as the foot of a ClockTower. Solid: the only way is through the opening.
## Origin: middle of the opening, at the height of the path, which runs along Z.

@export_range(2.0, 60.0, 0.1, "suffix:m") var opening_width: float = 12.8:
	set(value):
		opening_width = value
		queue_rebuild()
@export_range(2.0, 60.0, 0.1, "suffix:m") var opening_height: float = 7.0:
	set(value):
		opening_height = value
		queue_rebuild()
@export_range(1.0, 60.0, 0.1, "suffix:m") var leg_width: float = 4.5:
	set(value):
		leg_width = value
		queue_rebuild()
## Along the path.
@export_range(1.0, 60.0, 0.1, "suffix:m") var thickness: float = 8.0:
	set(value):
		thickness = value
		queue_rebuild()
## Of the storey across the opening.
@export_range(0.5, 60.0, 0.1, "suffix:m") var storey_height: float = 3.5:
	set(value):
		storey_height = value
		queue_rebuild()
## How far its legs go down below the path.
@export_range(0.0, 100.0, 0.5, "suffix:m") var depth: float = 4.0:
	set(value):
		depth = value
		queue_rebuild()
@export var trim_material: Material = preload("res://materials/stages/clock_brass.tres")
@export var roof_material: Material = preload("res://materials/stages/clock_roof.tres")
@export var light_material: Material = preload("res://materials/stages/clock_lamp.tres")


func _build() -> void:
	var out: float = (opening_width + leg_width) * 0.5
	var top: float = opening_height + storey_height
	for side: float in [-1.0, 1.0]:
		var at: float = side * out
		_block(Vector3(at, 0.0, 0.0), Vector2(leg_width, thickness), -depth, opening_height, _material())
		_block(Vector3(at, 0.0, 0.0), Vector2(leg_width + 0.8, thickness + 0.8), -depth - 0.8, -depth, trim_material)
		_point(Vector3(at, -depth - 0.8, 0.0), leg_width * 0.5, -leg_width * 1.3)
		# A turret over each leg.
		_block(Vector3(at, 0.0, 0.0), Vector2(leg_width * 0.8, leg_width * 0.8), top + 0.6, top + leg_width, _material())
		_block(Vector3(at, 0.0, 0.0), Vector2(leg_width, leg_width), top + leg_width, top + leg_width + 0.5, trim_material)
		_point(Vector3(at, top + leg_width + 0.5, 0.0), leg_width * 0.5, leg_width * 1.3)
		# Lamps on both sides of the way in.
		for front: float in [-1.0, 1.0]:
			_block(Vector3(at - side * leg_width * 0.22, 0.0, front * (thickness * 0.5 + 0.2)), Vector2(0.7, 0.7), opening_height * 0.6, opening_height * 0.6 + 1.1, light_material)
			_block(Vector3(at - side * leg_width * 0.22, 0.0, front * (thickness * 0.5 + 0.2)), Vector2(1.0, 1.0), opening_height * 0.6 + 1.1, opening_height * 0.6 + 1.4, trim_material)
	var wide: float = opening_width + leg_width * 2.0
	_block(Vector3.ZERO, Vector2(wide, thickness), opening_height, top, _material())
	_block(Vector3.ZERO, Vector2(wide + 0.8, thickness + 0.8), opening_height - 0.3, opening_height + 0.3, trim_material)
	_block(Vector3.ZERO, Vector2(wide + 0.8, thickness + 0.8), top, top + 0.6, trim_material)


func _block(at: Vector3, size: Vector2, from: float, to: float, material: Material) -> void:
	var block: MeshInstance3D = _add_box(Vector3(size.x, to - from, size.y), Transform3D(Basis.IDENTITY, at + Vector3.UP * (from + to) * 0.5), material)
	block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A pyramid on this spot; it points down when `tall` is negative.
func _point(at: Vector3, half: float, tall: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 4
	mesh.rings = 0
	mesh.height = absf(tall)
	mesh.top_radius = 0.0 if tall > 0.0 else half * 1.5
	mesh.bottom_radius = half * 1.5 if tall > 0.0 else 0.0
	mesh.material = roof_material
	_add_shape_and_mesh(MeshBuilder.create_convex_shape(mesh), mesh, Transform3D(Basis(Vector3.UP, PI * 0.25), at + Vector3.UP * tall * 0.5)) \
		.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _default_material() -> Material:
	return preload("res://materials/stages/clock_wall.tres")
