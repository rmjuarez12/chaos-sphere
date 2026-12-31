@tool
class_name WardenBody
extends Node3D
## The Warden's suit of armor, with its sword: joints and meshes, nothing solid. Give it
## a WardenPose and it finds out by itself how to bend its arms and legs. There's
## nobody inside, so its waist can turn all the way around.
## Looks toward +Z. Origin: on the floor, below its hips.

## From its middle to where the tip of the sword comes down.
const REACH: float = 12.3
const BLADE_LENGTH: float = 8.5
## Between its middle and each foot.
const STANCE: float = 1.45
const ANKLE: float = 0.55
const THIGH: float = 2.05
const SHIN: float = 2.15
const UPPER_ARM: float = 2.1
const FOREARM: float = 2.4
const SHOULDER := Vector3(2.15, 2.5, 0.0)
const HIP: float = 0.8
## The plates that hang from its belt, all around: how far out and how high they are
## hinged, how long they are, and how far they stand out by themselves (in radians).
const PLATES: int = 8
const BELT_RADIUS: float = 1.5
const BELT_HEIGHT: float = 0.3
## The wide ones, and those above its thighs, which would reach its arms when it crouches.
const PLATE_LENGTHS := Vector2(1.75, 1.25)
## From the front: the ones in front and behind hang between its legs.
const PLATE_WIDTHS: Array[float] = [0.8, 1.2, 1.35, 1.2]
const PLATE_REST: float = 0.26
const PLATE_MOST: float = 2.3
const STEEL: Material = FortressPiece.STEEL
const IRON: Material = FortressPiece.IRON
const GOLD: Material = FortressPiece.GOLD
const GLOW: Material = FortressPiece.GLOW
## Whatever can hurt it...
const WEAK: Material = preload("res://materials/stages/warden_weak.tres")
## ...and whatever is about to hurt the ball.
const DANGER: Material = preload("res://materials/stages/warden_danger.tres")

## Its armor once it's reborn, and what its halo is made of: a piece of each of its worlds.
const REBORN: Material = preload("res://materials/stages/warden_reborn.tres")
const BRASS: Material = preload("res://materials/stages/clock_brass.tres")
const ICE: Material = preload("res://materials/stages/icicle.tres")
const EMBER: Material = preload("res://materials/stages/world_ember.tres")
const HALO_RADIUS: float = 3.0

## A statue instead: one material all over, except for the eyes.
@export var stone: Material

var torso := Node3D.new()
var head := Node3D.new()
var sword := Node3D.new()
var trail := BladeTrail.new()

var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _upper_arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _skirt := Node3D.new()
## Its plates hang from these. How far each stands out now, and how fast that changes.
var _hinges: Array[Node3D] = []
var _swings: Array[float] = []
var _swing_speeds: Array[float] = []
var _last_belt := Transform3D.IDENTITY
var _greaves: Array[Node3D] = []
var _bands: Array[Node3D] = []
var _breastplate := Node3D.new()
var _heart: MeshInstance3D
var _eyes: Array[Node3D] = []
## 0 = its first form, 1 = its second.
var reborn: float = 0.0
## Its halo is what its Sphere is made of in the end.
var has_halo: bool = true:
	set(value):
		has_halo = value
		_halo.visible = has_halo and reborn > 0.0
## What falls off it in its second form, one after the other: its left shoulder, its right
## one, and its collar.
var _pieces: Array[Node3D] = [Node3D.new(), Node3D.new(), Node3D.new()]
var _halo := Node3D.new()
var _wheel := Node3D.new()
var _horns := Node3D.new()
## What changes color with it, and what it's made of before.
var _steels: Array[MeshInstance3D] = []
var _fuller: MeshInstance3D
var _edge: MeshInstance3D


func _init() -> void:
	for part: Node3D in [torso, sword, _skirt]:
		add_child(part)
	torso.add_child(head)
	trail.blade = sword
	trail.tip = BLADE_LENGTH
	trail.inner = BLADE_LENGTH * 0.45
	add_child(trail)
	for side: int in 2:
		for parts: Array[Node3D] in [_thighs, _shins, _feet, _upper_arms, _forearms] as Array[Array]:
			var part := Node3D.new()
			add_child(part)
			parts.append(part)


func _ready() -> void:
	if torso.get_child_count() == 1:
		_build()
	take_pose(WardenPose.standing())


# ---- What it shows

## Its second form: dark armor, a crown of long horns, and a halo behind its shoulders
## that turns. In between, the halo and the horns grow.
func set_reborn(share: float) -> void:
	if share == reborn and _horns.visible == (share > 0.0):
		return
	var was_reborn: bool = reborn > 0.0
	reborn = 1.0 if share > 0.999 else share
	_halo.visible = share > 0.0 and has_halo
	_horns.visible = share > 0.0
	# A bit too far, and back.
	var size: float = maxf(1.0 + 2.7 * pow(share - 1.0, 3.0) + 1.7 * pow(share - 1.0, 2.0), 0.01)
	_halo.scale = Vector3.ONE * size
	_horns.scale = Vector3(1.0, size, 1.0)
	for eye: Node3D in _eyes:
		eye.scale = Vector3.ONE * lerpf(1.0, 1.35, share)
	if was_reborn == (share > 0.0):
		return
	for part: MeshInstance3D in _steels:
		part.material_override = REBORN if share > 0.0 else STEEL
	_fuller.material_override = GLOW if share > 0.0 else IRON


func show_piece(which: int, on: bool) -> void:
	_pieces[which].visible = on


func get_piece_place(which: int) -> Vector3:
	return _pieces[which].global_transform * (Vector3(0.0, 0.6, 0.0) if which < 2 else Vector3(0.0, 3.2, 0.0))


func get_piece_material(which: int) -> Material:
	return REBORN if which < 2 else GOLD


## A plate of its first armor, to fly off.
func create_piece(number: int) -> Node3D:
	var piece := Node3D.new()
	var size := Vector3(1.25, 1.0 + 0.25 * (number % 3), 0.16)
	_add_box(piece, size, Transform3D.IDENTITY, STEEL)
	_add_box(piece, Vector3(size.x + 0.06, 0.2, 0.24), Transform3D(Basis.IDENTITY, Vector3.DOWN * size.y * 0.5), GOLD)
	return piece


## Of its broken sword.
func create_shard(number: int) -> Node3D:
	var shard := Node3D.new()
	_add_box(shard, Vector3(0.24, 1.0, 0.9 + 0.3 * (number % 3)), Transform3D(Basis(Vector3.UP, 0.4), Vector3.ZERO), REBORN)
	return shard


## Faster than usual.
func spin_halo(angle: float) -> void:
	_wheel.rotate_z(angle)


func set_awake(on: bool) -> void:
	for eye: Node3D in _eyes:
		eye.visible = on


## The sword is about to come down.
func set_danger(on: bool) -> void:
	_edge.visible = on


## 0 = left, 1 = right. The plate in front of its shin.
func set_greave(leg: int, on: bool) -> void:
	_greaves[leg].visible = on


## The bands around its shin shine: here it can be hurt. `beat`: 1 = as big as usual.
func set_weak(leg: int, on: bool, beat: float = 1.0) -> void:
	_bands[leg].visible = on
	_bands[leg].scale = Vector3(beat, 1.0, beat)


func set_breastplate(on: bool) -> void:
	_breastplate.visible = on
	_heart.visible = not on


## The light in its chest shines like everything that can be hurt. `beat`: 1 = as big as usual.
func set_heart(is_weak: bool, beat: float = 1.0) -> void:
	_heart.material_override = WEAK if is_weak else GLOW
	_heart.scale = Vector3.ONE * beat


func flash_heart() -> void:
	_heart.scale = Vector3.ONE * 1.5
	create_tween().tween_property(_heart, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Where a foot is right now, on the floor below it, seen from its parent.
func get_foot(leg: int) -> Vector3:
	return (transform * _feet[leg].position) * Vector3(1.0, 0.0, 1.0)


func get_greave_place(leg: int) -> Transform3D:
	return _greaves[leg].global_transform


## For the one that flies off.
func copy_greave(leg: int) -> Node3D:
	var copy := _greaves[leg].duplicate() as Node3D
	copy.show()
	return copy


# ---- Holding itself

static func get_torso_place(pose: WardenPose) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(pose.twist)) * Basis(Vector3.RIGHT, deg_to_rad(pose.lean)) * Basis(Vector3.BACK, deg_to_rad(pose.sway)),
		Vector3(pose.aside, pose.height, pose.forward))


## Where the pose wants a foot: its sole.
static func get_foot_place(pose: WardenPose, side: int) -> Transform3D:
	var out: float = side * 2.0 - 1.0
	return Transform3D(Basis(Vector3.UP, out * 0.12), Vector3(STANCE * out, pose.step[side], pose.forward + pose.stride[side]))


## `gaze`: which way its head turns: left and down, in degrees. `feet`: where they are,
## if not where the pose wants them. `delta`: since the last pose, so that whatever hangs
## from it swings; 0 = it hangs still.
func take_pose(pose: WardenPose, gaze := Vector2.ZERO, feet: Array[Transform3D] = [], delta: float = 0.0) -> void:
	var around := Basis(Vector3.UP, deg_to_rad(pose.twist))
	var hips := Vector3(pose.aside, pose.height, pose.forward)
	torso.transform = get_torso_place(pose)
	_skirt.transform = Transform3D(around * Basis(Vector3.RIGHT, deg_to_rad(pose.lean * 0.4)) * Basis(Vector3.BACK, deg_to_rad(pose.sway * 0.6)), hips)
	head.basis = Basis(Vector3.UP, deg_to_rad(gaze.x)) * Basis(Vector3.RIGHT, deg_to_rad(gaze.y - pose.lean * 0.7))
	var way: Vector3 = around * pose.blade.normalized()
	var hilt: Vector3 = around * pose.hilt
	var flat: Vector3 = (around * pose.flat).slide(way)
	flat = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.BACK).normalized() if flat.length() < 0.05 else flat.normalized()
	sword.transform = Transform3D(Basis(flat, way.cross(flat), way), hilt)
	for side: int in 2:
		var out: float = side * 2.0 - 1.0
		var hand: Vector3 = hilt if side == 1 else (around * pose.left_hand).lerp(hilt - way * 0.95, pose.grip)
		var shoulder: Vector3 = torso.transform * Vector3(SHOULDER.x * out, SHOULDER.y, SHOULDER.z)
		# Its left elbow goes up when both hands are low, to be out of the way of its plates.
		var low: float = 0.0 if side == 1 else pose.grip * clampf((shoulder.y - hand.y) * 0.5, 0.0, 1.0)
		_bend(_upper_arms[side], _forearms[side], shoulder, hand, UPPER_ARM, FOREARM, around * Vector3(out * 1.0, lerpf(-0.6, 0.7, low), lerpf(-0.5, 0.0, low)))
		var sole: Transform3D = get_foot_place(pose, side) if feet.is_empty() else feet[side]
		var foot: Vector3 = sole * (Vector3.UP * ANKLE)
		_bend(_thighs[side], _shins[side], hips + Vector3(HIP * out, -0.1, 0.0), foot, THIGH, SHIN, sole.basis.z + Vector3(out * 0.05, 0.0, 0.0))
		_feet[side].transform = sole
	_hang_plates(delta)
	_wheel.rotate_z(0.7 * delta)


## Its plates lag behind when it moves and fly out when it turns, but its legs always
## push them out of their way, and its arms hold them down. One that is caught between an
## arm and a leg, or above a knee that comes up higher than the belt, slides up under it.
func _hang_plates(delta: float) -> void:
	if _hinges.is_empty():
		return
	var belt: Transform3D = transform * _skirt.transform
	var moved: Vector3 = Vector3.ZERO
	var turning: float = 0.0
	if delta > 0.0:
		moved = (belt.basis.inverse() * (belt.origin - _last_belt.origin) / delta).limit_length(12.0)
		turning = minf(belt.basis.z.angle_to(_last_belt.basis.z) / delta, 14.0)
	_last_belt = belt
	var pushed: Array[float] = []
	for i: int in PLATES:
		pushed.append(_get_limit(i, _thighs, THIGH, false))
	for i: int in PLATES:
		# The ones next to it take it along a bit.
		var least: float = maxf(pushed[i], 0.6 * maxf(pushed[i - 1], pushed[(i + 1) % PLATES]))
		var held: float = _get_limit(i, _forearms, FOREARM, true)
		var most: float = maxf(held, pushed[i])
		var length: float = lerpf(1.0, 0.1, maxf(smoothstep(0.0, 0.5, pushed[i] - held), smoothstep(1.7, 2.2, pushed[i])))
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / PLATES)
		var wanted: float = PLATE_REST - moved.dot(out) * 0.06 - moved.y * 0.05 + turning * 0.06
		if delta > 0.0:
			_swing_speeds[i] += ((wanted - _swings[i]) * 160.0 - _swing_speeds[i] * 11.0) * delta
			_swings[i] += _swing_speeds[i] * delta
		else:
			_swings[i] = wanted
			_swing_speeds[i] = 0.0
		if _swings[i] < least:
			_swings[i] = least
			_swing_speeds[i] = maxf(_swing_speeds[i], 0.0)
		if _swings[i] > most:
			_swings[i] = most
			_swing_speeds[i] = minf(_swing_speeds[i], 0.0)
		_swings[i] = clampf(_swings[i], 0.05, PLATE_MOST)
		_hinges[i].basis = Basis(Vector3.UP, TAU * i / PLATES) * Basis(Vector3.RIGHT, -_swings[i]) * Basis.from_scale(Vector3(1.0, length, 1.0))


## How far a plate stands out where it touches one of these limbs: the least, so that it's
## in front of them, or the most, so that it's behind them.
func _get_limit(i: int, limbs: Array[Node3D], length: float, is_behind: bool) -> float:
	const THICKNESS: float = 0.14
	var into: Transform3D = (_skirt.transform * Transform3D(Basis(Vector3.UP, TAU * i / PLATES), _hinges[i].position)).affine_inverse()
	var half_width: float = PLATE_WIDTHS[i % 4] * 0.5
	var limit: float = PLATE_MOST if is_behind else 0.0
	for limb: Node3D in limbs:
		for at: float in [0.0, 0.15, 0.3, 0.5, 0.7, 0.85, 1.0]:
			# A thigh begins inside of the hips.
			if at < 0.3 and not is_behind:
				continue
			var place: Vector3 = into * (limb.transform * (Vector3.DOWN * length * at))
			var radius: float = (0.72 if at == 1.0 and not is_behind else 0.62) + THICKNESS
			var aside: float = maxf(absf(place.x) - half_width, 0.0)
			if aside >= radius or place.z < (0.0 if is_behind else -1.6):
				continue
			radius = sqrt(radius * radius - aside * aside)
			var distance: float = Vector2(place.y, place.z).length()
			if distance - radius > PLATE_LENGTHS[i % 2]:
				continue
			var angle: float = atan2(place.z, -place.y)
			var share: float = asin(minf(radius / maxf(distance, 0.01), 1.0))
			limit = minf(limit, angle - share) if is_behind else maxf(limit, angle + share)
	return clampf(limit, 0.0, PLATE_MOST)


## Two bones from one place to another, with the joint between them toward `pole`.
func _bend(upper: Node3D, lower: Node3D, from: Vector3, to: Vector3, upper_length: float, lower_length: float, pole: Vector3) -> void:
	var line: Vector3 = to - from
	var distance: float = maxf(line.length(), 0.3)
	var way: Vector3 = line / distance
	# Too far away: it's only held together by magic anyway.
	var stretch: float = maxf(distance / (upper_length + lower_length - 0.02), 1.0)
	var a: float = upper_length * stretch
	var b: float = lower_length * stretch
	distance = maxf(distance, absf(a - b) + 0.02)
	var along: float = (a * a - b * b + distance * distance) / (2.0 * distance)
	var aside: Vector3 = (pole - way * pole.dot(way)).normalized()
	var joint: Vector3 = from + way * along + aside * sqrt(maxf(a * a - along * along, 0.0))
	_place_bone(upper, from, joint, aside, stretch)
	_place_bone(lower, joint, from + way * distance, aside, stretch)


## Bones hang down from their upper end, along local -Y, with their front toward `front`.
func _place_bone(bone: Node3D, from: Vector3, to: Vector3, front: Vector3, stretch: float) -> void:
	var up: Vector3 = (from - to).normalized()
	var side: Vector3 = up.cross(front)
	side = up.cross(Vector3.BACK).normalized() if side.length() < 0.01 else side.normalized()
	bone.transform = Transform3D(Basis(side, up * stretch, side.cross(up)), from)


# ---- Building

func _build() -> void:
	_build_torso()
	_build_head()
	_build_sword()
	_build_skirt()
	_build_second_form()
	for side: int in 2:
		var out: float = side * 2.0 - 1.0
		_build_leg(side)
		_upper_arms[side].add_child(_pieces[side])
		_add_ball(_pieces[side], 1.08, Vector3(out * 0.1, 0.05, 0.0), STEEL)
		_add_cone(_pieces[side], Vector3(out * 0.45, 0.5, 0.0), Vector3(out * 1.1, 1.9, 0.0), 0.42, 0.02, GOLD, 6)
		# What's under it.
		_add_ball(_upper_arms[side], 0.72, Vector3.ZERO, IRON)
		_add_cone(_upper_arms[side], Vector3.DOWN * UPPER_ARM, Vector3.ZERO, 0.52, 0.62, IRON)
		_add_ball(_forearms[side], 0.6, Vector3.ZERO, GOLD)
		_add_cone(_forearms[side], Vector3.DOWN * (FOREARM - 0.25), Vector3.DOWN * 0.2, 0.46, 0.68, STEEL)
		_add_cone(_forearms[side], Vector3.DOWN * (FOREARM - 0.2), Vector3.DOWN * (FOREARM - 0.55), 0.66, 0.6, GOLD)
		_add_ball(_forearms[side], 0.56, Vector3.DOWN * FOREARM, IRON)
	set_awake(true)
	set_danger(false)
	set_breastplate(true)


## A cogwheel with rays of ice and fire, and longer horns.
func _build_second_form() -> void:
	_halo.position = Vector3(0.0, 4.2, -1.75)
	torso.add_child(_halo)
	_halo.add_child(_wheel)
	_add(_wheel, GearMesh.create(HALO_RADIUS, 0.3, 18, 0, BRASS, HALO_RADIUS * 0.74), Transform3D.IDENTITY, BRASS)
	for i: int in 8:
		var out: Vector3 = Vector3.UP.rotated(Vector3.BACK, TAU * i / 8.0)
		if i % 2 == 0:
			_add_cone(_wheel, out * (HALO_RADIUS + 0.05), out * (HALO_RADIUS + 1.35), 0.3, 0.02, ICE, 6)
		else:
			_add_ball(_wheel, 0.34, out * (HALO_RADIUS + 0.5), EMBER)
	_horns.position = Vector3(0.0, 1.5, 0.0)
	head.add_child(_horns)
	for i: int in 6:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0)
		_add_cone(_horns, out * 0.95, Vector3.UP * (2.3 if i % 3 != 0 else 2.9) + out * 1.65, 0.3, 0.02, GOLD, 5)
	_halo.hide()
	_horns.hide()


## A belt, and plates that hang from it: every other one is dark, and a bit further in.
func _build_skirt() -> void:
	_add_cone(_skirt, Vector3(0.0, 0.2, 0.0), Vector3(0.0, 0.6, 0.0), BELT_RADIUS, 1.2, IRON, 16)
	# Its hips, for when they swing up.
	_add_ball(_skirt, 1.05, Vector3(0.0, 0.0, 0.0), IRON)
	_add_cone(_skirt, Vector3(0.0, 0.2, 0.0), Vector3(0.0, 0.42, 0.0), BELT_RADIUS + 0.2, BELT_RADIUS + 0.16, GOLD, 16)
	for i: int in PLATES:
		var is_outer: bool = i % 2 == 0
		var hinge := Node3D.new()
		hinge.position = Vector3.BACK.rotated(Vector3.UP, TAU * i / PLATES) * (BELT_RADIUS if is_outer else BELT_RADIUS - 0.1) + Vector3.UP * BELT_HEIGHT
		_skirt.add_child(hinge)
		_hinges.append(hinge)
		_swings.append(PLATE_REST)
		_swing_speeds.append(0.0)
		var width: float = PLATE_WIDTHS[i % 4]
		var length: float = PLATE_LENGTHS[i % 2]
		_add_box(hinge, Vector3(width, length, 0.12), Transform3D(Basis.IDENTITY, Vector3.DOWN * length * 0.5), STEEL if is_outer else IRON)
		_add_box(hinge, Vector3(width + 0.06, 0.18, 0.2), Transform3D(Basis.IDENTITY, Vector3.DOWN * (length - 0.05)), GOLD)


func _build_torso() -> void:
	_add_cone(torso, Vector3(0.0, 0.4, 0.0), Vector3(0.0, 1.5, 0.0), 1.1, 1.0, IRON)
	# What's left once the breastplate is gone: a cage, with light in it.
	for i: int in 6:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.5) / 6.0)
		_add_cone(torso, out * 0.95 + Vector3.UP * 1.3, out * 1.3 + Vector3.UP * 2.8, 0.14, 0.17, IRON, 6)
	_heart = _add_ball(torso, 0.85, Vector3(0.0, 2.0, 0.0), GLOW)
	torso.add_child(_breastplate)
	_add_cone(_breastplate, Vector3(0.0, 0.6, 0.0), Vector3(0.0, 2.8, 0.0), 1.2, 1.95, STEEL)
	_add_cone(_breastplate, Vector3(0.0, 0.5, 0.0), Vector3(0.0, 0.85, 0.0), 1.36, 1.36, GOLD)
	# The eye that is on all its banners.
	_add_box(_breastplate, Vector3(1.0, 1.0, 0.3), Transform3D(Basis(Vector3.RIGHT, 0.32) * Basis(Vector3.BACK, PI * 0.25), Vector3(0.0, 1.9, 1.52)), GOLD)
	_add_ball(_breastplate, 0.36, Vector3(0.0, 1.9, 1.62), GLOW)
	torso.add_child(_pieces[2])
	_add_cone(_pieces[2], Vector3(0.0, 2.8, 0.0), Vector3(0.0, 3.3, 0.0), 1.95, 0.75, GOLD)
	_add_cone(torso, Vector3(0.0, 2.7, 0.0), Vector3(0.0, 3.2, 0.0), 0.8, 0.6, IRON)


func _build_head() -> void:
	head.position = Vector3(0.0, 3.1, 0.05)
	_add_cone(head, Vector3.ZERO, Vector3(0.0, 1.6, 0.0), 0.85, 1.0, STEEL, 10)
	_add_cone(head, Vector3(0.0, 1.6, 0.0), Vector3(0.0, 2.2, 0.0), 1.0, 0.3, STEEL, 10)
	_add_box(head, Vector3(1.4, 0.34, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, 0.87)), IRON)
	for side: float in [-1.0, 1.0]:
		# Slanted, so that it always looks angry.
		_eyes.append(_add_box(head, Vector3(0.5, 0.2, 0.3), Transform3D(Basis(Vector3.BACK, side * 0.28), Vector3(side * 0.36, 1.07, 0.92)), GLOW))
	_add_box(head, Vector3(0.2, 1.5, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.75, 0.98)), GOLD)
	for i: int in 6:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0)
		_add_cone(head, Vector3(0.0, 1.5, 0.0) + out * 0.95, Vector3(0.0, 2.7, 0.0) + out * 1.2, 0.24, 0.02, GOLD, 5)


## The blade runs along local +Z; its edges are up and down.
func _build_sword() -> void:
	_add_cone(sword, Vector3(0.0, 0.0, -1.7), Vector3(0.0, 0.0, 0.7), 0.17, 0.17, IRON)
	_add_ball(sword, 0.36, Vector3(0.0, 0.0, -1.8), GLOW)
	_add_box(sword, Vector3(0.45, 2.9, 0.4), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.75)), GOLD)
	var straight: float = BLADE_LENGTH - 1.9
	_add_box(sword, Vector3(0.24, 1.0, straight), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.9 + straight * 0.5)), STEEL)
	_fuller = _add_box(sword, Vector3(0.3, 0.26, straight - 0.6), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.9 + straight * 0.5)), IRON)
	var tip := PrismMesh.new()
	tip.size = Vector3(1.0, 1.0, 0.24)
	_add(sword, tip, Transform3D(Basis(Vector3.DOWN, Vector3.BACK, Vector3.LEFT), Vector3(0.0, 0.0, BLADE_LENGTH - 0.5)), STEEL)
	_edge = _add_box(sword, Vector3(0.36, 1.14, straight + 0.1), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.9 + straight * 0.5)), DANGER)


func _build_leg(side: int) -> void:
	var out: float = side * 2.0 - 1.0
	_add_cone(_thighs[side], Vector3.DOWN * THIGH, Vector3.ZERO, 0.58, 0.62, STEEL)
	var shin: Node3D = _shins[side]
	_add_cone(shin, Vector3.DOWN * SHIN, Vector3.ZERO, 0.42, 0.5, IRON)
	var greave := Node3D.new()
	shin.add_child(greave)
	_greaves.append(greave)
	_add_cone(greave, Vector3.DOWN * (SHIN - 0.05), Vector3.DOWN * 0.15, 0.62, 0.8, STEEL)
	_add_ball(greave, 0.72, Vector3(0.0, 0.0, 0.25), GOLD)
	_add_box(greave, Vector3(0.24, 1.7, 0.3), Transform3D(Basis(Vector3.RIGHT, 0.09), Vector3(0.0, -1.05, 0.68)), GOLD)
	var bands := Node3D.new()
	shin.add_child(bands)
	_bands.append(bands)
	for at: float in [0.5, 1.0, 1.5]:
		_add_cone(bands, Vector3.DOWN * (at + 0.14), Vector3.DOWN * (at - 0.14), 0.93, 0.93, WEAK, 12)
	bands.hide()
	_add_box(_feet[side], Vector3(1.25, 0.6, 2.0), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.35)), IRON)
	_add_box(_feet[side], Vector3(1.32, 0.3, 0.7), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 1.08)), GOLD)
	_feet[side].name = "Foot%s" % ("L" if out < 0.0 else "R")


func _add_box(parent: Node3D, size: Vector3, at: Transform3D, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = _add(parent, mesh, at, material)
	instance.set_instance_shader_parameter(&"half_size", size * 0.5)
	return instance


func _add_ball(parent: Node3D, radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	return _add(parent, mesh, Transform3D(Basis.IDENTITY, at), material)


## From one place to another, with its radius at both ends.
func _add_cone(parent: Node3D, from: Vector3, to: Vector3, bottom: float, top: float, material: Material, sides: int = 8) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = from.distance_to(to)
	mesh.radial_segments = sides
	mesh.rings = 0
	var up: Vector3 = (to - from).normalized()
	var turn := Basis.IDENTITY if up.is_equal_approx(Vector3.UP) else Basis(Quaternion(Vector3.UP, up))
	return _add(parent, mesh, Transform3D(turn, (from + to) * 0.5), material)


func _add(parent: Node3D, mesh: Mesh, at: Transform3D, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = at
	instance.material_override = stone if stone != null and material in [STEEL, IRON, GOLD] else material
	parent.add_child(instance)
	if stone == null and material == STEEL and is_ancestor_of(instance) and not _breastplate.is_ancestor_of(instance):
		_steels.append(instance)
	return instance
