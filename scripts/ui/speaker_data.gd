class_name SpeakerData
extends Resource
## Somebody who talks in a DialogueBox: a name and a face. Bosses and others have a file in
## res://resources/speakers/, named after their id; playable characters need none.

const FOLDER := "res://resources/speakers"
## The chosen character...
const PLAYER := "player"
## ...and the next one in the character select, who is there in the story too.
const PARTNER := "partner"

@export var display_name: String = ""
## Square, like the characters' own.
@export var portrait: Texture2D


## `id`: PLAYER, PARTNER, a character's id ("bolt") or the name of a file in FOLDER
## ("warden"). Null if there's nobody like that. `from`: any node in the tree.
static func find(id: String, from: Node) -> SpeakerData:
	var character: CharacterData = _find_character(id, from)
	if character != null:
		var speaker := SpeakerData.new()
		speaker.display_name = character.display_name
		speaker.portrait = character.portrait
		return speaker
	var path: String = FOLDER.path_join(id + ".tres")
	return load(path) as SpeakerData if ResourceLoader.exists(path) else null


## Puts names in place of {player} and {partner}.
static func fill_in(text: String, from: Node) -> String:
	for id: String in [PLAYER, PARTNER]:
		if text.contains("{%s}" % id):
			text = text.replace("{%s}" % id, find(id, from).display_name)
	return text


static func _find_character(id: String, from: Node) -> CharacterData:
	if id != PLAYER and id != PARTNER:
		return CharacterCatalog.find(id)
	var all: Array[CharacterData] = CharacterCatalog.get_all()
	var player: CharacterData = CharacterCatalog.get_selected(from)
	if player == null:
		player = all[0]
	if id == PLAYER:
		return player
	for other: CharacterData in all:
		if other.id != player.id:
			return other
	return player
