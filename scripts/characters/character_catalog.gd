class_name CharacterCatalog
extends RefCounted
## Finds every playable character: all CharacterData files in FOLDER.

const FOLDER := "res://resources/characters"


static func get_all() -> Array[CharacterData]:
	var characters: Array[CharacterData] = []
	for file: String in ResourceLoader.list_directory(FOLDER):
		if file.get_extension() != "tres" and file.get_extension() != "res":
			continue
		var character := load(FOLDER.path_join(file)) as CharacterData
		if character != null:
			characters.append(character)
	characters.sort_custom(func(a: CharacterData, b: CharacterData) -> bool: return a.order < b.order)
	return characters


## Null if there is none with that id.
static func find(id: String) -> CharacterData:
	for character: CharacterData in get_all():
		if character.id == id:
			return character
	return null


## The character chosen in the character select, or null if there is none.
static func get_selected(from: Node) -> CharacterData:
	var progress := from.get_node_or_null(^"/root/GameProgress") as PlayerProgress
	if progress == null or progress.selected_character.is_empty():
		return null
	return find(progress.selected_character)
