class_name WardenPose
extends RefCounted
## How a WardenBody holds itself. All of it is seen from the body, which looks toward
## local +Z and stands on the floor, 10 m tall.

## Of its hips.
var height: float = 4.3
var forward: float = 0.0
## Over its right foot (local +X).
var aside: float = 0.0
## In degrees. Positive = forward, to its left, toward its left (local -X).
var lean: float = 3.0
var twist: float = 0.0
var sway: float = 0.0
## Where its right hand holds the sword, and which way the blade points. They turn with
## `twist`. Here it lies on its shoulder, between the crown and the spike (test_fortress_05
## checks that it doesn't cut into the armor).
var hilt := Vector3(2.56, 7.71, 3.5)
var blade := Vector3(-0.09, 0.81, -0.58)
## Which way the flat of the blade faces, about: to the side = it cuts up and down, up = it
## lies on its side and cuts around. Turns with `twist` as well.
var flat := Vector3(0.773, -0.31, -0.554)
## 1 = its left hand holds the sword as well, 0 = it's here.
var grip: float = 0.0
var left_hand := Vector3(-2.9, 3.3, 0.9)
## How far each foot is in front of the hips, and above the floor: left, right.
var stride := Vector2(0.35, -0.35)
var step := Vector2.ZERO


static func create(values: Dictionary) -> WardenPose:
	var pose := WardenPose.new()
	for key: String in values:
		assert(key in pose, "WardenPose has no '%s'." % key)
		pose.set(key, values[key])
	return pose


static func between(from: WardenPose, to: WardenPose, share: float) -> WardenPose:
	var pose := WardenPose.new()
	pose.height = lerpf(from.height, to.height, share)
	pose.forward = lerpf(from.forward, to.forward, share)
	pose.aside = lerpf(from.aside, to.aside, share)
	pose.lean = lerpf(from.lean, to.lean, share)
	pose.twist = lerpf(from.twist, to.twist, share)
	pose.sway = lerpf(from.sway, to.sway, share)
	pose.hilt = from.hilt.lerp(to.hilt, share)
	pose.blade = _turn(from.blade.normalized(), to.blade.normalized(), share)
	# Both sides of the blade are the same, so it never turns further than it has to.
	var to_flat: Vector3 = to.flat.normalized()
	pose.flat = _turn(from.flat.normalized(), to_flat * (1.0 if from.flat.dot(to_flat) >= 0.0 else -1.0), share)
	pose.grip = lerpf(from.grip, to.grip, share)
	pose.left_hand = from.left_hand.lerp(to.left_hand, share)
	pose.stride = from.stride.lerp(to.stride, share)
	pose.step = from.step.lerp(to.step, share)
	return pose


## In a curve that bends toward `via`, so that a sword goes over its head and not through it.
static func curve(from: WardenPose, via: WardenPose, to: WardenPose, share: float) -> WardenPose:
	return between(between(from, via, share), between(via, to, share), share)


## Goes on the way it went from `before` to `after`, `times` as far.
func drift(before: WardenPose, after: WardenPose, times: float) -> void:
	for key: StringName in [&"height", &"forward", &"aside", &"lean", &"twist", &"sway", &"hilt", &"left_hand"] as Array[StringName]:
		set(key, get(key) + (after.get(key) - before.get(key)) * times)


## slerp() doesn't know which way around to go between opposite directions.
static func _turn(from: Vector3, to: Vector3, share: float) -> Vector3:
	if from.dot(to) < -0.999:
		from = (from + Vector3(0.05, 0.05, 0.0)).normalized()
	return from.slerp(to, share)


# ---- The ones it knows

## On its throne, with the sword leaning on its shoulder.
static func seated() -> WardenPose:
	return create({height = 2.95, forward = -0.9, lean = 6.0, hilt = Vector3(2.9, 4.54, 1.67), blade = Vector3(0.053, 0.984, 0.17), flat = Vector3(0.953, 0.0, -0.303),
		left_hand = Vector3(-2.9, 4.2, 1.2), stride = Vector2(2.25, 2.0)})


## Keeping watch, with both hands on the sword, whose tip is between its feet.
static func guarding() -> WardenPose:
	return create({lean = 4.0, hilt = Vector3(0.0, 5.9, 3.0), blade = Vector3.DOWN, flat = Vector3.BACK, grip = 1.0, stride = Vector2(0.1, 0.1)})


static func standing() -> WardenPose:
	return WardenPose.new()


## About to leap, with the sword still on its shoulder.
static func gathering() -> WardenPose:
	var pose: WardenPose = create({height = 3.0, lean = 28.0, left_hand = Vector3(-2.4, 2.6, 2.2)})
	var moved: Transform3D = WardenBody.get_torso_place(pose) * WardenBody.get_torso_place(standing()).affine_inverse()
	pose.hilt = moved * pose.hilt
	pose.blade = moved.basis * pose.blade
	pose.flat = moved.basis * pose.flat
	return pose


## Down on the floor after a leap.
static func crouching() -> WardenPose:
	return create({height = 3.0, lean = 28.0, hilt = Vector3(4.71, 2.73, -0.1), blade = Vector3(0.672, -0.075, -0.737), flat = Vector3(0.739, 0.0, 0.674),
		left_hand = Vector3(-2.4, 2.6, 2.2)})


static func roaring() -> WardenPose:
	return create({lean = -12.0, hilt = Vector3(3.6, 7.6, 0.8), blade = Vector3(0.35, 1.0, 0.0), flat = Vector3.BACK, left_hand = Vector3(-4.2, 6.6, 0.8),
		stride = Vector2(0.6, -0.6)})


## Bent back as far as it goes, just before the blow: the sword up beside its crown, and
## its other hand pointing at whoever it's for.
static func raised() -> WardenPose:
	return create({lean = -13.0, hilt = Vector3(2.9, 10.13, 0.56), blade = Vector3(-0.099, 0.743, -0.662), flat = Vector3(0.976, -0.058, -0.211),
		left_hand = Vector3(-2.5, 5.7, 3.3), stride = Vector2(-0.1, -1.0)})


## On the way up beside its head, and down from there.
static func hewing() -> WardenPose:
	return create({height = 4.4, forward = 0.2, lean = 4.0, hilt = Vector3(3.12, 9.29, 4.12), blade = Vector3(0.021, 0.972, 0.235), flat = Vector3.RIGHT,
		grip = 0.2, left_hand = Vector3(-2.2, 5.7, 3.6), stride = Vector2(0.9, -0.6)})


## Pulling the sword out, or up from low over the floor, on its way to the shoulder.
static func heaving() -> WardenPose:
	return create({height = 4.2, lean = -6.0, hilt = Vector3(1.6, 5.6, 4.0), blade = Vector3(0.3, 1.0, 0.45), flat = Vector3(0.818, 0.0, -0.575), grip = 0.4})


## The sword held out wide, on its way from low to high or back, around its shoulder.
static func hoisting() -> WardenPose:
	return create({hilt = Vector3(5.8, 7.6, 4.2), blade = Vector3(1.0, 0.6, 0.6), flat = Vector3(0.618, -0.304, -0.725)})


## In the air, with its legs pulled up.
static func leaping() -> WardenPose:
	return create({lean = -13.0, hilt = Vector3(3.21, 10.27, 0.77), blade = Vector3(-0.103, 0.739, -0.666), flat = Vector3(0.971, 0.221, 0.094), left_hand = Vector3(-3.9, 7.4, 1.2),
		stride = Vector2(1.3, -0.9), step = Vector2(1.7, 0.7)})


## The blade in the floor, as far as REACH.
static func chopped() -> WardenPose:
	return create({height = 3.5, forward = 0.6, lean = 42.0, hilt = Vector3(0.0, 2.3, 4.2), blade = Vector3(0.0, -0.3, 0.954), flat = Vector3.RIGHT,
		grip = 1.0, stride = Vector2(0.9, -1.6)})


## Crouched behind its sword, which points at whoever it's for, drawn back beside its hip.
static func coiled() -> WardenPose:
	return create({height = 3.4, lean = 16.0, hilt = Vector3(4.09, 4.1, 0.36), blade = Vector3(-0.163, -0.27, 0.926), flat = Vector3.RIGHT,
		left_hand = Vector3(-2.85, 5.0, 3.2), stride = Vector2(1.15, -1.4)})


## Stretched out behind the tip of its sword, low over the floor.
static func thrusting() -> WardenPose:
	return create({height = 3.2, forward = 0.7, lean = 36.0, hilt = Vector3(0.9, 2.8, 4.4), blade = Vector3(-0.08, -0.17, 0.98), flat = Vector3.RIGHT,
		left_hand = Vector3(-3.6, 4.6, -1.6), stride = Vector2(2.2, -2.3)})


## Hopping on one leg. `leg`: 0 = the left one hurts, 1 = the right one.
static func reeling(leg: int) -> WardenPose:
	return create({height = 4.0, lean = -14.0, sway = 12.0 * (1.0 if leg == 1 else -1.0), hilt = Vector3(4.0, 5.6, 0.6), blade = Vector3(0.8, 0.7, -0.2), flat = Vector3(0.0, 0.3, 1.0),
		left_hand = Vector3(-4.2, 6.0, 0.6), stride = Vector2(1.4 if leg == 0 else -0.2, 1.4 if leg == 1 else -0.2),
		step = Vector2(1.5 if leg == 0 else 0.0, 1.5 if leg == 1 else 0.0)})


## Calling another world, its sword up to the sky and its other hand reaching out.
static func casting() -> WardenPose:
	return create({height = 4.4, lean = -6.0, hilt = Vector3(3.7, 8.3, 1.3), blade = Vector3(0.22, 1.0, 0.1), flat = Vector3.BACK, left_hand = Vector3(-2.9, 6.4, 3.4),
		stride = Vector2(0.9, -0.7)})


## Tossing something small out of its other hand meanwhile.
static func tossing() -> WardenPose:
	return create({height = 4.15, lean = 7.0, twist = 12.0, hilt = Vector3(3.7, 8.0, 1.3), blade = Vector3(0.22, 1.0, 0.1), flat = Vector3.BACK, left_hand = Vector3(-3.6, 3.9, 3.6),
		stride = Vector2(0.9, -0.7)})


## Drawn up into the air by its chest, its arms wide and its legs hanging.
static func ascending() -> WardenPose:
	return create({height = 4.45, lean = -16.0, hilt = Vector3(5.4, 7.0, 0.6), blade = Vector3(0.75, 0.65, 0.1), flat = Vector3.BACK,
		left_hand = Vector3(-5.4, 7.2, 0.4), stride = Vector2(-0.2, -0.9), step = Vector2(0.5, 0.0)})


## In its Sphere, without a sword: its fists pump and its feet hardly touch the floor.
## `stride_angle`: in radians, `effort`: 0 = it stands ready, 1 = as fast as it can.
static func running(stride_angle: float, effort: float) -> WardenPose:
	var swing: float = sin(stride_angle) * effort
	var lift: float = cos(stride_angle) * effort
	return create({height = 3.9 + 0.2 * absf(lift), lean = 10.0 + 12.0 * effort, twist = -10.0 * swing,
		hilt = Vector3(2.9, 4.6 + 0.5 * swing, 1.5 + 1.7 * swing), left_hand = Vector3(-2.9, 4.6 - 0.5 * swing, 1.5 - 1.7 * swing),
		stride = Vector2(1.7 * swing + 0.2, -1.7 * swing - 0.2), step = Vector2(maxf(lift, 0.0), maxf(-lift, 0.0)) * 1.3})


## Both hands up to the sky, asking for more.
static func reaching() -> WardenPose:
	return create({height = 4.45, lean = -20.0, hilt = Vector3(3.3, 9.3, 0.4), blade = Vector3(0.3, 1.0, 0.0), flat = Vector3.BACK, left_hand = Vector3(-3.3, 9.3, 0.4),
		stride = Vector2(0.8, -0.8)})


## Pulled up against its will. `way`: 1 = it throws itself to one side, -1 = to the other.
static func struggling(way: float) -> WardenPose:
	return create({height = 4.4, lean = 14.0 * way, sway = 16.0 * way, twist = 24.0 * way, hilt = Vector3(3.4, 6.4 + 1.8 * way, 1.6), blade = Vector3(0.75, 0.65, 0.1), flat = Vector3.BACK,
		left_hand = Vector3(-3.4, 6.4 - 1.8 * way, 1.6), stride = Vector2(0.9 * way, -0.9 * way), step = Vector2(0.9 + 0.6 * way, 0.9 - 0.6 * way)})


## Beating with its fists against the glass in front of it.
static func pounding(angle: float) -> WardenPose:
	return create({height = 4.2, lean = 12.0, hilt = Vector3(1.7, 6.6 + 0.6 * sin(angle), 3.0 + 1.2 * sin(angle)), left_hand = Vector3(-1.7, 6.6 - 0.6 * sin(angle), 3.0 - 1.2 * sin(angle)),
		stride = Vector2(0.7, -0.9)})


## About to go over the edge, with its arms going round.
static func balancing(angle: float) -> WardenPose:
	return create({height = 4.0, lean = 12.0 * sin(angle * 0.5), sway = 9.0 * sin(angle * 0.4), hilt = Vector3(3.6, 6.2 + 1.5 * sin(angle), 1.4 * cos(angle)),
		left_hand = Vector3(-3.6, 6.2 - 1.5 * sin(angle), -1.4 * cos(angle)), stride = Vector2(0.9, -0.9), step = Vector2(0.0, 0.7 + 0.5 * sin(angle))})


## Worn out on one knee, leaning on its sword, its chest open.
static func spent() -> WardenPose:
	return create({height = 2.95, forward = -0.2, lean = 14.0, hilt = Vector3(3.2, 5.0, 1.4), blade = Vector3(0.6, -0.65, 0.47), flat = Vector3(-0.47, 0.0, 0.6),
		left_hand = Vector3(-2.2, 3.1, 2.3), stride = Vector2(1.5, -2.2)})


## On one knee, with nothing left.
static func kneeling() -> WardenPose:
	return create({height = 2.95, forward = -0.2, lean = 30.0, hilt = Vector3(3.39, 1.57, 2.71), blade = Vector3(0.155, -0.201, 0.967),
		left_hand = Vector3(-1.83, 2.63, 1.8), stride = Vector2(1.5, -2.2)})
