class_name OscillatingPlatform
extends PlatformMotion
## Moves back and forth between its start position and start + travel_offset:
## side to side, forward/back, up and down (elevators), or any diagonal.

## Far end of the motion relative to the start position, in the parent's space.
## e.g. (6, 0, 0) slides 6 m sideways, (0, 3, 0) lifts 3 m.
@export var travel_offset: Vector3 = Vector3(6.0, 0.0, 0.0)
## One full there-and-back trip, including both pauses.
@export_range(0.2, 60.0, 0.1, "suffix:s") var cycle_duration: float = 5.0
## Wait time at each end.
@export_range(0.0, 30.0, 0.05, "suffix:s") var pause_duration: float = 0.5
@export var easing: PlatformMotion.Easing = PlatformMotion.Easing.SMOOTH


func _pose_at(time: float) -> Transform3D:
	var progress: float = ping_pong(time, cycle_duration, pause_duration, easing, phase_offset)
	return Transform3D(rest_transform.basis, rest_transform.origin + travel_offset * progress)
