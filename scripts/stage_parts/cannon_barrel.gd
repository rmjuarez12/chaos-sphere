class_name CannonBarrel
extends Node3D
## The look of a cannon's barrel, for FortressCannon and BallCannon: really hollow, with
## golden bands. Only for looks. It points toward -Z and turns around its origin.

const IRON: Material = preload("res://materials/stages/warden_steel.tres")
const GOLD: Material = preload("res://materials/stages/fortress_gold.tres")
const DARK: Material = preload("res://materials/stages/fortress_iron.tres")

const SIDES: int = 20

var _smoke: CPUParticles3D


## `muzzle` is how far the mouth is ahead of the origin, `tail` how far it goes back.
static func create(muzzle: float, tail: float, outer: float, inner: float) -> CannonBarrel:
	var barrel := CannonBarrel.new()
	barrel._build(muzzle, tail, outer, inner)
	return barrel


## A burst of smoke from the mouth.
func puff() -> void:
	_smoke.restart()


func _build(muzzle: float, tail: float, outer: float, inner: float) -> void:
	var outside: CylinderMesh = _tube(outer * 0.94, outer * 1.12, muzzle + tail, IRON)
	outside.cap_top = false
	_add(outside, (tail - muzzle) * 0.5)
	var inside: CylinderMesh = _tube(inner, inner, muzzle + tail * 0.6, DARK)
	inside.flip_faces = true
	inside.cap_top = false
	_add(inside, (tail * 0.6 - muzzle) * 0.5)
	for band: Array in [[-muzzle + 0.14 * outer, 1.14, 0.3], [-muzzle * 0.45, 1.1, 0.2], [tail * 0.35, 1.2, 0.26]]:
		var ring := TorusMesh.new()
		ring.inner_radius = (inner if band[0] < -muzzle * 0.8 else outer * 0.8)
		ring.outer_radius = outer * band[1]
		ring.rings = SIDES
		ring.ring_segments = 8
		ring.material = GOLD
		_add(ring, band[0])
	var knob := SphereMesh.new()
	knob.radius = outer * 0.42
	knob.height = outer * 0.84
	knob.radial_segments = 12
	knob.rings = 6
	knob.material = GOLD
	_add(knob, tail + outer * 0.2)
	_smoke = CPUParticles3D.new()
	_smoke.emitting = false
	_smoke.one_shot = true
	_smoke.amount = 14
	_smoke.lifetime = 0.8
	_smoke.explosiveness = 0.95
	_smoke.local_coords = false
	_smoke.direction = Vector3.FORWARD
	_smoke.spread = 24.0
	_smoke.gravity = Vector3.UP * 1.5
	_smoke.initial_velocity_min = outer * 4.0
	_smoke.initial_velocity_max = outer * 11.0
	_smoke.damping_min = 8.0
	_smoke.damping_max = 14.0
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = outer * 0.6
	puff_mesh.height = outer * 1.2
	puff_mesh.radial_segments = 10
	puff_mesh.rings = 5
	puff_mesh.material = preload("res://materials/cannon_smoke.tres")
	_smoke.mesh = puff_mesh
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.5))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	_smoke.scale_amount_curve = shrink
	_smoke.position = Vector3.FORWARD * muzzle
	add_child(_smoke)


func _tube(top: float, bottom: float, length: float, material: Material) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = length
	mesh.radial_segments = SIDES
	mesh.rings = 0
	mesh.material = material
	return mesh


## With its top toward the mouth.
func _add(mesh: Mesh, along: float) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.BACK * along)
	add_child(instance)
