class_name SeesawBoard
extends RigidBody3D
## Physics seesaw: a board on a hinge that tips toward wherever the ball's
## weight is, then rebalances on its own when the ball leaves.
##
## The hinge (a HingeJoint3D, rotating around its own Z axis) holds the board
## in place and enforces the tilt limit. This script only adds a spring-like
## torque pulling the board back to level, plus damping so it settles.

## The joint this board pivots on. Its Z axis is the pivot axis.
@export var hinge: HingeJoint3D
## Largest tilt either way (enforced by the hinge).
@export_range(0.0, 60.0, 0.5, "suffix:°") var max_tilt_degrees: float = 12.0
## How strongly the board pulls back to level. Lower = tips more easily.
@export_range(0.0, 500.0, 0.5, "suffix:N·m/rad") var return_stiffness: float = 60.0
## Resists swinging. Lower = wobblier; higher = settles quickly.
@export_range(0.0, 200.0, 0.5) var return_damping: float = 40.0

var _rest_basis: Basis
var _pivot_axis: Vector3 = Vector3.RIGHT


func _ready() -> void:
	can_sleep = false
	gravity_scale = 0.0  # Balanced on its pivot; only the ball's weight should tip it.
	_rest_basis = global_basis
	if hinge != null:
		_pivot_axis = hinge.global_basis.z.normalized()
		hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(max_tilt_degrees))
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -deg_to_rad(max_tilt_degrees))


## Signed tilt from level around the pivot axis, in radians.
func get_tilt_angle() -> float:
	return _tilt_of(global_basis)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var angle: float = _tilt_of(state.transform.basis)
	var angular_speed: float = state.angular_velocity.dot(_pivot_axis)
	state.apply_torque(_pivot_axis * (-return_stiffness * angle - return_damping * angular_speed))


func _tilt_of(current_basis: Basis) -> float:
	var delta_rotation := Quaternion(current_basis.orthonormalized() * _rest_basis.inverse())
	var angle: float = delta_rotation.get_angle()
	if angle < 0.0001:
		return 0.0
	return angle * signf(delta_rotation.get_axis().dot(_pivot_axis))
