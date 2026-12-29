@tool
class_name ArenaGate
extends RockDoor
## Columns of rock that shoot up behind the ball once it's in the boss's arena, so
## that nobody can sit out the fight. They sink again when the ball falls and has
## to come back in, and once the boss is beaten. Before the ball has reached the
## boss's checkpoint they are up as well: there's no fight without it.
## Place it where it stands while it's closed: it hides itself.

## How much of them is left to see once the camera is on the other side.
const CUT_AWAY: float = 0.1
## Share of the width and of the height of each column.
const COLUMNS: PackedVector2Array = [Vector2(0.32, 0.86), Vector2(0.38, 1.0), Vector2(0.3, 0.8)]

## Height of what's to see of the columns: 1 = all.
var _shown: float = 1.0
var _middles: Dictionary[MeshInstance3D, float] = {}


func _ready() -> void:
	super()
	if Engine.is_editor_hint() or guardian == null:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS  # it closes during the boss's opening scene
	is_open = _should_be_open()
	if is_open:
		position = _open_place()


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or guardian == null or is_open == _should_be_open():
		return
	if is_open:
		_close()
	else:
		_open()


## Out of the way of a camera that looks into the arena from outside.
func _process(delta: float) -> void:
	if Engine.is_editor_hint() or guardian == null:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	var is_behind: bool = guardian.is_ball_shut_in() and camera != null and to_local(camera.global_position).z > -1.0
	_shown = move_toward(_shown, CUT_AWAY if is_behind else 1.0, delta * 4.0)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not _middles.has(mesh):
			_middles[mesh] = mesh.position.y
		mesh.scale.y = _shown
		mesh.position.y = _middles[mesh] * _shown


## Also for a ball that got in without the checkpoint, so it can go back for it.
func _should_be_open() -> bool:
	return not guardian.is_ball_shut_in() and (guardian.is_unlocked() or guardian.is_ball_inside())


func _build() -> void:
	var from: float = -size.x * 0.5
	for i in COLUMNS.size():
		var column := Vector3(COLUMNS[i].x * size.x, COLUMNS[i].y * size.y, size.z * (1.0 - 0.12 * (i % 2)))
		_add_box(column, Transform3D(Basis.IDENTITY, Vector3(from + column.x * 0.5, column.y * 0.5, 0.0)))
		from += column.x
