@tool
class_name ArenaGate
extends RockDoor
## Columns of rock that shoot up behind the ball once it's in the boss's arena, so
## that nobody can sit out the fight. They sink again when the ball falls and has
## to come back in, and once the boss is beaten.
## Place it where it stands while it's closed: it hides itself.

## Share of the width and of the height of each column.
const COLUMNS: PackedVector2Array = [Vector2(0.32, 0.86), Vector2(0.38, 1.0), Vector2(0.3, 0.8)]


func _ready() -> void:
	super()
	if Engine.is_editor_hint() or guardian == null:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS  # it closes during the boss's opening scene
	is_open = true
	position = _open_place()
	guardian.ball_shut_in.connect(_close)
	guardian.ball_let_out.connect(_open)


func _build() -> void:
	var from: float = -size.x * 0.5
	for i in COLUMNS.size():
		var column := Vector3(COLUMNS[i].x * size.x, COLUMNS[i].y * size.y, size.z * (1.0 - 0.12 * (i % 2)))
		_add_box(column, Transform3D(Basis.IDENTITY, Vector3(from + column.x * 0.5, column.y * 0.5, 0.0)))
		from += column.x
