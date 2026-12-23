class_name StageData
extends Resource
## One stage in a world's list (see WorldData).

## The stage's Level.stage_id, which GameProgress stores its results under. Must
## be unique across all worlds; keep it once players have saves.
@export var id: String = ""
@export var display_name: String = ""
@export_file("*.tscn") var scene_path: String = ""
@export var has_shard: bool = false
