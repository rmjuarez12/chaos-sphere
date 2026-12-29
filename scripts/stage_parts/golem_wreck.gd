@tool
class_name GolemWreck
extends ForgePiece
## Cold remains of a golem that the smiths made before the one that still moves.
## Everything about it is rock without a glow. Faces +Z.

enum Pose {
	## Sunk to its waist, leaning back, with one hand on the ground.
	SLUMPED,
	## Only its forearm sticks out, with the fist at the top.
	ARM,
	## Only its head, lying askew.
	HEAD,
	## Without a head or a core, held by chains. Its left arm is planted in the
	## floor ahead of it: its flat top is a ramp up to the hole in its chest.
	UNFINISHED,
}

const COLD: Material = preload("res://materials/stages/golem_cold.tres")
const UPRIGHT := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
## Of the unfinished one, seen from its origin: where its arm starts on the floor
## and how high up it ends.
const RAMP_START: float = 17.4
const RAMP_TOP := Vector3(0.0, 3.2, 3.6)

@export var pose: Pose = Pose.SLUMPED:
	set(value):
		pose = value
		queue_rebuild()
@export_range(0.2, 3.0, 0.05) var scale_factor: float = 1.0:
	set(value):
		scale_factor = value
		queue_rebuild()


func _build() -> void:
	match pose:
		Pose.SLUMPED:
			var lean := Transform3D(Basis(Vector3.BACK, 0.16) * Basis(Vector3.RIGHT, -0.3), Vector3(0.0, -0.6, 0.0))
			_add_torso(lean, false)
			_add_head(lean * Transform3D(Basis(Vector3.BACK, 0.4) * Basis(Vector3.RIGHT, 0.5), Vector3(0.0, 7.1, 0.6)))
			_add_arm(Transform3D(Basis(Vector3.UP, -0.35) * Basis(Vector3.RIGHT, deg_to_rad(21.0)), Vector3(-5.6, 4.6, 1.4)))
			_add_arm(Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, deg_to_rad(38.0)), Vector3(4.8, 5.8, 0.4)))
		Pose.ARM:
			_add_arm(Transform3D(Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, deg_to_rad(-72.0)), Vector3(0.0, -6.0, 0.0)))
		Pose.HEAD:
			_add_head(Transform3D(Basis(Vector3.BACK, 0.45) * Basis(Vector3.RIGHT, -0.3), Vector3(0.0, -0.5, 0.0)))
		Pose.UNFINISHED:
			_add_torso(Transform3D.IDENTITY, true)
			_add_arm(Transform3D(Basis(Vector3.RIGHT, asin(RAMP_TOP.y / GolemArm.LENGTH)), RAMP_TOP))


func _add_torso(at: Transform3D, is_open: bool) -> void:
	_add_rock([Vector4(3.0, 2.2, 0.0, -5.0), Vector4(3.4, 2.7, 0.0, 0.0), Vector4(4.3, 3.1, 0.0, 4.2), Vector4(3.9, 3.0, 0.0, 7.4)], UPRIGHT, 0.0, 1, at)
	for side: float in [-1.0, 1.0]:
		_add_rock([Vector4(1.1, 1.1, 0.0, -1.9), Vector4(2.0, 1.9, 0.0, -0.6), Vector4(2.0, 1.9, 0.0, 0.7), Vector4(1.1, 1.1, 0.0, 1.8)],
			UPRIGHT, 0.12, 4 if side < 0.0 else 5, at * Transform3D(Basis.IDENTITY, Vector3(side * 4.9, 5.2, 0.0)))
	# The empty place of its core, between the plates.
	_cone_between(at * Vector3(0.0, 4.9, 2.2) * scale_factor, at * Vector3(0.0, 4.9, 3.12) * scale_factor, 1.35 * scale_factor, 1.35 * scale_factor, DARK, 16)
	var gap: float = 2.7 if is_open else 1.75
	for side: float in [-1.0, 1.0]:
		_add_rock([Vector4(0.86, 1.7, 0.0, -0.3), Vector4(0.7, 1.4, 0.0, 0.4)], Basis.IDENTITY, 0.1, 9 if side < 0.0 else 10, at * Transform3D(Basis.IDENTITY, Vector3(side * gap, 4.9, 3.2)))


func _add_head(at: Transform3D) -> void:
	_add_rock([Vector4(1.2, 1.1, 0.0, 0.0), Vector4(1.7, 1.45, 0.0, 0.9), Vector4(1.3, 1.1, 0.0, 2.3)], UPRIGHT, 0.1, 6, at)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.62, 0.3, 0.5) * scale_factor, at * Vector3(side * 0.65, 1.25, 1.3) * scale_factor, DARK, at.basis * Basis(Vector3.BACK, side * 0.26))


## Like a GolemArm: from the top of its elbow, toward +Z.
func _add_arm(at: Transform3D) -> void:
	var fist: float = GolemArm.LENGTH - GolemArm.FIST_LENGTH
	_add_rock([Vector4(1.2, 0.7, -0.7, 0.0), Vector4(1.5, 0.95, -0.95, 3.0), Vector4(1.5, 0.95, -0.95, fist + 1.0)], Basis.IDENTITY, 0.12, 3, at)
	_add_rock([Vector4(1.7, 1.1, -1.1, fist), Vector4(2.3, 1.5, -1.5, fist + 1.0), Vector4(2.3, 1.5, -1.5, GolemArm.LENGTH - 0.9), Vector4(1.9, 1.1, -1.1, GolemArm.LENGTH)],
		Basis.IDENTITY, 0.12, 8, at)


func _add_rock(outlines: Array[Vector4], axis: Basis, roughness: float, rock_seed: int, at: Transform3D) -> void:
	var sized: Array[Vector4] = []
	for outline: Vector4 in outlines:
		sized.append(outline * scale_factor)
	var rings: Array[PackedVector3Array] = RockHull.outline_corners(sized, axis, roughness, rock_seed)
	_add_shape_and_mesh(RockHull.create_shape(rings), RockHull.create_mesh(rings, COLD), Transform3D(at.basis, at.origin * scale_factor))
