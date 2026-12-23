@tool
class_name StagePiece
extends StaticBody3D
## Base for resizable static stage pieces (slopes, rails, bridges, bumpers).
##
## A subclass describes its geometry in _build() with _add_box() / _add_cylinder().
## The collision shapes and meshes are generated as unsaved child nodes, so
## changing a size in the inspector updates collision and visuals together and
## the .tscn only stores the exported numbers.
##
## Convention for pieces you walk along (slope, bridge, rail): the origin is the
## middle of the start edge's top-or-bottom line, and the piece runs toward -Z
## (Godot's "forward"), so pieces chain by placing the next one at the end.

## Physics layer for solid stage geometry (the ball's mask scans it).
const STAGE_LAYER: int = 2

## Material for the piece. Leave empty for the piece's default look.
@export var surface_material: Material:
	set(value):
		surface_material = value
		queue_rebuild()

## How the piece feels to the ball, e.g. slick ice. Empty = plain stone.
@export var floor_surface: FloorSurface:
	set(value):
		floor_surface = value
		queue_rebuild()

var _generated_nodes: Array[Node] = []
var _rebuild_queued: bool = false


func _init() -> void:
	# Defaults only: values saved in a scene are applied after _init and win.
	collision_layer = STAGE_LAYER
	collision_mask = 0


func _ready() -> void:
	_rebuild()


## Regenerates the geometry at the end of the frame (batches several changes).
func queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for node: Node in _generated_nodes:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	_generated_nodes.clear()
	_build()


## Override: create this piece's shapes and meshes.
func _build() -> void:
	pass


## Override: material used when surface_material is empty.
func _default_material() -> Material:
	return null


func _material() -> Material:
	if surface_material != null:
		return surface_material
	if floor_surface != null and floor_surface.material != null:
		return floor_surface.material
	return _default_material()


## Adds a solid box (collision + mesh) centred at local_transform.
## Its materials can draw borders: they get the size as "half_size".
func _add_box(size: Vector3, local_transform: Transform3D, material: Material = null) -> MeshInstance3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material if material != null else _material()
	var mesh_instance: MeshInstance3D = _add_shape_and_mesh(shape, mesh, local_transform)
	mesh_instance.set_instance_shader_parameter(&"half_size", size * 0.5)
	return mesh_instance


## Adds a box that belongs to a floor: with icicles, if the stage's look has them.
func _add_floor_box(size: Vector3, local_transform: Transform3D) -> MeshInstance3D:
	var look := StageLook.of(self)
	if look != null and look.icicle_material != null:
		var fringe: MultiMeshInstance3D = IcicleFringe.create(size, look.icicle_material)
		fringe.transform = local_transform
		_add_generated(fringe)
	return _add_box(size, local_transform)


## Adds a solid upright cylinder (collision + mesh) centred at local_transform.
func _add_cylinder(radius: float, height: float, local_transform: Transform3D,
		material: Material = null) -> MeshInstance3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = material if material != null else _material()
	return _add_shape_and_mesh(shape, mesh, local_transform)


## Adds an unsaved child that the next rebuild removes again.
func _add_generated(node: Node) -> void:
	add_child(node)
	_generated_nodes.append(node)


func _add_shape_and_mesh(shape: Shape3D, mesh: Mesh, local_transform: Transform3D) -> MeshInstance3D:
	var collision_shape := CollisionShape3D.new()
	collision_shape.shape = shape
	collision_shape.transform = local_transform
	_add_generated(collision_shape)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.transform = local_transform
	_add_generated(mesh_instance)
	return mesh_instance
