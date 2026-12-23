class_name TiltingPlatform
extends PlatformMotion
## Scripted rocking: tilts between -max_tilt and +max_tilt around one of its
## own axes on a fixed rhythm. Predictable, for timing challenges.
## (For a platform that tips under the ball's weight, see SeesawBoard.)

## Tilt axis in the platform's own space. BACK (Z) rocks left/right; RIGHT (X) rocks forward/back.
@export var tilt_axis: Vector3 = Vector3.BACK
## Largest tilt either way.
@export_range(0.0, 60.0, 0.5, "suffix:°") var max_tilt_degrees: float = 15.0
## One full rock (one side, the other side and back), including both pauses.
@export_range(0.2, 60.0, 0.1, "suffix:s") var cycle_duration: float = 4.0
## Hold time at each extreme.
@export_range(0.0, 30.0, 0.05, "suffix:s") var pause_duration: float = 0.5
@export var easing: PlatformMotion.Easing = PlatformMotion.Easing.SMOOTH


func _pose_at(time: float) -> Transform3D:
	var axis: Vector3 = tilt_axis.normalized() if not tilt_axis.is_zero_approx() else Vector3.BACK
	var progress: float = ping_pong(time, cycle_duration, pause_duration, easing, phase_offset)
	var angle: float = deg_to_rad(lerpf(-max_tilt_degrees, max_tilt_degrees, progress))
	return Transform3D(rest_transform.basis * Basis(axis, angle), rest_transform.origin)
