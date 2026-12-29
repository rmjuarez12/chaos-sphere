class_name BackdropLoader
extends Node
## Gets a stage ready to show behind a menu while the menu keeps running: loads it
## in the background, then puts it together a few parts per frame.

## The stage is hidden, paused and next to this node in the tree. Call reveal() to
## show it.
signal prepared(backdrop: Node3D)

## Going quickly past a stage in a list doesn't load it.
@export_range(0.0, 1.0, 0.01, "suffix:s") var rest_time: float = 0.12
## How long it may work on the stage in each frame.
@export_range(1.0, 50.0, 0.5, "suffix:ms") var frame_budget: float = 9.0

## Stage to get ready, or empty if there's nothing to do.
var _wanted: String = ""
var _rest_left: float = 0.0
## Stage that's being loaded, which may not be the wanted one any more.
var _loading: String = ""
var _backdrop: Node3D
## Parts that aren't in the stage yet, the next one last, with the parent and the
## owner each of them goes back to.
var _parts: Array[Node] = []
var _parents: Array[Node] = []
var _owners: Array[Node] = []
## Only the stage that's shown may have its sky: there's one for the whole screen.
var _skies: Dictionary[WorldEnvironment, Environment] = {}


func _process(delta: float) -> void:
	_rest_left -= delta
	if not _loading.is_empty():
		if ResourceLoader.load_threaded_get_status(_loading) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var path: String = _loading
		_loading = ""
		var scene := ResourceLoader.load_threaded_get(path) as PackedScene
		if path == _wanted and scene != null:
			_begin(scene)
	elif _backdrop != null:
		_add_parts()
	elif not _wanted.is_empty() and _rest_left <= 0.0:
		_loading = _wanted
		if ResourceLoader.load_threaded_request(_loading) != OK:
			_loading = ""
			_wanted = ""


func _exit_tree() -> void:
	cancel()
	if not _loading.is_empty():
		ResourceLoader.load_threaded_get(_loading)  # or it would never be let go of
		_loading = ""


## Replaces the stage it was working on.
func request(path: String) -> void:
	cancel()
	_wanted = path
	_rest_left = rest_time


func cancel() -> void:
	_wanted = ""
	for part: Node in _parts:
		part.free()
	_parts.clear()
	_parents.clear()
	_owners.clear()
	_skies.clear()
	if _backdrop != null:
		_backdrop.queue_free()
		_backdrop = null


## Shows a prepared stage. Remove the previous one first.
func reveal(backdrop: Node3D) -> void:
	for sky: WorldEnvironment in _skies:
		sky.environment = _skies[sky]
	_skies.clear()
	backdrop.process_mode = Node.PROCESS_MODE_INHERIT
	backdrop.show()


func _begin(scene: PackedScene) -> void:
	_backdrop = StageBackdrop.create(scene)
	for node: Node in _backdrop.find_children("*", "WorldEnvironment", true, false):
		var sky := node as WorldEnvironment
		_skies[sky] = sky.environment
		sky.environment = null
	_take_apart(_backdrop)
	_parts.reverse()
	_parents.reverse()
	_owners.reverse()
	_backdrop.hide()
	_backdrop.process_mode = Node.PROCESS_MODE_DISABLED
	add_sibling(_backdrop)


## Takes the parts out of the stage and of the plain nodes that only hold parts.
## Parts are never split themselves: they may need their children from the start.
func _take_apart(holder: Node) -> void:
	for part: Node in holder.get_children():
		_parts.append(part)
		_parents.append(holder)
		_owners.append(part.owner)
		part.owner = null
		holder.remove_child(part)
		if part.scene_file_path.is_empty() and part.get_class() == "Node3D" \
				and (part.get_script() == null or part is StageLook):
			_take_apart(part)


func _add_parts() -> void:
	var stop_at: int = Time.get_ticks_usec() + int(frame_budget * 1000.0)
	while not _parts.is_empty():
		var part: Node = _parts.pop_back()
		(_parents.pop_back() as Node).add_child(part)
		part.owner = _owners.pop_back()
		if Time.get_ticks_usec() >= stop_at:
			return
	var backdrop: Node3D = _backdrop
	_backdrop = null
	_wanted = ""
	prepared.emit(backdrop)
