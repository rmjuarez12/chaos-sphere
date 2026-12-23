class_name WorldCatalog
extends RefCounted
## Finds every world: all WorldData files in the folder. Also knows what's
## unlocked: clearing a stage opens the next one, on into the next world.

## Tests point it at their own worlds.
static var folder: String = "res://resources/worlds"


static func get_all() -> Array[WorldData]:
	var worlds: Array[WorldData] = []
	for file: String in ResourceLoader.list_directory(folder):
		if file.get_extension() != "tres" and file.get_extension() != "res":
			continue
		var world := load(folder.path_join(file)) as WorldData
		if world != null:
			worlds.append(world)
	worlds.sort_custom(func(a: WorldData, b: WorldData) -> bool: return a.number < b.number)
	return worlds


## Without the ones that are still coming soon.
static func get_playable() -> Array[WorldData]:
	return get_all().filter(func(world: WorldData) -> bool: return world.has_stages())


## The first world if there is none with that id.
static func find(id: String) -> WorldData:
	var worlds: Array[WorldData] = get_playable()
	for world: WorldData in worlds:
		if world.id == id:
			return world
	return worlds[0]


## Null if the stage isn't part of any world.
static func find_with_stage(stage_id: String) -> WorldData:
	for world: WorldData in get_playable():
		if world.stages.any(func(stage: StageData) -> bool: return stage.id == stage_id):
			return world
	return null


## The world after this one, or null if it's the last that can be played.
static func get_next(world: WorldData) -> WorldData:
	for other: WorldData in get_playable():
		if other.number > world.number:
			return other
	return null


## Every stage of every world, in order.
static func get_stages() -> Array[StageData]:
	var stages: Array[StageData] = []
	for world: WorldData in get_playable():
		stages.append_array(world.stages)
	return stages


## The first stage is always open; clearing a stage opens the next one.
static func is_unlocked(stage_id: String, progress: PlayerProgress) -> bool:
	var is_open: bool = true
	for stage: StageData in get_stages():
		var is_cleared: bool = progress != null and progress.is_cleared(stage.id)
		if stage.id == stage_id:
			return is_open or is_cleared
		is_open = is_cleared
	return false


## Finding every shard of a world unlocks its Time Attack.
static func is_time_attack_unlocked(world: WorldData, progress: PlayerProgress) -> bool:
	return world.get_shard_total() > 0 and world.get_shards_missing(progress) == 0


static func get_time_attack_worlds(progress: PlayerProgress) -> Array[WorldData]:
	return get_playable().filter(func(world: WorldData) -> bool: return is_time_attack_unlocked(world, progress))
