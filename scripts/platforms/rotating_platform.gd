class_name RotatingPlatform
extends PlatformMotion
## Spins continuously around one of its own axes: turntables (UP),
## windmills/rolling logs (RIGHT or BACK).

## Rotation axis in the platform's own space.
@export var rotation_axis: Vector3 = Vector3.UP
## Spin speed. Negative spins the other way.
@export_range(-360.0, 360.0, 1.0, "suffix:°/s") var degrees_per_second: float = 30.0


func _pose_at(time: float) -> Transform3D:
	var axis: Vector3 = rotation_axis.normalized() if not rotation_axis.is_zero_approx() else Vector3.UP
	var angle: float = deg_to_rad(degrees_per_second) * time + phase_offset * TAU
	return Transform3D(rest_transform.basis * Basis(axis, angle), rest_transform.origin)
