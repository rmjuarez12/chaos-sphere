@tool
class_name WardenArmorPiece
extends Mushroom
## A dome of the Warden's armor that has come loose, crashed down on the floor of its hall
## and still hums with its magic: like a Mushroom, it throws the ball to the same spot
## every time. It flies as a mere picture; it's solid from when it lands.
## Origin: the very top of the dome.

signal landed

const FALL_TIME: float = 0.65
const RETURN_TIME: float = 0.4
## On the Warden it's smaller than on the floor.
const WORN_SIZE: float = 0.68
const RIM: Material = preload("res://materials/stages/warden_weak.tres")

enum Phase { AWAY, FALLING, LYING, RETURNING }

var phase: Phase = Phase.AWAY

var _from: Vector3
var _place: Vector3
var _time: float = 0.0
var _turn := Basis.IDENTITY
var _rim: MeshInstance3D


func _ready() -> void:
	super()
	put_away()


## `from`: where it was worn. `place`: on the floor. It will throw the ball at `target`,
## with its middle there. All seen from its parent.
func drop(from: Vector3, place: Vector3, target: Vector3, ball_radius: float, material: Material) -> void:
	cap_material = material
	stem_material = FortressPiece.IRON
	_rebuild()
	var way: Vector3 = (target - place) * Vector3(1.0, 0.0, 1.0)
	_turn = Basis.looking_at(way.normalized())
	carry = way.length()
	rise = target.y - height - ball_radius
	_from = from
	_place = place * Vector3(1.0, 0.0, 1.0) + Vector3.UP * height
	_time = 0.0
	phase = Phase.FALLING
	_fly(0.0)
	show()
	reset_physics_interpolation()


## Back to where it came from.
func take_back() -> void:
	if phase == Phase.LYING:
		process_mode = Node.PROCESS_MODE_DISABLED
		phase = Phase.RETURNING
		_time = 0.0
	elif phase == Phase.FALLING:
		put_away()


func put_away() -> void:
	phase = Phase.AWAY
	_ball_throw.stop()
	hide()
	if not Engine.is_editor_hint():
		position = Vector3.DOWN * 8.0
		process_mode = Node.PROCESS_MODE_DISABLED


func is_throwing() -> bool:
	return _ball_throw._ball != null


## The ball has arrived: it doesn't steer it anymore.
func let_go_of_ball() -> void:
	_ball_throw.stop()


## Called by whoever has dropped it, since it doesn't run by itself in the air.
func advance(delta: float) -> void:
	if phase == Phase.AWAY:
		return
	_time += delta
	match phase:
		Phase.FALLING:
			_fly(minf(_time / FALL_TIME, 1.0))
			if _time >= FALL_TIME:
				phase = Phase.LYING
				process_mode = Node.PROCESS_MODE_INHERIT
				_wobble()
				landed.emit()
		Phase.LYING:
			_rim.scale = Vector3.ONE * (1.0 + 0.05 * sin(_time * 9.0))
		Phase.RETURNING:
			_fly(1.0 - _time / RETURN_TIME)
			if _time >= RETURN_TIME:
				put_away()


## 0 = still worn, 1 = on the floor. Up a bit first, turning over once.
func _fly(share: float) -> void:
	var at: Vector3 = _from.lerp(_place, share)
	at.y = lerpf(_from.y, _place.y, share * share) + 5.0 * share * (1.0 - share)
	var size: float = lerpf(WORN_SIZE, 1.0, share)
	transform = Transform3D((_turn * Basis(Vector3.RIGHT, -TAU * (1.0 - share))).scaled(Vector3.ONE * size), at)


## Around the dome: what shines yellow is of use to the ball.
func _rebuild() -> void:
	super()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.9
	torus.outer_radius = radius * 1.1
	torus.rings = 32
	torus.ring_segments = 8
	torus.material = RIM
	_rim = MeshInstance3D.new()
	_rim.mesh = torus
	_rim.position = Vector3.UP * 0.08
	_cap.add_child(_rim)
