class_name BendLine
extends RefCounted
## The middle line of something long that can bend, like a river: straight, or
## along an arc. It starts at the origin and runs toward -Z, like NarrowBridge.


## Pose after `distance` along it, with -Z the way it runs. Positive degrees turn right.
static func get_pose(length: float, turn_degrees: float, distance: float) -> Transform3D:
	if is_zero_approx(turn_degrees):
		return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -distance))
	var side: float = signf(turn_degrees)
	var radius: float = length / absf(deg_to_rad(turn_degrees))
	var angle: float = distance / radius
	var point: Vector3 = Vector3(side * radius, 0.0, 0.0) + Vector3(-side * cos(angle), 0.0, -sin(angle)) * radius
	return Transform3D(Basis(Vector3.UP, -side * angle), point)


## Where a place is, as seen from it: x = how far to its right, y = how far along it.
static func locate(length: float, turn_degrees: float, place: Vector3) -> Vector2:
	if is_zero_approx(turn_degrees):
		return Vector2(place.x, -place.z)
	var side: float = signf(turn_degrees)
	var radius: float = length / absf(deg_to_rad(turn_degrees))
	var from_middle := Vector2(place.x - side * radius, -place.z)
	return Vector2(side * (radius - from_middle.length()), atan2(from_middle.y, -side * from_middle.x) * radius)
