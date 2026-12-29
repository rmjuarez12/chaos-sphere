@tool
class_name SectionGate
extends StagePiece
## Portcullis with a magic barrier that closes off the next part of a stage until every coin of its
## section is collected. It only shows and blocks; the level counts the coins
## and calls set_coins_left().
## Origin: middle of the bottom edge. The gate spans local X and is read from +Z,
## the side the ball comes from.
##
## Every coin of the section must be reachable from the gate (no one-way drop
## in between), or a player who missed one is stuck.

signal opened

const IRON_MATERIAL: Material = preload("res://materials/hazard_iron.tres")
const TIP_MATERIAL: Material = preload("res://materials/goal_gold.tres")
## Roughly how far apart the upright bars are; they always fit the width.
const BAR_SPACING: float = 0.8
const BAR_THICKNESS: float = 0.09
const BARRIER_THICKNESS: float = 0.04
## The sign hangs in front of the bars, this far above the middle, where the padlock is.
const SIGN_RISE: float = 1.45
const SIGN_DISTANCE: float = 0.35
## Room for the sign at its full size; a narrower gate has a smaller one.
const SIGN_WIDTH: float = 5.0
## The points on top of the bars.
const TIP_HEIGHT: float = 0.3
## How far the wings reach below the floor.
const WING_DROP: float = 1.0

## Parent node of the coins that open this gate.
@export var section: Node

@export_range(0.5, 50.0, 0.1, "suffix:m") var width: float = 4.0:
	set(value):
		width = value
		queue_rebuild()
## Pip gets about 5 m over the floor in front, so it takes more where there's
## something to take off from. Lower only where something above the gate leaves no
## room to fly through. See tests/test_gates.gd.
@export_range(0.5, 20.0, 0.1, "suffix:m") var height: float = 5.6:
	set(value):
		height = value
		queue_rebuild()
@export_range(0.05, 5.0, 0.05, "suffix:m") var thickness: float = 0.3:
	set(value):
		thickness = value
		queue_rebuild()

@export_group("Wings")
## The barrier goes on this far next to the gate, seen from the front, so that
## nobody flies around its end. For sides over a drop; 0 where a wall stands.
@export_range(0.0, 20.0, 0.1, "suffix:m") var left_wing: float = 0.0:
	set(value):
		left_wing = value
		queue_rebuild()
@export_range(0.0, 20.0, 0.1, "suffix:m") var right_wing: float = 0.0:
	set(value):
		right_wing = value
		queue_rebuild()

@export_group("Sign")
## Sign text while closed; %d = coins left in the section.
@export var closed_text: String = "%d COINS LEFT"
@export var closed_text_single: String = "1 COIN LEFT"

@export_group("Opening")
## How long the barrier takes to sink into the floor (it stops blocking at once).
@export_range(0.0, 5.0, 0.05, "suffix:s") var open_duration: float = 0.4
## Sound when it opens. Swap for any AudioStream, or clear it for none.
@export var open_sound: AudioStream = preload("res://assets/audio/gate_open.wav")

var is_open: bool = false

## Of the gate and its wings.
var _barrier_shapes: Array[CollisionShape3D] = []
var _barrier_mesh: MeshInstance3D
var _open_tween: Tween

@onready var _sign: Label3D = $Sign
@onready var _sound_player: AudioStreamPlayer3D = $OpenSound


## True if the coin belongs to this gate's section.
func needs(coin: Coin) -> bool:
	return section != null and section.is_ancestor_of(coin)


## Updates the sign, and opens (0 left) or closes the gate.
func set_coins_left(coins_left: int) -> void:
	if coins_left > 0:
		_sign.text = closed_text_single if coins_left == 1 else closed_text % coins_left
		_set_open(false)
	else:
		_set_open(true)


func _set_open(open: bool) -> void:
	_sign.visible = not open
	if open == is_open:
		return
	is_open = open
	for shape: CollisionShape3D in _barrier_shapes:
		shape.set_deferred(&"disabled", open)
	if _open_tween != null:
		_open_tween.kill()
	if not open:
		_barrier_mesh.position.y = height * 0.5
		_barrier_mesh.show()
		return
	_open_tween = create_tween()
	_open_tween.tween_property(_barrier_mesh, "position:y", -height * 0.5 - 0.4, open_duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_open_tween.tween_callback(_barrier_mesh.hide)
	if open_sound != null:
		_sound_player.stream = open_sound
		_sound_player.play()
	opened.emit()


func _build() -> void:
	_barrier_mesh = _add_shape_and_mesh(_box_shape(), _box_mesh(),
		Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.5, 0.0)))
	# Animated every frame when opening; physics interpolation would only lag.
	_barrier_mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_barrier_mesh.set_instance_shader_parameter(&"half_size", Vector3(width, height, BARRIER_THICKNESS) * 0.5)
	var barrier_shape := _generated_nodes[0] as CollisionShape3D
	_barrier_shapes = [barrier_shape]
	# Up to the tips of the bars.
	(barrier_shape.shape as BoxShape3D).size.y += TIP_HEIGHT
	barrier_shape.position.y += TIP_HEIGHT * 0.5
	_add_bars()
	if left_wing > 0.0:
		_add_wing(-1.0, left_wing)
	if right_wing > 0.0:
		_add_wing(1.0, right_wing)
	var sign_node := get_node_or_null("Sign") as Label3D
	if sign_node != null:
		sign_node.position = Vector3(0.0, height * 0.5 + SIGN_RISE, SIGN_DISTANCE)
		sign_node.scale = Vector3.ONE * minf(1.0, width / SIGN_WIDTH)


## A piece of barrier next to the gate that sinks with it.
func _add_wing(side: float, length: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, height + TIP_HEIGHT + WING_DROP, thickness)
	var collision_shape := CollisionShape3D.new()
	collision_shape.shape = shape
	collision_shape.position = Vector3(side * (width + length) * 0.5, (height + TIP_HEIGHT - WING_DROP) * 0.5, 0.0)
	_add_generated(collision_shape)
	_barrier_shapes.append(collision_shape)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(length, height + WING_DROP, BARRIER_THICKNESS)
	mesh.material = _material()
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = Vector3(side * (width + length) * 0.5, -WING_DROP * 0.5, 0.0)
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	instance.set_instance_shader_parameter(&"half_size", mesh.size * 0.5)
	instance.set_instance_shader_parameter(&"has_padlock", false)
	_barrier_mesh.add_child(instance)


## The iron bars, as children of the barrier so they sink with it.
func _add_bars() -> void:
	# An even number leaves the middle free for the padlock.
	var uprights: int = maxi(1, roundi(width / BAR_SPACING * 0.5)) * 2
	var step: float = (width - BAR_THICKNESS) / (uprights - 1)
	var bars := SurfaceTool.new()
	bars.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tips := SurfaceTool.new()
	tips.begin(Mesh.PRIMITIVE_TRIANGLES)
	var upright := BoxMesh.new()
	upright.size = Vector3(BAR_THICKNESS, height, BAR_THICKNESS)
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = BAR_THICKNESS
	tip.height = TIP_HEIGHT
	tip.radial_segments = 8
	tip.rings = 1
	for i: int in uprights:
		var x: float = (i - (uprights - 1) * 0.5) * step
		MeshBuilder.append(bars, upright, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0)))
		MeshBuilder.append(tips, tip, Transform3D(Basis.IDENTITY, Vector3(x, (height + tip.height) * 0.5, 0.0)))
	var crossbar := BoxMesh.new()
	# Its ends lie just inside the outer bars, or they would flicker.
	crossbar.size = Vector3(width - 0.0004, BAR_THICKNESS, BAR_THICKNESS * 1.4)
	for share: float in [-0.4, 0.4]:
		MeshBuilder.append(bars, crossbar, Transform3D(Basis.IDENTITY, Vector3(0.0, height * share, 0.0)))
	bars.set_material(IRON_MATERIAL)
	tips.set_material(TIP_MATERIAL)
	for surface: SurfaceTool in [bars, tips]:
		var instance := MeshInstance3D.new()
		instance.mesh = surface.commit()
		instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_barrier_mesh.add_child(instance)


func _box_shape() -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, thickness)
	return shape


func _box_mesh() -> BoxMesh:
	var mesh := BoxMesh.new()
	# Thin, so the bars stand out from it, and it ends inside the outer ones.
	mesh.size = Vector3(width - 0.02, height, BARRIER_THICKNESS)
	mesh.material = _material()
	return mesh


func _default_material() -> Material:
	return preload("res://materials/locked_barrier.tres")
