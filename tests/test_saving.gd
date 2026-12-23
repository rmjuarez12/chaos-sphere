extends SceneTree
## Headless check for saving: progress survives a restart, a damaged file falls
## back to the backup, and tests never touch the player's own save.
## Run: godot --headless --path . --script res://tests/test_saving.gd

const PATH := "user://test_progress.json"

var _failures: int = 0


func _initialize() -> void:
	var player_save: String = _content(PlayerProgress.SAVE_PATH)
	_remove_files()
	await process_frame  # nothing is in the tree before the first frame

	print("  -- a real clear")
	var progress: PlayerProgress = root.get_node("GameProgress")
	_check(progress._save_path.is_empty(), "off during tests")
	progress.mark_shard_obtained("stage_04")
	await process_frame
	progress.use_save_file(PATH)
	_check(progress.get_shard_count() == 0 and not FileAccess.file_exists(PATH), "no file yet: a clean start")
	progress.selected_character = "pip"
	await process_frame
	_check(FileAccess.file_exists(PATH), "choosing a character saves")
	await _clear_stage_3()
	var time: float = progress.get_best_time("stage_03")
	_check(progress.get_best_rank("stage_03") == StageRank.Grade.S, "ranked S: fast and unhurt")
	progress.record_run_time("stage_01", 99.5)
	progress.finish_run()
	await process_frame
	progress.carried_health = 40

	print("  -- the next start")
	progress = _restart()
	_check(progress.selected_character == "pip", "same character")
	_check(progress.is_cleared("stage_03") and not progress.is_cleared("stage_01"), "cleared stages")
	_check(time > 0.0 and is_equal_approx(progress.get_best_time("stage_03"), time), "best time (%.2f s)" % time)
	_check(progress.get_obtained_shards() == PackedStringArray(["stage_03"]), "shard")
	_check(progress.get_best_run_time("pip") == 99.5 and progress.get_best_run_time("bolt") < 0.0 and progress.get_run_time() == 0.0, "best Time Attack run, not the current one")
	_check(progress.carried_health == 0, "but not the health of the last run")
	_check(progress.get_best_rank("stage_03") == StageRank.Grade.S and progress.get_best_rank("stage_01") == StageRank.Grade.NONE, "rank")
	progress.record_time("stage_03", time + 5.0)
	progress.record_rank("stage_03", StageRank.Grade.C)
	await process_frame
	progress = _restart()
	_check(is_equal_approx(progress.get_best_time("stage_03"), time)
		and progress.get_best_rank("stage_03") == StageRank.Grade.S, "a slower time or lower rank changes nothing")

	print("  -- damaged files (warnings are expected here)")
	progress.record_time("stage_01", 12.0)
	await process_frame  # the save before this one is the backup now
	_write("{\"version\": 1, \"best_ti")
	progress = _restart()
	_check(progress.is_cleared("stage_03") and not progress.is_cleared("stage_01"), "cut short: the backup loads")
	progress.record_time("stage_02", 20.0)
	await process_frame
	_check(not SaveFile._parse(PATH + SaveFile.BACKUP_SUFFIX).is_empty(), "and isn't replaced by the damaged one")
	progress = _restart()
	_check(progress.is_cleared("stage_02") and progress.is_cleared("stage_03"), "saving goes on")
	_write(JSON.stringify({"version": 1, "character": 3, "best_times": {"stage_01": "fast", "stage_02": 9.5, "stage_03": -1},
		"best_run_times": {"bolt": "quick", "pip": -3},
		"ranks": {"stage_01": "Z", "stage_02": "B", "stage_03": 4},
		"shards": [7, "stage_05"]}))
	progress = _restart()
	_check(progress.selected_character.is_empty() and not progress.is_cleared("stage_01") and not progress.is_cleared("stage_03")
		and is_equal_approx(progress.get_best_time("stage_02"), 9.5) and progress.has_shard("stage_05")
		and progress.get_best_run_time("bolt") < 0.0 and progress.get_best_run_time("pip") < 0.0
		and progress.get_best_rank("stage_01") == StageRank.Grade.NONE and progress.get_best_rank("stage_02") == StageRank.Grade.B
		and progress.get_best_rank("stage_03") == StageRank.Grade.NONE and progress.get_shard_count() == 1, "values that make no sense are skipped")

	print("  -- a save from before there were worlds")
	_write(JSON.stringify({"version": 1, "character": "pip", "best_times": {"stage_01": 11.0}, "ranks": {"stage_01": "A"},
		"best_run_times": {"pip": 99.5}, "shards": ["stage_04"]}))
	progress = _restart()
	_check(progress.get_best_run_time("pip", "world_1") == 99.5 and progress.get_best_run_time("pip", "world_2") < 0.0, "its Time Attack record is World 1's")
	_check(progress.is_cleared("stage_01") and progress.get_best_rank("stage_01") == StageRank.Grade.A and progress.has_shard("stage_04"), "times, ranks and shards stay")
	progress.selected_character = "bolt"
	await process_frame
	progress = _restart()
	_check(progress.get_best_run_time("pip", "world_1") == 99.5, "also once it's saved again")

	var newer: String = JSON.stringify({"version": PlayerProgress.SAVE_VERSION + 1, "best_times": {"stage_01": 5.0}})
	_write(newer)
	progress = _restart()
	progress.record_time("stage_02", 3.0)
	await process_frame
	_check(_content(PATH) == newer, "a save from a newer version is left alone")

	_check(_content(PlayerProgress.SAVE_PATH) == player_save, "the player's own save wasn't touched")
	_remove_files()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _clear_stage_3() -> void:
	var level: Level = load("res://scenes/levels/stage_03.tscn").instantiate()
	level.next_level_path = ""
	level.start_sequence = null
	level.intro_dialogue = null
	level.results_screen = null
	root.add_child(level)
	for _i in 100:
		if level.state == Level.State.PLAYING:
			break
		await physics_frame
	for node: Node in level.find_children("*", "Area3D", true, false):
		if node is Coin or node is StarShard:
			node.call("_on_body_entered", level.ball)
	level.level_timer.elapsed_time = 21.5
	level._on_goal_reached(level.ball)
	_check(level.state == Level.State.GOAL_REACHED, "stage 3 cleared")
	await process_frame
	level.free()


## A new PlayerProgress, as if the game had just started.
func _restart() -> PlayerProgress:
	root.get_node("GameProgress").free()
	var progress := PlayerProgress.new()
	progress.name = "GameProgress"
	root.add_child(progress)
	progress.use_save_file(PATH)
	return progress


func _write(content: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(content)
	file.close()


func _content(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _remove_files() -> void:
	for suffix: String in ["", SaveFile.TEMP_SUFFIX, SaveFile.BACKUP_SUFFIX]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
