@tool
class_name ChessClock
extends FortressPiece
## Giant chess clock that keeps time with a ChessBoard: on every move its hands jump on
## and the buttons on top swap, so you can see the beat from afar.
## Looks toward +Z. Origin: middle of the floor below it.

const CASE: Material = preload("res://materials/stages/fortress_wood.tres")
const CASE_FOOT: Material = preload("res://materials/stages/fortress_wood_dark.tres")
const WHITE_PAINT: Material = preload("res://materials/stages/chess_white.tres")
const JUMPS: int = 12

@export var board: ChessBoard
@export_range(1.0, 30.0, 0.5, "suffix:m") var width: float = 7.0:
	set(value):
		width = value
		queue_rebuild()
## Of the plinth below it. 0 = none.
@export_range(0.0, 60.0, 0.5, "suffix:m") var plinth: float = 0.0:
	set(value):
		plinth = value
		queue_rebuild()

var _hands: Array[Node3D] = []
var _buttons: Array[Node3D] = []


func _ready() -> void:
	super()
	set_process(not Engine.is_editor_hint())


func _process(delta: float) -> void:
	if board == null:
		return
	var moves: float = board.get_beat(board.time) + smoothstep(0.0, 0.35, board.get_move(board.time))
	for i: int in _hands.size():
		_hands[i].rotation.z = -TAU / JUMPS * moves * (1.0 if i == 0 else 1.0 / JUMPS) - i * 0.9
		var is_down: bool = roundi(moves) % 2 == i
		_buttons[i].position.y = move_toward(_buttons[i].position.y, width * (0.56 if is_down else 0.62), delta * 4.0)


func _build() -> void:
	_hands.clear()
	_buttons.clear()
	var w: float = width
	if plinth > 0.0:
		_box(Vector3(w * 1.2, 0.5, w * 0.5), Vector3.DOWN * 0.25, GOLD)
		_box(Vector3(w * 1.15, plinth - 0.4, w * 0.45), Vector3.DOWN * (plinth + 0.4) * 0.5, STONE)
	_box(Vector3(w * 1.08, w * 0.07, w * 0.4), Vector3(0.0, w * 0.035, 0.0), CASE_FOOT)
	_box(Vector3(w, w * 0.5, w * 0.32), Vector3(0.0, w * 0.31, 0.0), CASE)
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(side * w * 0.25, w * 0.31, w * 0.16)
		_cone_between(middle - Vector3.BACK * 0.1, middle + Vector3.BACK * w * 0.03, w * 0.21, w * 0.21, GOLD, 24)
		_cone_between(middle, middle + Vector3.BACK * w * 0.04, w * 0.18, w * 0.18, WHITE_PAINT, 24)
		var hand := Node3D.new()
		hand.position = middle + Vector3.BACK * w * 0.048
		var pointer := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(w * 0.02, w * 0.16, w * 0.012)
		bar.material = IRON
		pointer.mesh = bar
		pointer.position.y = w * 0.06
		hand.add_child(pointer)
		_add_generated(hand)
		_hands.append(hand)
		for i: int in 4:
			var out: Vector3 = Vector3.UP.rotated(Vector3.BACK, TAU * i / 4.0)
			var dash := MeshInstance3D.new()
			var tick := BoxMesh.new()
			tick.size = Vector3(w * 0.016, w * 0.035, w * 0.01)
			tick.material = IRON
			dash.mesh = tick
			dash.transform = Transform3D(Basis(Vector3.BACK, TAU * i / 4.0), middle + out * w * 0.15 + Vector3.BACK * w * 0.042)
			_add_generated(dash)
		var button := _box(Vector3(w * 0.12, w * 0.12, w * 0.12), Vector3(side * w * 0.25, w * 0.62, 0.0), GOLD)
		_buttons.append(button)
