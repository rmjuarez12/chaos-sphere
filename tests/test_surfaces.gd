extends SceneTree
## Headless check for floor surfaces: on slick ice the ball rolls on, brakes
## later and turns wider than on stone, but sets off just as easily, and plain
## floors feel like they always did. A patch of snow on the ice slows it down,
## and steep ice can only be climbed with a run-up.
## Run: godot --headless --path . --script res://tests/test_surfaces.gd

const ICE := preload("res://resources/surfaces/ice.tres")
const START := Vector3(0.0, 0.75, 0.0)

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

	await _test_snow()
	await _test_slopes()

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


## A patch of snow on the ice, 10 m ahead.
func _test_snow() -> void:
	var patch: SurfacePatch = load("res://scenes/stage_parts/snow_patch.tscn").instantiate()
	patch.size = Vector2(4.0, 4.0)
	patch.position = Vector3(0.0, 0.0, -10.0)
	root.add_child(patch)
	await _wait(3)
	var before: float = -(await _measure(12.0, Vector3.ZERO, 30)).z
	_check(_ball._surface == ICE, "ice up to the snow")
	var spray: CPUParticles3D = patch.get_node("Spray")
	await _wait_to_pass(-10.0)
	_check(_ball._surface == patch.floor_surface and spray.emitting, "then snow, which sprays")
	await _wait_to_pass(-12.5)
	var after: float = -_ball.linear_velocity.z
	_check(_ball._surface == ICE and not spray.emitting and after > 1.0 and after < before - 4.0, "and ice again, much slower (%.1f to %.1f m/s)" % [before, after])

	await _measure(0.0, Vector3.ZERO, 1)
	_ball.reset_to(Transform3D(Basis.IDENTITY, patch.position + START))
	await _ball.teleported
	await _wait(10)
	_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(23.0)))
	await _wait(90)
	_check(_ball.position.z < -11.5, "it's possible to set off in it (%.1f m)" % (-10.0 - _ball.position.z))
	_check(patch.covers(patch.position) and not patch.covers(patch.position + Vector3(2.05, 0.0, 0.0)) and not patch.covers(patch.position + Vector3.UP), "covers what it shows")
	patch.free()
	_ball._patches.clear()


## Steep ice takes a run-up; stone and gentle ice don't.
func _test_slopes() -> void:
	_check(await _climbed(null, 14.0, 0.0) > 5.0, "stone: up a steep slope from a standstill")
	var gentle: float = await _climbed(ICE, 7.0, 0.0)
	_check(gentle > 0.5, "ice: up a gentle one too (%.1f m)" % gentle)
	_check(await _climbed(ICE, 14.0, 0.0) < 0.0, "but it slides back down a steep one")
	var slow: float = await _climbed(ICE, 14.0, 4.0)
	_check(slow < 6.0, "also with too little speed (%.1f m)" % slow)
	var fast: float = await _climbed(ICE, 14.0, 8.0)
	_check(fast > 10.0, "a run-up takes it further (%.1f m)" % fast)


## How far up a slope the ball is after 2 s of tilting fully towards it.
func _climbed(surface: FloorSurface, angle: float, speed: float) -> float:
	var slope: Slope = load("res://scenes/stage_parts/slope.tscn").instantiate()
	slope.length = 80.0
	slope.width = 20.0
	slope.angle_degrees = angle
	slope.floor_surface = surface
	slope.position = Vector3(200.0, 0.0, 0.0)
	root.add_child(slope)
	var incline := slope.global_transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(angle)), Vector3.ZERO)
	_ball.set_gravity_direction(Vector3.DOWN)
	_ball.reset_to(Transform3D(Basis.IDENTITY, incline * Vector3(0.0, _ball.ball_radius + 0.02, -30.0)))
	await _ball.teleported
	_ball.linear_velocity = incline.basis * Vector3.FORWARD * speed
	_ball.angular_velocity = Vector3.LEFT * speed / _ball.ball_radius
	_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(23.0)))
	await _wait(120)
	var climbed: float = -30.0 - (incline.affine_inverse() * _ball.global_position).z
	slope.free()
	return climbed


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


func _wait_to_pass(z: float) -> void:
	for _i in 200:
		if _ball.position.z < z:
			return
		await physics_frame


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
