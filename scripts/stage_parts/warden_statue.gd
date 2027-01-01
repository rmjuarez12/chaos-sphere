@tool
class_name WardenStatue
extends FortressPiece
## Statue of the Warden, who made the Chaos Sphere: a giant suit of armor that leans on
## its sword, with violet light behind the visor.
## Looks toward +Z. Origin: middle of the plinth's top, which goes down by `depth`.

## Of the armor on the plinth, for a height of 10.
const SIZE: float = 0.88
const SWORD_LENGTH: float = 0.68

@export_range(2.0, 60.0, 0.5, "suffix:m") var height: float = 9.0:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.0, 80.0, 0.5, "suffix:m") var depth: float = 1.0:
	set(value):
		depth = value
		queue_rebuild()


func _build() -> void:
	# Made for a height of 10.
	var s: float = height / 10.0
	if depth > 0.0:
		_box(Vector3(5.4 * s, depth, 5.2 * s), Vector3(0.0, -depth * 0.5, 0.5 * s), BRICK)
	_box(Vector3(6.0, 0.5, 5.8) * s, Vector3(0.0, 0.25, 0.5) * s, STONE)
	var body := WardenBody.new()
	body.mood = WardenBody.Mood.ANGRY
	body.position.y = 0.5 * s
	body.scale = Vector3.ONE * s * SIZE
	_add_generated(body)
	body.take_pose(WardenPose.guarding(), Vector2(0.0, 12.0))
	# Into the plinth, but not out of it again.
	body.sword.basis = body.sword.basis * Basis.from_scale(Vector3(1.0, 1.0, SWORD_LENGTH))
	var place := Transform3D(Basis.from_scale(Vector3.ONE * s * SIZE), body.position)
	for side: float in [-1.0, 1.0]:
		_add_solid(place, 0.95, Vector3(side * 1.3, 0.0, 0.3), Vector3(side * 0.9, 4.2, 0.1))
		_add_solid(place, 1.15, Vector3(side * 2.3, 6.2, 0.2), Vector3(side * 2.3, 7.6, 0.2))
		_add_solid(place, 0.85, Vector3(side * 2.5, 5.6, 1.0), Vector3(0.0, 6.2, 2.9))
	_add_solid(place, 1.75, Vector3(0.0, 3.6, 0.0), Vector3(0.0, 7.0, 0.1))
	_add_solid(place, 1.6, Vector3(0.0, 8.4, 0.4), Vector3(0.0, 9.6, 0.4))
	_add_solid(place, 0.5, Vector3(0.0, 0.0, 3.0), Vector3(0.0, 6.0, 3.0))


## Something upright, as round as the armor there, from one place to another.
func _add_solid(place: Transform3D, radius: float, from: Vector3, to: Vector3) -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius * place.basis.y.length()
	capsule.height = (place * from).distance_to(place * to) + capsule.radius * 2.0
	var solid := CollisionShape3D.new()
	solid.shape = capsule
	solid.transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), place * ((from + to) * 0.5))
	_add_generated(solid)
