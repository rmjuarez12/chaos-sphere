class_name Ball
extends RigidBody3D
## The player ball. Pure physics: it is never moved by setting its position.
##
## Every tick it adds gravity along `gravity_direction`. Everything else
## (rolling, spin, bouncing off walls, flying off ramps) is left to the physics
## engine. The ball does not read input; whoever owns the tilt calls
## set_gravity_direction().

## Emitted once a reset_to() teleport has been applied by the physics step.
signal teleported
## Emitted when the ball hits something hard enough (walls, landings, other
## bodies): where it hit, the surface normal (pointing away from the surface)
## and how hard: the speed the ball was moving into the surface (m/s).
## Purely informational: effects and sounds listen to it.
signal impacted(contact_position: Vector3, normal: Vector3, strength: float)
## Emitted (after impacted) when a fast impact hits a wall-like surface: the ball
## has been popped up into the air and kept its spin. See the Crash settings.
signal crashed(contact_position: Vector3, normal: Vector3, strength: float)
## Emitted when an enemy or object hits the ball (see take_hit()), before the
## impacted of the same moment.
signal was_hit
## Emitted when a boost pad or launcher has set the ball's speed.
signal boosted

@export_group("Size")
## Radius of the ball: resizes the collision sphere, the glass shell and the
## shadow together (a physics body itself must not be scaled). The character
## inside is sized on its own (Character > Model > model_scale).
## Spawn points mark the ball's centre, so raise them to match a bigger ball.
@export_range(0.1, 5.0, 0.01, "suffix:m") var ball_radius: float = 0.5:
	set(value):
		ball_radius = value
		_apply_size()

@export_group("Gravity")
## Strength of the (tilted) gravity pulling the ball.
@export_range(1.0, 100.0, 0.1, "suffix:m/s²") var gravity_strength: float = 24.0

@export_group("Speed")
## Hard cap on linear speed, to stop runaway velocities.
@export_range(1.0, 200.0, 0.5, "suffix:m/s") var max_speed: float = 40.0

@export_group("Surface")
## Grip against the floor. Higher = rolls; lower = slides and skids.
@export_range(0.0, 1.0, 0.01) var surface_friction: float = 0.8:
	set(value):
		surface_friction = value
		_apply_tuning()
## How much the ball bounces off floors and walls.
@export_range(0.0, 1.0, 0.01) var bounciness: float = 0.3:
	set(value):
		bounciness = value
		_apply_tuning()

@export_group("Damping")
## Air/rolling drag on linear velocity. Low = keeps momentum.
@export_range(0.0, 5.0, 0.01) var rolling_damp: float = 0.05:
	set(value):
		rolling_damp = value
		_apply_tuning()
## Drag on spin.
@export_range(0.0, 5.0, 0.01) var spin_damp: float = 0.1:
	set(value):
		spin_damp = value
		_apply_tuning()
## Braking applied while rolling on ground that is level relative to gravity
## (i.e. the player is not tilting and the surface is not a slope).
@export_range(0.0, 30.0, 0.1, "suffix:m/s²") var flat_ground_deceleration: float = 4.0
## Surfaces within this angle of "level" (relative to gravity) count as flat.
@export_range(0.0, 30.0, 0.5, "suffix:°") var flat_surface_max_angle: float = 5.0

## 1 = the plain ball. Set by CharacterHandling from the character's stats.
@export_group("Handling")
## Push from tilting while on the ground.
@export_range(0.0, 3.0, 0.01) var ground_control: float = 1.0
## Push from tilting against the motion on the ground, and flat_ground_deceleration.
@export_range(0.0, 3.0, 0.01) var brake_control: float = 1.0
## Push from tilting while in the air. How high and long it flies stays the same.
@export_range(0.0, 3.0, 0.01) var air_control: float = 1.0
## Speed that bumpers and wall crashes throw the ball back with.
@export_range(0.0, 3.0, 0.01) var knockback: float = 1.0
## Slower than this, the steering of a FloorSurface doesn't fully count yet.
@export_range(0.1, 10.0, 0.1, "suffix:m/s") var turning_speed: float = 2.0

@export_group("Impacts")
## Weakest hit that counts as an impact. Rolling over seams and onto gentle
## slopes stays below it; landings, wall hits and bounces go above it.
@export_range(0.0, 30.0, 0.1, "suffix:m/s") var impact_min_speed: float = 3.0
## Minimum time between two impacts, so one hit that takes a few physics
## steps to resolve is reported once. (A crash right after a landing still counts.)
@export_range(0.0, 1.0, 0.01, "suffix:s") var impact_cooldown: float = 0.1

@export_group("Crash")
## Impact strength into a wall that counts as a crash (a fast hit, not a nudge).
@export_range(0.0, 60.0, 0.1, "suffix:m/s") var crash_min_speed: float = 9.0
## Speed the ball leaves the wall at after a crash, however hard the hit. The
## rest of the bounce is lost, like a car crumpling, so a crash can't throw the
## ball off the stage. Speed along the wall is kept.
@export_range(0.0, 30.0, 0.1, "suffix:m/s") var crash_rebound_speed: float = 5.0
## Extra upward speed the weakest crash adds.
## 6 m/s ≈ 0.75 m of air, 8 m/s ≈ 1.35 m, 11 m/s ≈ 2.5 m.
@export_range(0.0, 30.0, 0.1, "suffix:m/s") var crash_hop_speed: float = 6.5
## Upward speed added on top for every m/s the hit is harder than
## crash_min_speed: faster crashes hop higher.
@export_range(0.0, 2.0, 0.01) var crash_hop_gain: float = 0.35
## Most upward speed the ball can have after a crash. Low walls the ball rides
## up (crates, rails) add their own; this keeps the total in check.
@export_range(0.0, 30.0, 0.1, "suffix:m/s") var crash_max_hop_speed: float = 11.0
## Share of the spin from before the crash the ball keeps (1 = keeps spinning
## as fast as it was; more = the crash spins it up; 0 = whatever the wall
## leaves it with).
@export_range(0.0, 3.0, 0.01) var crash_spin_keep: float = 1.35
## How long after a cut from a blade no wall hit counts as a crash.
@export_range(0.0, 5.0, 0.05, "suffix:s") var cut_crash_cooldown: float = 1.0
## Bodies in this group never cause crashes, only normal impacts (e.g. bumpers,
## which have their own kick).
@export var crash_ignore_group: StringName = &"crash_ignore"
## Impacts with bodies in this group count as being hit by them (e.g. sweepers).
@export var hitter_group: StringName = &"hitter"

@export_group("Seams")
## The solver trips over the joints between floor pieces (and between the segments of
## a curved one) as if they had an edge, so the ball hops. With this on, it rolls
## straight on wherever the floor does. Landings, steps and slopes are as usual.
@export var smooths_seams: bool = false
## A ball that came down faster than this has landed, and may bounce.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var seam_max_fall_speed: float = 1.2
## A faster hop than this is no seam: something threw the ball.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var seam_max_hop_speed: float = 4.0

@export_group("Ground Check")
## Contacts steeper than this (relative to gravity) are walls, not ground.
@export_range(0.0, 89.0, 0.5, "suffix:°") var ground_max_angle: float = 60.0

## Unit vector that gravity currently pulls along.
var gravity_direction: Vector3 = Vector3.DOWN

var _pending_reset: Variant = null  # Transform3D or null
var _on_ground: bool = false
## What the ball is rolling on. Null = plain floor, or in the air.
var _surface: FloorSurface
var _ground_normal: Vector3 = Vector3.UP
## Patches the ball is near; it may still be next to them.
var _patches: Array[SurfacePatch] = []
## Velocity this ball handed to the solver at the end of the last step; the
## difference at the next step is what collisions did to it.
var _velocity_after_forces: Vector3 = Vector3.ZERO
var _spin_after_forces: Vector3 = Vector3.ZERO
var _impact_cooldown_left: float = 0.0
var _crash_cooldown_left: float = 0.0


func _ready() -> void:
	gravity_scale = 0.0  # We apply our own (tilted) gravity.
	can_sleep = false  # A sleeping body would ignore gravity changes.
	continuous_cd = true  # Avoid tunnelling through thin geometry at speed.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	max_contacts_reported = 4  # Needed to read ground contacts in _integrate_forces.
	_apply_tuning()
	_apply_size()


func set_gravity_direction(direction: Vector3) -> void:
	if direction.is_zero_approx():
		return
	gravity_direction = direction.normalized()


## Teleports the ball safely inside the physics step and stops all motion.
## Also releases a hold_still() freeze.
func reset_to(spawn_transform: Transform3D) -> void:
	_pending_reset = spawn_transform
	set_deferred("freeze", false)


## Kills all momentum and takes the ball out of the simulation so a scripted
## animation (e.g. the goal sequence) can move it. Undone by reset_to().
func hold_still() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	# Deferred: this is often called from a collision/trigger callback.
	set_deferred("freeze", true)


## True while the ball touches a surface it could roll on (not a wall or ceiling).
## Updated every physics step; read-only for others (e.g. the character's animations).
func is_on_ground() -> bool:
	return _on_ground


## Called by whatever hits the ball without a hard impact of its own, like a bumper.
func take_hit() -> void:
	was_hit.emit()


## The same for something that pushes the ball without being solid, like a blade:
## the collision never happens, so its impact (stars, sound) has to be reported
## too. Being shoved into a rail right after isn't a crash, which could throw the
## ball over it.
func take_cut(contact_position: Vector3, normal: Vector3, strength: float) -> void:
	_crash_cooldown_left = cut_crash_cooldown
	was_hit.emit()
	impacted.emit(contact_position, normal, strength)


## Called by a patch when the ball gets near, and when it's gone again.
func add_patch(patch: SurfacePatch) -> void:
	_patches.append(patch)


func remove_patch(patch: SurfacePatch) -> void:
	_patches.erase(patch)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_read_ground(state)
	if _pending_reset != null:
		state.transform = _pending_reset
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_pending_reset = null
		_velocity_after_forces = Vector3.ZERO
		_spin_after_forces = Vector3.ZERO
		_finish_teleport.call_deferred()
		return

	_detect_impact(state)
	if smooths_seams:
		_smooth_seam(state)
	state.linear_velocity += (gravity_direction * gravity_strength + _handling_push(state.linear_velocity)) * state.step
	_apply_flat_ground_braking(state)
	_apply_surface_resistance(state)
	if state.linear_velocity.length() > max_speed:
		state.linear_velocity = state.linear_velocity.limit_length(max_speed)
	_velocity_after_forces = state.linear_velocity
	_spin_after_forces = state.angular_velocity


## Takes away a hop that nothing in the floor explains: it is even, below the ball and
## a bit ahead of it.
func _smooth_seam(state: PhysicsDirectBodyState3D) -> void:
	if state.get_contact_count() == 0:
		return
	var below: Dictionary = _find_floor(state, Vector3.ZERO)
	if below.is_empty():
		return
	var normal: Vector3 = below["normal"]
	var hop: float = state.linear_velocity.dot(normal)
	if hop < 0.05 or hop > seam_max_hop_speed or _velocity_after_forces.dot(normal) < -seam_max_fall_speed:
		return
	var along: Vector3 = state.linear_velocity - normal * hop
	var ahead: Dictionary = _find_floor(state, along.normalized() * ball_radius * 0.7)
	if ahead.is_empty() or normal.dot(ahead["normal"]) < 0.999 \
			or absf(normal.dot((ahead["position"] as Vector3) - (below["position"] as Vector3))) > 0.02:
		return
	state.linear_velocity = along


## The solid, unmoving floor right below the ball, or below a place beside its middle.
func _find_floor(state: PhysicsDirectBodyState3D, offset: Vector3) -> Dictionary:
	var from: Vector3 = state.transform.origin + offset
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * ball_radius * 1.6, collision_mask, [get_rid()])
	var found: Dictionary = state.get_space_state().intersect_ray(query)
	return found if not found.is_empty() and found["collider"] is StagePiece else {}


## What the Handling settings and the floor's surface add to (or take from) the
## sideways pull of the tilt. The downward pull is left alone, so slopes and jumps stay the same.
func _handling_push(velocity: Vector3) -> Vector3:
	var pull: Vector3 = gravity_direction * gravity_strength * Vector3(1.0, 0.0, 1.0)
	if not _on_ground:
		return pull * (air_control - 1.0)
	var heading: Vector3 = (velocity * Vector3(1.0, 0.0, 1.0)).normalized()
	var braking: Vector3 = heading * minf(pull.dot(heading), 0.0)
	if _surface == null:
		return (pull - braking) * (ground_control - 1.0) + braking * (brake_control - 1.0)
	var pushing: Vector3 = heading * maxf(pull.dot(heading), 0.0)
	var turning: Vector3 = pull - pushing - braking
	# A ball at rest has no heading to turn away from: setting off is a push.
	var steering: float = lerpf(_surface.push, _surface.steering, clampf(velocity.length() / turning_speed, 0.0, 1.0))
	var sideways: Vector3 = ground_control * (pushing * _surface.push + turning * steering) \
			+ braking * brake_control * _surface.braking
	return _without_grip_uphill(sideways) - pull


## Takes away the part of an uphill push that a slippery slope doesn't let through.
func _without_grip_uphill(push: Vector3) -> Vector3:
	if _ground_normal.y > cos(deg_to_rad(flat_surface_max_angle)):
		return push
	var uphill: Vector3 = -(_ground_normal * Vector3(1.0, 0.0, 1.0)).normalized()
	return push - uphill * maxf(push.dot(uphill), 0.0) * (1.0 - _surface.climb)


## A collision shows up as a sudden velocity change made by the solver between
## two steps (resting and rolling contacts only ever change it a little). The
## contact that change pushes away from is the one hit; the strength is how
## fast the ball was moving into it just before, relative to that surface.
## A crash into a wall comes first: it also counts right after (or together
## with) another impact, like landing just in front of the wall.
func _detect_impact(state: PhysicsDirectBodyState3D) -> void:
	_impact_cooldown_left = maxf(_impact_cooldown_left - state.step, 0.0)
	_crash_cooldown_left = maxf(_crash_cooldown_left - state.step, 0.0)
	var velocity_change: Vector3 = state.linear_velocity - _velocity_after_forces
	if velocity_change.length() < impact_min_speed:
		return
	var best_push: float = 0.0
	var best_contact: int = -1
	var is_crash: bool = false
	for i in state.get_contact_count():
		var push: float = velocity_change.dot(state.get_contact_local_normal(i))
		if push < impact_min_speed:
			continue
		var crash: bool = _crash_cooldown_left <= 0.0 and _is_crash(state, i)
		if (crash and not is_crash) or (crash == is_crash and push > best_push):
			best_push = push
			best_contact = i
			is_crash = crash
	if best_contact < 0 or (_impact_cooldown_left > 0.0 and not is_crash):
		return
	var normal: Vector3 = state.get_contact_local_normal(best_contact)
	var strength: float = _hit_strength(state, best_contact)
	if strength < impact_min_speed:
		return
	_impact_cooldown_left = impact_cooldown
	# get_contact_local_position() is in global space in Godot 4.
	var contact_position: Vector3 = state.get_contact_local_position(best_contact)
	var collider := state.get_contact_collider_object(best_contact) as Node
	if collider != null and collider.is_in_group(hitter_group):
		was_hit.emit.call_deferred()
	impacted.emit.call_deferred(contact_position, normal, strength)
	if is_crash:
		_crash_cooldown_left = impact_cooldown
		state.linear_velocity = _crash_velocity(state.linear_velocity, normal, strength)
		state.angular_velocity = state.angular_velocity.lerp(_spin_after_forces, crash_spin_keep)
		crashed.emit.call_deferred(contact_position, normal, strength)


## Speed the ball was moving into the contact's surface just before the hit.
func _hit_strength(state: PhysicsDirectBodyState3D, contact: int) -> float:
	var surface_velocity: Vector3 = state.get_contact_collider_velocity_at_position(contact)
	return (surface_velocity - _velocity_after_forces).dot(state.get_contact_local_normal(contact))


## Turns the solver's bounce into a crash: hardly any push back from the wall,
## and a hop that grows with the hit.
func _crash_velocity(bounce: Vector3, normal: Vector3, strength: float) -> Vector3:
	var up := Vector3.UP  # not the tilted gravity: the hop should go straight up
	var up_speed: float = bounce.dot(up)
	var along_ground: Vector3 = bounce - up * up_speed
	var away: Vector3 = (normal - up * normal.dot(up)).normalized()
	along_ground += away * (crash_rebound_speed * knockback - along_ground.dot(away))
	var hop: float = (crash_hop_speed + crash_hop_gain * (strength - crash_min_speed)) * knockback
	return along_ground + up * minf(up_speed + hop, crash_max_hop_speed)


## A crash is a fast hit on a surface too steep to roll on (see ground_max_angle).
func _is_crash(state: PhysicsDirectBodyState3D, contact: int) -> bool:
	if _hit_strength(state, contact) < crash_min_speed:
		return false
	# Compared with true vertical: tilting toward a low rail must not turn its
	# top edge into "ground".
	if state.get_contact_local_normal(contact).y >= cos(deg_to_rad(ground_max_angle)):
		return false  # ground-like: a landing, not a crash
	var collider := state.get_contact_collider_object(contact) as Node
	return collider == null or crash_ignore_group.is_empty() or not collider.is_in_group(crash_ignore_group)


## Sets _on_ground and _surface.
func _read_ground(state: PhysicsDirectBodyState3D) -> void:
	_on_ground = false
	_surface = null
	var up: Vector3 = -gravity_direction
	var min_ground_dot: float = cos(deg_to_rad(ground_max_angle))
	for i in state.get_contact_count():
		if state.get_contact_local_normal(i).dot(up) >= min_ground_dot:
			_on_ground = true
			_ground_normal = state.get_contact_local_normal(i)
			var piece := state.get_contact_collider_object(i) as StagePiece
			_surface = piece.floor_surface if piece != null else null
			for patch: SurfacePatch in _patches:
				if patch.covers(state.get_contact_local_position(i)):
					_surface = patch.floor_surface
			return


func _finish_teleport() -> void:
	reset_physics_interpolation()  # Don't render a streak from the old position.
	teleported.emit()


## Slows rolling along a flat contact. Spin is scaled by the same factor so the
## ball keeps rolling cleanly instead of friction fighting leftover spin.
func _apply_flat_ground_braking(state: PhysicsDirectBodyState3D) -> void:
	var deceleration: float = flat_ground_deceleration * brake_control
	if _surface != null:
		deceleration *= _surface.drag
	if deceleration <= 0.0:
		return
	var up: Vector3 = -gravity_direction
	var min_flat_dot: float = cos(deg_to_rad(flat_surface_max_angle))
	for i in state.get_contact_count():
		var normal: Vector3 = state.get_contact_local_normal(i)
		if normal.dot(up) < min_flat_dot:
			continue
		# Brake relative to the surface, so a moving platform carries the ball
		# instead of the brake fighting the platform's own motion.
		var surface_velocity: Vector3 = state.get_contact_collider_velocity_at_position(i)
		var relative: Vector3 = state.linear_velocity - surface_velocity
		var along_ground: Vector3 = relative - normal * relative.dot(normal)
		var speed: float = along_ground.length()
		if speed < 0.001:
			return
		var new_speed: float = maxf(speed - deceleration * state.step, 0.0)
		state.linear_velocity -= along_ground * (1.0 - new_speed / speed)
		state.angular_velocity *= new_speed / speed
		return


## Spin slows down along with the ball, like in _apply_flat_ground_braking().
func _apply_surface_resistance(state: PhysicsDirectBodyState3D) -> void:
	if _surface == null or _surface.resistance <= 0.0:
		return
	var kept: float = exp(-_surface.resistance * state.step)
	state.linear_velocity *= kept
	state.angular_velocity *= kept


## Resizes every sphere of the ball to ball_radius. Each ball gets its own
## copies of the shape and meshes, so resizing one ball never changes another.
func _apply_size() -> void:
	if not is_node_ready():
		return
	var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision != null and collision.shape is SphereShape3D:
		var sphere := collision.shape.duplicate() as SphereShape3D
		sphere.radius = ball_radius
		collision.shape = sphere
	for mesh_name: String in ["Shell", "ShadowCaster"]:
		var mesh_instance := get_node_or_null(mesh_name) as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh is SphereMesh:
			var sphere_mesh := mesh_instance.mesh.duplicate() as SphereMesh
			sphere_mesh.radius = ball_radius
			sphere_mesh.height = ball_radius * 2.0
			mesh_instance.mesh = sphere_mesh


func _apply_tuning() -> void:
	if not is_node_ready():
		return
	linear_damp = rolling_damp
	angular_damp = spin_damp
	if physics_material_override == null:
		physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = surface_friction
	physics_material_override.bounce = bounciness
