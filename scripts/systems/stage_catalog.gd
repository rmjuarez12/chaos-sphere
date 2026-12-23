class_name StageCatalog
extends RefCounted
## The game's stages in order, for screens that list them. `id` is the stage's
## Level.stage_id, which GameProgress stores its results under.

const STAGES: Array[Dictionary] = [
	{"id": "stage_01", "name": "Stage 1", "path": "res://scenes/levels/stage_01.tscn", "has_shard": false},
	{"id": "stage_02", "name": "Stage 2", "path": "res://scenes/levels/stage_02.tscn", "has_shard": false},
	{"id": "stage_03", "name": "Stage 3", "path": "res://scenes/levels/stage_03.tscn", "has_shard": true},
	{"id": "stage_04", "name": "Stage 4", "path": "res://scenes/levels/stage_04.tscn", "has_shard": true},
	{"id": "stage_05", "name": "Stage 5", "path": "res://scenes/levels/stage_05.tscn", "has_shard": true},
]


## The first stage is always open; clearing a stage opens the next one.
static func is_unlocked(index: int, progress: PlayerProgress) -> bool:
	if index == 0:
		return true
	return progress != null and (progress.is_cleared(STAGES[index - 1]["id"]) or progress.is_cleared(STAGES[index]["id"]))


## Finding the shard of every stage that has one unlocks Time Attack.
static func is_time_attack_unlocked(progress: PlayerProgress) -> bool:
	return progress != null and STAGES.all(func(stage: Dictionary) -> bool:
		return not stage["has_shard"] or progress.has_shard(stage["id"]))


static func get_shard_total() -> int:
	return STAGES.filter(func(stage: Dictionary) -> bool: return stage["has_shard"]).size()
