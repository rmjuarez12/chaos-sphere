class_name BallThrow
extends RefCounted
## Throws the ball in an arc that always comes down at the same spot, and takes
## back part of the steering until it has landed. Used by Geyser and Mushroom:
## call start() to throw and update() every physics tick.

## It can't have landed this soon after it was thrown.
const LEAVE_TIME: float = 0.2

## How much of the usual steering works until the ball lands. With all of it, a
## player who keeps tilting forward flies right over the floor above.
var steering: float = 0.35
## Most speed the ball keeps as it lands, without a bounce. 0 = all of it.
var landing_speed: float = 0.0

## The ball while it's in the air, and how long that may take at most.
var _ball: Ball
var _time_left: float = 0.0
var _time_flown: float = 0.0


## Time until it lands `rise` higher (or lower, below 0). It goes `clearance`
## above the higher end.
static func get_air_time(rise: float, clearance: float, gravity: float) -> float:
	var top: float = maxf(rise, 0.0) + clearance
	return sqrt(2.0 * top / gravity) + sqrt(2.0 * (top - rise) / gravity)


## The velocity that takes a ball from a place to `landing`, seen from above.
static func get_velocity(from: Vector3, landing: Vector3, rise: float, clearance: float, gravity: float) -> Vector3:
	var up_speed: float = sqrt(2.0 * gravity * (maxf(rise, 0.0) + clearance))
	return Vector3.UP * up_speed + (landing - from) * Vector3(1.0, 0.0, 1.0) / get_air_time(rise, clearance, gravity)


func start(ball: Ball, velocity: Vector3, air_time: float) -> void:
	ball.linear_velocity = velocity
	_ball = ball
	_time_left = air_time + 0.2
	_time_flown = 0.0
	ball.boosted.emit()


func update(delta: float) -> void:
	if _ball == null:
		return
	_time_left -= delta
	_time_flown += delta
	# At first it may still touch the floor as it leaves. A soft landing has to
	# catch the ball right away, even if it's already bouncing up again.
	var is_soft: bool = landing_speed > 0.0 and _time_flown > LEAVE_TIME
	var has_landed: bool = _ball.is_on_ground() and (is_soft or _ball.linear_velocity.y <= 1.0)
	if has_landed and is_soft and not _ball.freeze:
		_ball.linear_velocity = (_ball.linear_velocity * Vector3(1.0, 0.0, 1.0)).limit_length(landing_speed)
		_ball.angular_velocity = Vector3.UP.cross(_ball.linear_velocity) / _ball.ball_radius
	if _time_left <= 0.0 or _ball.freeze or has_landed:
		_ball = null
		return
	var pull: Vector3 = _ball.gravity_direction * Vector3(1.0, 0.0, 1.0) * _ball.gravity_strength * _ball.air_control
	_ball.apply_central_force(-pull * (1.0 - steering) * _ball.mass)


## Leaves the ball to whoever throws it next.
func stop() -> void:
	_ball = null
