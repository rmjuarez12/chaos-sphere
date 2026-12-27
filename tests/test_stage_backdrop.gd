extends SceneTree
## Headless check that every stage of every world can be shown behind the stage
## select: without its rules and player, and without a single error.
## Run: godot --headless --path . --script res://tests/test_stage_backdrop.gd

var _failures: int = 0


## Script errors don't stop a headless run, so they're counted.
class ErrorCounter extends Logger:
	var count: int = 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1


func _initialize() -> void:
	await process_frame
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	for stage: StageData in WorldCatalog.get_stages():
		errors.count = 0
		var backdrop: Node3D = StageBackdrop.create(load(stage.scene_path))
		root.add_child(backdrop)
		for _i in 20:
			await physics_frame
		_check(errors.count == 0, "%s shows without errors (%d)" % [stage.id, errors.count])
		var bounds: AABB = StageBackdrop.get_bounds(backdrop)
		_check(bounds.has_volume(), "and has a size")
		var distance: float = bounds.size.length()
		StageBackdrop.surround(backdrop, bounds.get_center(), distance)
		for wall: Node in backdrop.find_children("*", "MeshInstance3D", true, false):
			if wall is CraterWall and (wall as CraterWall).is_around(bounds.get_center()):
				_check((wall as CraterWall).radius > distance and (wall as CraterWall).lean >= 0.0, "with the camera inside its crater")
		backdrop.free()
		await process_frame
	OS.remove_logger(errors)
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
