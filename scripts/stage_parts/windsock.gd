@tool
class_name Windsock
extends CampPiece
## Pole with a striped sock that shows what a gust is doing: it hangs down while
## the air is calm, flaps as the gust comes up and stands straight out in it.
## Goes outside a rail. Origin: middle, at the height of the floor.

const SOCK: Material = preload("res://materials/stages/windsock.tres")
const LENGTH: float = 1.9
const PARTS: int = 5

@export_range(0.5, 20.0, 0.1, "suffix:m") var height: float = 3.4:
	set(value):
		height = value
		queue_rebuild()
## How far its foot goes down along the side of the floor.
@export_range(0.0, 10.0, 0.05, "suffix:m") var depth: float = 1.0:
	set(value):
		depth = value
		queue_rebuild()
## The gust it shows.
@export var wind: WindZone

## 0 = hangs down, 1 = straight out.
var _lift: float = 0.0
var _time: float = 0.0
var _sock: Node3D


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or wind == null or _sock == null:
		return
	_time += delta
	var target: float = [0.06, 0.55, 1.0][wind.phase]
	_lift = lerpf(_lift, target, 1.0 - exp(-delta * 6.0))
	_pose()


func _build() -> void:
	_cone(0.12, 0.08, -depth, height, WOOD, Vector3.ZERO, 8)
	_ball(0.14, Vector3.UP * height, LIGHT)
	_sock = Node3D.new()
	_sock.name = "Sock"
	_sock.position = Vector3.UP * (height - 0.3)
	_add_generated(_sock)
	# A chain of short tubes, each on the end of the one before.
	var parent: Node3D = _sock
	for i: int in PARTS:
		var joint := Node3D.new()
		joint.name = "Joint%d" % i
		joint.position = Vector3.FORWARD * (LENGTH / PARTS if i > 0 else 0.14)
		parent.add_child(joint)
		var tube := CylinderMesh.new()
		tube.bottom_radius = lerpf(0.34, 0.17, float(i) / PARTS)
		tube.top_radius = lerpf(0.34, 0.17, float(i + 1) / PARTS)
		tube.height = LENGTH / PARTS * 1.3  # overlaps the next one where it bends
		tube.radial_segments = 12
		tube.rings = 0
		tube.cap_top = false
		tube.cap_bottom = false
		tube.material = SOCK
		var mesh := MeshInstance3D.new()
		mesh.mesh = tube
		mesh.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.FORWARD * LENGTH / PARTS * 0.5)
		joint.add_child(mesh)
		parent = joint
	_pose()


func _pose() -> void:
	var way: Vector3 = wind.get_wind_direction() if wind != null and wind.is_inside_tree() else -global_basis.z
	way = (way * Vector3(1.0, 0.0, 1.0)).normalized()
	if way.is_zero_approx():
		return
	_sock.global_basis = Basis.looking_at(way)
	var joint: Node3D = _sock.get_child(0)
	var flap: float = 0.09 + 0.16 * (1.0 - absf(_lift * 2.0 - 1.0))
	joint.rotation = Vector3(-(1.0 - _lift) * 1.35, 0.0, 0.0)
	for i: int in range(1, PARTS):
		joint = joint.get_node("Joint%d" % i)
		var wave: float = sin(_time * 11.0 - i * 1.1) * flap
		joint.rotation = Vector3(wave - (1.0 - _lift) * 0.04, wave * 0.6, 0.0)
