@tool
class_name ChessBoard
extends StagePiece
## Floor made of big squares, and the clock for the ChessPieces on it (its children):
## they all rest at the same time, and all move at the same time, once per beat.
## Origin: middle of the start edge of the top. It runs toward -Z. Square (0, 0) is the
## one at the start on the left; x counts to the right, y ahead.

## Must match the floor material's tile_size.
const SQUARE: float = 4.0

@export_range(1, 20, 1) var columns: int = 5:
	set(value):
		columns = value
		queue_rebuild()
@export_range(1, 30, 1) var rows: int = 8:
	set(value):
		rows = value
		queue_rebuild()
@export_range(0.1, 5.0, 0.05, "suffix:m") var thickness: float = 1.0:
	set(value):
		thickness = value
		queue_rebuild()

@export_group("Rhythm")
## From one move to the next.
@export_range(0.5, 20.0, 0.05, "suffix:s") var beat: float = 2.4
## How much of that the moves take. They come at the end of the beat, after the
## marks on the floor have shown where they lead.
@export_range(0.1, 10.0, 0.05, "suffix:s") var move_time: float = 0.9

## Since the start.
var time: float = 0.0

var width: float:
	get: return columns * SQUARE
var length: float:
	get: return rows * SQUARE


func _ready() -> void:
	super()
	set_physics_process(not Engine.is_editor_hint())


func _physics_process(delta: float) -> void:
	time += delta


## Middle of a square, seen from the board.
func get_place(square: Vector2) -> Vector3:
	return Vector3((square.x + 0.5) * SQUARE - width * 0.5, 0.0, -(square.y + 0.5) * SQUARE)


## Which beat it is, at some time.
func get_beat(at: float) -> int:
	return floori(at / beat)


## How much of the warning before the move has gone by, 0 to 1.
func get_warning(at: float) -> float:
	return clampf(fposmod(at, beat) / (beat - move_time), 0.0, 1.0)


## How far the move is, 0 to 1.
func get_move(at: float) -> float:
	return clampf((fposmod(at, beat) - beat + move_time) / move_time, 0.0, 1.0)


func _build() -> void:
	_add_floor_box(Vector3(width, thickness, length), Transform3D(Basis.IDENTITY, Vector3(0.0, -thickness * 0.5, -length * 0.5)))


func _default_material() -> Material:
	return preload("res://materials/stages/chess_floor.tres")
