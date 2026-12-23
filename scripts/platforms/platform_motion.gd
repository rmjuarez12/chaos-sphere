class_name PlatformMotion
extends AnimatableBody3D
## Base for scripted moving platforms (rotating, sliding, rocking).
##
## The pose is computed from elapsed time every physics tick and applied with
## sync_to_physics, so the physics engine knows the platform's velocity and
## carries/pushes the ball through friction and contact, not by script.
## Subclasses only implement _pose_at(time).

enum Easing {
	LINEAR,  ## Constant speed between the ends.
	SMOOTH,  ## Eases in and out at each end.
}

## Shifts this platform's cycle so several platforms can move out of step (0..1 of a cycle).
@export_range(0.0, 1.0, 0.01) var phase_offset: float = 0.0

## Pose at scene start; all motion is relative to it (in the parent's space).
var rest_transform: Transform3D
var elapsed: float = 0.0


func _ready() -> void:
	sync_to_physics = true
	rest_transform = transform


func _physics_process(delta: float) -> void:
	elapsed += delta
	transform = _pose_at(elapsed)


## Override: the platform's transform (parent space) at the given time.
func _pose_at(_time: float) -> Transform3D:
	return rest_transform


## 0 -> 1 -> 0 back-and-forth with a pause at each end.
## Cycle: [pause at 0][travel to 1][pause at 1][travel to 0].
static func ping_pong(time: float, cycle_duration: float, pause_duration: float,
		easing: Easing, phase: float = 0.0) -> float:
	var cycle: float = maxf(cycle_duration, 0.01)
	var pause: float = clampf(pause_duration, 0.0, cycle * 0.5 - 0.005)
	var travel: float = (cycle - 2.0 * pause) * 0.5
	var t: float = fposmod(time + phase * cycle, cycle)
	var progress: float
	if t < pause:
		progress = 0.0
	elif t < pause + travel:
		progress = (t - pause) / travel
	elif t < 2.0 * pause + travel:
		progress = 1.0
	else:
		progress = 1.0 - (t - 2.0 * pause - travel) / travel
	if easing == Easing.SMOOTH:
		progress = smoothstep(0.0, 1.0, progress)
	return progress
