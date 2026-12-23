class_name PlayerProgress
extends Node
## Progress that outlives a single stage, registered as the GameProgress
## autoload: which stages' Star Shards have been secured, the best time and
## rank of each stage, the best Time Attack runs, the chosen character, and the health carried from one stage to the
## next.
##
## Everything but the game mode, the carried health and the times of the current
## Time Attack run is saved
## to SAVE_PATH as soon as it changes, and loaded when the game starts. Tests
## (scripts run with --script) neither load nor touch the player's save.
##
## Levels reach it with get_node_or_null(^"/root/GameProgress"), so a level
## still runs (without remembering anything) if the autoload is missing.

## A stage's shard was secured for the first time.
signal shard_obtained(stage_id: String)

const SAVE_PATH := "user://progress.json"
## Raise it when the saved data changes shape, and convert older saves in
## _apply(). Saves from a newer version of the game are left alone.
## 2: Time Attack records are kept per world.
const SAVE_VERSION := 2
## The only world there was in version 1.
const FIRST_WORLD := "world_1"

## Id of the CharacterData chosen in the character select. Empty = none yet: the
## ball holds the plain capsule.
var selected_character: String = "":
	set(value):
		if value == selected_character:
			return
		selected_character = value
		_queue_save()

## Time Attack: the stages without coins, other collectibles, gates or messages.
## Its clears aren't recorded with the normal ones. Set by the title's menu.
var is_time_attack: bool = false

## Id of the WorldData last played in. Each stage sets it.
var current_world: String = FIRST_WORLD

## The current run was started by Restart Run, so its opening message was already
## shown.
var is_run_restarted: bool = false

## The last complete run beat an earlier one with the same character.
var is_new_best_run: bool = false

## HP the next stage starts with, set when a stage is cleared.
## 0 = none carried yet: the stage starts with full health.
var carried_health: int = 0

## Seconds the fastest clear took, by stage id.
var _best_times: Dictionary[String, float] = {}
## Best rank, by stage id.
var _best_ranks: Dictionary[String, StageRank.Grade] = {}
## Seconds the fastest complete Time Attack run took, by world and
## character id (see _get_run_key()).
var _best_run_times: Dictionary[String, float] = {}
## Seconds each stage took in the current Time Attack run, by stage id.
var _run_times: Dictionary[String, float] = {}
var _obtained_shards: Dictionary[String, bool] = {}
## File in use. Empty = nothing gets saved.
var _save_path: String = ""
var _is_save_queued: bool = false


func _ready() -> void:
	# A test replaces the SceneTree by its own script.
	if get_tree().get_script() == null:
		use_save_file(SAVE_PATH)


## Replaces the progress by the file's (none if it doesn't exist yet) and saves
## to it from now on.
func use_save_file(path: String) -> void:
	_save_path = ""
	clear()
	var data: Dictionary = SaveFile.read(path)
	if not data.is_empty() and not _apply(data):
		return
	_save_path = path


func has_shard(stage_id: String) -> bool:
	return _obtained_shards.has(stage_id)


## Records the stage's shard. Returns true if it was new.
func mark_shard_obtained(stage_id: String) -> bool:
	if has_shard(stage_id):
		return false
	_obtained_shards[stage_id] = true
	_queue_save()
	shard_obtained.emit(stage_id)
	return true


func get_shard_count() -> int:
	return _obtained_shards.size()


## Stage ids whose shard has been obtained.
func get_obtained_shards() -> PackedStringArray:
	return PackedStringArray(_obtained_shards.keys())


func is_cleared(stage_id: String) -> bool:
	return _best_times.has(stage_id)


## Seconds the fastest clear of the stage took, or -1 if it was never cleared.
func get_best_time(stage_id: String) -> float:
	return _best_times.get(stage_id, -1.0)


## Keeps the time if it's the fastest yet.
func record_time(stage_id: String, time: float) -> void:
	_best_times[stage_id] = minf(time, _best_times.get(stage_id, time))
	_queue_save()


## Best rank the stage was cleared with, or NONE (also for clears from before
## there were ranks).
func get_best_rank(stage_id: String) -> StageRank.Grade:
	return _best_ranks.get(stage_id, StageRank.Grade.NONE)


## Keeps the rank if it's the best yet.
func record_rank(stage_id: String, rank: StageRank.Grade) -> void:
	if rank <= get_best_rank(stage_id):
		return
	_best_ranks[stage_id] = rank
	_queue_save()


## Back to a world's first stage with full health. What was achieved stays.
func start_new_run() -> void:
	carried_health = 0
	_run_times.clear()
	is_new_best_run = false
	is_run_restarted = false


func record_run_time(stage_id: String, time: float) -> void:
	_run_times[stage_id] = time


## Seconds the stage took in this Time Attack run, or -1.
func get_stage_run_time(stage_id: String) -> float:
	return _run_times.get(stage_id, -1.0)


## Seconds this Time Attack run has taken so far.
func get_run_time() -> float:
	var total: float = 0.0
	for time: float in _run_times.values():
		total += time
	return total


## The last stage of the Time Attack run is cleared: keeps its time if it's the
## chosen character's fastest yet in this world.
func finish_run() -> void:
	var time: float = get_run_time()
	var earlier_best: float = get_best_run_time(selected_character)
	is_new_best_run = earlier_best >= 0.0 and time < earlier_best
	if earlier_best < 0.0 or is_new_best_run:
		_best_run_times[_get_run_key(current_world, selected_character)] = time
		_queue_save()


## Seconds the character's fastest complete Time Attack run of the world took, or -1.
func get_best_run_time(character_id: String, world_id: String = current_world) -> float:
	return _best_run_times.get(_get_run_key(world_id, character_id), -1.0)


static func _get_run_key(world_id: String, character_id: String) -> String:
	return "%s/%s" % [world_id, character_id]


## Forgets everything (new game, or tests).
func clear() -> void:
	_obtained_shards.clear()
	_best_times.clear()
	_best_ranks.clear()
	selected_character = ""
	current_world = FIRST_WORLD
	is_time_attack = false
	_best_run_times.clear()
	start_new_run()
	_queue_save()


## Saves once at the end of the frame, however much changes in it.
func _queue_save() -> void:
	if _save_path.is_empty() or _is_save_queued:
		return
	_is_save_queued = true
	_save.call_deferred()


func _save() -> void:
	_is_save_queued = false
	if _save_path.is_empty():
		return
	var rank_letters: Dictionary[String, String] = {}
	for stage_id: String in _best_ranks:
		rank_letters[stage_id] = StageRank.get_letter(_best_ranks[stage_id])
	var error: Error = SaveFile.write(_save_path, {
		"version": SAVE_VERSION,
		"character": selected_character,
		"best_times": _best_times,
		"ranks": rank_letters,
		"best_run_times": _best_run_times,
		"shards": _obtained_shards.keys(),
	})
	if error != OK:
		push_warning("PlayerProgress: couldn't save to %s (%s)." % [_save_path, error_string(error)])


## Takes over saved data, skipping anything that makes no sense. Returns false
## if it comes from a newer version of the game.
func _apply(data: Dictionary) -> bool:
	var version: Variant = data.get("version")
	if version is float and int(version) > SAVE_VERSION:
		push_warning("PlayerProgress: the save is from a newer version. Nothing will be saved.")
		return false
	var character: Variant = data.get("character")
	if character is String:
		selected_character = character
	var times: Variant = data.get("best_times")
	if times is Dictionary:
		for stage_id: String in times:
			if times[stage_id] is float and times[stage_id] >= 0.0:
				_best_times[stage_id] = times[stage_id]
	var run_times: Variant = data.get("best_run_times")
	if run_times is Dictionary:
		var is_per_world: bool = version is float and int(version) >= 2
		for key: String in run_times:
			if run_times[key] is float and run_times[key] > 0.0:
				_best_run_times[key if is_per_world else _get_run_key(FIRST_WORLD, key)] = run_times[key]
	var ranks: Variant = data.get("ranks")
	if ranks is Dictionary:
		for stage_id: String in ranks:
			var rank: StageRank.Grade = StageRank.from_letter(str(ranks[stage_id]))
			if rank != StageRank.Grade.NONE:
				_best_ranks[stage_id] = rank
	var shards: Variant = data.get("shards")
	if shards is Array:
		for stage_id: Variant in shards:
			if stage_id is String:
				_obtained_shards[stage_id] = true
	return true
