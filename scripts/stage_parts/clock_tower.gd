@tool
class_name ClockTower
extends StagePiece
## Clock tower that floats in the sky: walls with windows, a face on each side, a
## belfry and a pointed roof. Solid all over: nobody flies through it.
## Origin: its middle, at the height of the path that leads past it.

@export_range(2.0, 60.0, 0.1, "suffix:m") var width: float = 8.0:
	set(value):
		width = value
		queue_rebuild()
## How far its walls go up, and down below the path.
@export_range(1.0, 200.0, 0.5, "suffix:m") var height: float = 14.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 200.0, 0.5, "suffix:m") var depth: float = 5.0:
	set(value):
		depth = value
		queue_rebuild()
## Without the point below, for one that stands on something.
@export var floats: bool = true:
	set(value):
		floats = value
		queue_rebuild()
@export var trim_material: Material = preload("res://materials/stages/clock_brass.tres")
@export var roof_material: Material = preload("res://materials/stages/clock_roof.tres")
@export var face_material: Material = preload("res://materials/stages/clock_face.tres")
@export var bell_material: Material = preload("res://materials/stages/clock_copper.tres")


func _build() -> void:
	var ledge: float = width * 0.07
	_block(width, -depth, height, _material())
	# Its foot, and the point below that it floats on.
	_block(width + ledge * 3.0, -depth - ledge * 2.0, -depth, trim_material)
	if floats:
		_spike(width * 0.62, width * 0.9, -depth - ledge * 2.0, true, roof_material)
	_block(width + ledge * 2.0, -ledge, ledge, trim_material)
	# The part with the faces is a bit wider than what's below.
	var face_part: float = width * 1.14
	_block(face_part + ledge * 2.0, height, height + ledge, trim_material)
	var up: float = height + ledge
	_block(face_part, up, up + face_part, _material()).set_instance_shader_parameter(&"windows", 0.0)
	for side: int in 4:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, side * PI * 0.5)
		var pose := Transform3D(Basis(Vector3.UP.cross(out), out, Vector3.DOWN), out * face_part * 0.5 + Vector3.UP * (up + face_part * 0.5))
		var face: MeshInstance3D = _add_cylinder(face_part * 0.43, width * 0.12, pose, face_material)
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	up += face_part
	_block(face_part + ledge * 3.0, up, up + ledge * 1.5, trim_material)
	up += ledge * 1.5
	# The belfry: a pillar on each corner and a bell in between.
	var open: float = width * 0.55
	for corner: Vector3 in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)] as Array[Vector3]:
		_no_shadow(_add_cylinder(width * 0.06, open, Transform3D(Basis.IDENTITY, corner * width * 0.4 + Vector3.UP * (up + open * 0.5)), trim_material))
		_spike(width * 0.1, width * 0.35, up + open + ledge * 2.0, false, trim_material, corner * width * 0.52)
	var bell: MeshInstance3D = _add_cylinder(width * 0.2, open * 0.6, Transform3D(Basis.IDENTITY, Vector3.UP * (up + open * 0.6)), bell_material)
	(bell.mesh as CylinderMesh).top_radius = width * 0.1
	_no_shadow(bell)
	up += open
	_block(face_part + ledge * 3.0, up, up + ledge * 2.0, trim_material)
	up += ledge * 2.0
	_spike(face_part * 0.62, width * 1.15, up, false, roof_material)
	up += width * 1.15
	_no_shadow(_add_cylinder(width * 0.025, width * 0.4, Transform3D(Basis.IDENTITY, Vector3.UP * (up + width * 0.1)), trim_material))


func _block(wide: float, from: float, to: float, material: Material) -> MeshInstance3D:
	var block: MeshInstance3D = _add_box(Vector3(wide, to - from, wide), Transform3D(Basis.IDENTITY, Vector3.UP * (from + to) * 0.5), material)
	_no_shadow(block)
	return block


## A pyramid that starts at this height and points up, or down.
func _spike(half: float, tall: float, from: float, is_down: bool, material: Material, at := Vector3.ZERO) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 4
	mesh.rings = 0
	mesh.height = tall
	mesh.top_radius = half * 1.414 if is_down else 0.0
	mesh.bottom_radius = 0.0 if is_down else half * 1.414
	mesh.material = material
	var middle: float = from + tall * (-0.5 if is_down else 0.5)
	_no_shadow(_add_shape_and_mesh(MeshBuilder.create_convex_shape(mesh), mesh, Transform3D(Basis(Vector3.UP, PI * 0.25), at + Vector3.UP * middle)))


## No shadow: it's so tall that half of the stage would lie in the dark.
func _no_shadow(part: MeshInstance3D) -> void:
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _default_material() -> Material:
	return preload("res://materials/stages/clock_wall.tres")
