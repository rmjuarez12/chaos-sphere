@tool
class_name Drawbridge
extends PlateDriven
## Drawbridge of the fortress. While it's up it closes the gateway behind it; a
## PressurePlate lets it down. It never goes up with the ball on it.
## Origin: middle of its hinge, on the floor of the gateway. It lies toward +Z.

const WOOD: Material = preload("res://materials/stages/fortress_wood.tres")
const DARK_WOOD: Material = preload("res://materials/stages/fortress_wood_dark.tres")
const IRON: Material = preload("res://materials/stages/fortress_iron.tres")
const GOLD: Material = preload("res://materials/stages/fortress_gold.tres")
const RAISED: float = deg_to_rad(86.0)
const THICKNESS: float = 0.4

@export_range(2.0, 40.0, 0.1, "suffix:m") var length: float = 9.0:
	set(value):
		length = value
		queue_rebuild()
## Where the chains come out of the wall.
@export_range(1.0, 40.0, 0.1, "suffix:m") var chain_height: float = 7.4

var _chains: Array[MeshInstance3D] = []
var _above: Area3D


func _physics_process(delta: float) -> void:
	super(delta)
	_stretch_chains()


func _pose_at(share: float) -> Transform3D:
	return _rest * Transform3D(Basis(Vector3.RIGHT, -RAISED * (1.0 - smoothstep(0.0, 1.0, share))), Vector3.ZERO)


func _is_blocked() -> bool:
	return _has_ball(_above)


func _build() -> void:
	_add_solid(Vector3(width, THICKNESS, length), Vector3(0.0, -THICKNESS * 0.5, length * 0.5))
	var planks: int = maxi(3, roundi(length / 1.1))
	var plank: float = length / planks
	for i: int in planks:
		_add_mesh(Vector3(width - 0.5, THICKNESS, plank - 0.06), Vector3(0.0, -THICKNESS * 0.5, plank * (i + 0.5)), WOOD if i % 2 == 0 else DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		_add_mesh(Vector3(0.3, THICKNESS + 0.04, length), Vector3(side * (width * 0.5 - 0.15), -THICKNESS * 0.5, length * 0.5), GOLD)
	# Each across the middle of a plank, and clear of the edges, or they would flicker.
	for at: float in [plank * 1.5, length - plank * 1.5]:
		var band: MeshInstance3D = _add_mesh(Vector3(width - 0.7, THICKNESS * 0.5, 0.5), Vector3(0.0, -THICKNESS, at), IRON)
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # so thin that it would only be stripes
	_above = _create_area(Vector3(width, 2.4, length))
	_add_fixed(_above, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, length * 0.5)))
	_chains.clear()
	var holder := Node3D.new()
	holder.name = "Chains"
	_add_generated(holder)
	for _i in 2:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.07
		mesh.bottom_radius = 0.07
		mesh.height = 1.0
		mesh.radial_segments = 6
		mesh.rings = 0
		mesh.material = IRON
		var chain := MeshInstance3D.new()
		chain.mesh = mesh
		chain.top_level = true
		chain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		holder.add_child(chain)
		_chains.append(chain)
	_stretch_chains()


func _stretch_chains() -> void:
	var fixed: Transform3D = (get_parent() as Node3D).global_transform * _rest if get_parent() is Node3D else _rest
	var here: Transform3D = (get_parent() as Node3D).global_transform * transform if get_parent() is Node3D else transform
	for i: int in 2:
		var side: float = (i * 2.0 - 1.0) * (width * 0.5 - 0.15)
		var from: Vector3 = fixed * Vector3(side, chain_height, -0.1)
		var to: Vector3 = here * Vector3(side, 0.0, length - 0.5)
		var way: Vector3 = to - from
		var turn := Basis(Quaternion(Vector3.UP, way.normalized())) if way.normalized().dot(Vector3.UP) > -0.999 else Basis(Vector3.RIGHT, PI)
		_chains[i].global_transform = Transform3D(turn * Basis.from_scale(Vector3(1.0, maxf(way.length(), 0.05), 1.0)), (from + to) * 0.5)
