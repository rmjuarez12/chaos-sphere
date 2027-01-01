class_name GolemMotion
extends RefCounted
## How the LavaGolem carries itself. Each part of its posture hangs on a spring, so
## that it swings into place, overshoots and settles, as heavy as it looks. The golem
## sets where each one should go, and kicks them when something hits.

class Spring:
	extends RefCounted
	var value: float = 0.0
	var velocity: float = 0.0
	var target: float = 0.0
	## Swings back and forth per second.
	var pace: float
	## 1 = settles without overshooting, less = keeps swinging.
	var damping: float

	func _init(swings: float, damping_share: float, start: float = 0.0) -> void:
		pace = swings * TAU
		damping = damping_share
		value = start
		target = start

	func advance(delta: float) -> void:
		velocity += ((target - value) * pace * pace - velocity * 2.0 * damping * pace) * delta
		value += velocity * delta

	func rest(at: float = 0.0) -> void:
		value = at
		target = at
		velocity = 0.0

## It never leans back further than this, nor turns further to one side (degrees): there is
## a wall behind it.
const MOST_LEAN_BACK: float = 7.0
const MOST_TURN: float = 27.0
## Nor does its head go up further than this.
const MOST_NOD_BACK: float = 11.0

## In degrees, except for the last three. Positive = forward.
var lean := Spring.new(1.5, 0.5)
## Positive = to its left (local -X).
var sway := Spring.new(1.6, 0.4)
## Positive = its right shoulder goes back.
var twist := Spring.new(1.5, 0.6)
## Of its head. Positive = down.
var nod := Spring.new(2.2, 0.55)
var gaze := Spring.new(1.8, 0.7)
## Metres up.
var lift := Spring.new(1.7, 0.45)
## 0 = its mouth is closed, 1 = wide open.
var jaw := Spring.new(3.0, 0.6)
## 1 = as usual, less = narrow.
var eyes := Spring.new(3.0, 0.6, 1.0)

## Which way it faces without the twist (degrees).
var turned: float = 0.0

var _springs: Array[Spring] = [lean, sway, twist, nod, gaze, lift, jaw, eyes]


func advance(delta: float) -> void:
	for spring: Spring in _springs:
		spring.advance(delta)


## Upright and still, all at once.
func rest() -> void:
	for spring: Spring in _springs:
		spring.rest(1.0 if spring == eyes else 0.0)


## Where most of it should be going.
func strike_pose(to_lean: float, to_twist: float, to_jaw: float, to_eyes: float, to_lift: float = 0.0) -> void:
	lean.target = to_lean
	twist.target = to_twist
	jaw.target = to_jaw
	eyes.target = to_eyes
	lift.target = to_lift
	sway.target = 0.0


## Of its body, around its waist.
## `share`: how much of the posture is left, e.g. as it gives in.
func get_body_basis(share: float = 1.0) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(_get_twist()) * share) * Basis(Vector3.RIGHT, deg_to_rad(_get_lean()) * share) \
			* Basis(Vector3.BACK, deg_to_rad(sway.value) * share)


## Its waist comes forward as it leans back or turns, so its head and shoulders stay off
## the wall (metres).
func get_way_forward() -> float:
	return minf(maxf(-_get_lean(), 0.0) * 0.1 + absf(turned + _get_twist()) * 0.02, 1.1)


func _get_twist() -> float:
	return clampf(twist.value, minf(-MOST_TURN - turned, 0.0), maxf(MOST_TURN - turned, 0.0))


## Eases into the furthest it can lean back.
func _get_lean() -> float:
	var half: float = MOST_LEAN_BACK * 0.5
	if lean.value >= -half:
		return lean.value
	return -half - half * (1.0 - exp((lean.value + half) / half))


## `to_nod`: this far down instead of `nod`.
func get_head_basis(to_nod: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(gaze.value)) * Basis(Vector3.RIGHT, deg_to_rad(maxf(to_nod, -MOST_NOD_BACK)))
