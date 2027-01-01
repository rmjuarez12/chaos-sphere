class_name WorldData
extends Resource
## A world: a themed set of stages. To add one, put a new WorldData file in
## res://resources/worlds/ (see WorldCatalog); no code needed. Its last stage's
## next_level_path should be the ending screen.

## Names the world in GameProgress. Must be unique; keep it once players have saves,
## even if the world gets another number (the jungle and the volcano swapped places).
@export var id: String = ""
## Shown as "World 1", and the worlds' order.
@export_range(1, 99, 1) var number: int = 1
@export var display_name: String = ""
## In the order they are played. None yet = coming soon.
@export var stages: Array[StageData] = []
## Plays in its stages. Empty = the usual stage music.
@export var music: AudioStream
## Louder or quieter than the usual stage music, to even out how loud it was recorded.
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var music_gain_db: float = 0.0
## Said on the ending screen once it's cleared, about what comes next.
@export var farewell: String = "On to the next one!"
## A scene that tells what happens before its first stage (which it should lead to). Not in
## Time Attack. Empty = none.
@export_file("*.tscn") var prologue_path: String = ""
## A scene that tells what happens once its last stage is cleared, before the ending screen
## (which it should lead to). Not in Time Attack. Empty = none.
@export_file("*.tscn") var story_path: String = ""
## Time Attack ranks: the characters' run times (see CharacterData) are meant for
## the first world. 1.5 = this world allows half as much time again.
@export_range(0.1, 10.0, 0.05) var run_time_factor: float = 1.0


## The scene that starts one of its stages: the stage itself, unless a prologue comes first.
func get_way_to(stage: StageData, is_time_attack: bool) -> String:
	if stage == stages[0] and not prologue_path.is_empty() and not is_time_attack:
		return prologue_path
	return stage.scene_path


func get_title() -> String:
	var title: String = "World %d" % number
	return title if display_name.is_empty() else "%s: %s" % [title, display_name]


func has_stages() -> bool:
	return not stages.is_empty()


func get_shard_total() -> int:
	return stages.filter(func(stage: StageData) -> bool: return stage.has_shard).size()


func get_shards_missing(progress: PlayerProgress) -> int:
	return stages.filter(func(stage: StageData) -> bool:
		return stage.has_shard and (progress == null or not progress.has_shard(stage.id))).size()


func get_run_rank(character: CharacterData, run_time: float) -> StageRank.Grade:
	return character.get_run_rank(run_time / run_time_factor)
