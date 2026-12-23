extends SceneTree
## Headless check for floor surfaces: on slick ice the ball rolls on, brakes
## later and turns wider than on stone, but sets off just as easily, and plain
## floors feel like they always did.
## Run: godot --headless --path . --script res://tests/test_surfaces.gd

const ICE := preload("res://resources/surfaces/ice.tres")
const START := Vector3(0.0, 0.5, 0.0)

var _failures: int = 0
var _ball: Ball
var _floor: NarrowBridge


func _initialize() -> void:
	await process_frame
	_floor = load("res://scenes/stage_parts/narrow_bridge.tscn").instantiate()
	_floor.length = 160.0
	_floor.width = 160.0
	_floor.position = Vector3(0.0, 0.0, 80.0)
	root.add_child(_floor)
	_ball = load("res://scenes/ball/ball.tscn").instantiate()
	root.add_child(_ball)

	var results: Array[Dictionary] = []
	for surface: FloorSurface in [null, ICE]:
		_floor.floor_surface = surface
		await _wait(3)
		var result: Dictionary = {
			"coast": await _measure(8.0, Vector3.ZERO, 60),
			"brake": await _measure(8.0, Vector3.BACK, 45),
			"turn": await _measure(8.0, Vector3.RIGHT, 45),
			"start": await _measure(0.0, Vector3.FORWARD, 45),
		}
		print("       %s: %s" % ["stone" if surface == null else "ice", result])
		results.append(result)
	var stone: Dictionary = results[0]
	var ice: Dictionary = results[1]
	_check(stone["coast"].z > -5.0 and ice["coast"].z < -7.0, "let go: stone slows the ball, ice hardly does")
	_check(ice["brake"].z < stone["brake"].z - 1.5, "tilting back brakes later")
	_check(ice["turn"].x < stone["turn"].x * 0.7 and ice["turn"].x > 1.0, "turning takes longer")
	_check(ice["start"].z < stone["start"].z * 0.8, "setting off is nearly as quick")

	_ball.reset_to(Transform3D(Basis.IDENTITY, START + Vector3.UP * 5.0))
	await _ball.teleported
	await _wait(5)
	_check(_ball._surface == null and not _ball.is_on_ground(), "no surface in the air")
	_check(_mesh().material == ICE.material, "ice floors look like ice")
	_floor.floor_surface = null
	await _wait(3)
	_check(_mesh().material != ICE.material, "stone ones don't")

	_ball.free()
	_floor.free()
	await _wait(5)
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Velocity after rolling forward at a speed and tilting fully toward `lean`.
func _measure(speed: float, lean: Vector3, frames: int) -> Vector3:
	_ball.set_gravity_direction(Vector3.DOWN)
	_ball.reset_to(Transform3D(Basis.IDENTITY, START))
	await _ball.teleported
	await _wait(10)
	_ball.linear_velocity = Vector3.FORWARD * speed
	_ball.angular_velocity = Vector3.LEFT * speed / _ball.ball_radius
	_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.UP.cross(lean).normalized(), deg_to_rad(-23.0)) if lean != Vector3.ZERO else Vector3.DOWN)
	await _wait(frames)
	return _ball.linear_velocity


func _mesh() -> BoxMesh:
	return (_floor.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh as BoxMesh


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
