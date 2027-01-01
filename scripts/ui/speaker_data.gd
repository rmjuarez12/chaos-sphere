class_name SpeakerData
extends Resource
## Somebody who talks in a DialogueBox: a name and a face. Bosses and others have a file in
## res://resources/speakers/, named after their id; playable characters need none.

const FOLDER := "res://resources/speakers"
## The chosen character...
const PLAYER := "player"
## ...and the next one in the character select, who is there in the story too.
const PARTNER := "partner"
## Next to each other in `expressions`.
const EXPRESSIONS_ACROSS: int = 4

@export var display_name: String = ""
## Square, like the characters' own.
@export var portrait: Texture2D
## See CharacterData.expressions. Empty = always `portrait`.
@export var expressions: Texture2D
## Syllables to talk with: a, e, i, o and u.
@export var talk_sounds: Array[AudioStream] = []

## The playable character who it is, if any.
var character_id: String = ""


## `id`: PLAYER, PARTNER, a character's id ("bolt") or the name of a file in FOLDER
## ("warden"). Null if there's nobody like that. `from`: any node in the tree.
static func find(id: String, from: Node) -> SpeakerData:
	var character: CharacterData = _find_character(id, from)
	if character != null:
		var speaker := SpeakerData.new()
		speaker.display_name = character.display_name
		speaker.portrait = character.portrait
		speaker.expressions = character.expressions
		speaker.talk_sounds = character.talk_sounds
		speaker.character_id = character.id
		return speaker
	var path: String = FOLDER.path_join(id + ".tres")
	return load(path) as SpeakerData if ResourceLoader.exists(path) else null


## `mouth_moved`: as in the middle of a word.
func get_portrait(face: CharacterModel.Face, mouth_moved: bool = false) -> Texture2D:
	if expressions == null:
		return portrait
	var cell: int = face + (CharacterModel.Face.size() if mouth_moved else 0)
	var side: float = expressions.get_width() / float(EXPRESSIONS_ACROSS)
	var picture := AtlasTexture.new()
	picture.atlas = expressions
	picture.region = Rect2(cell % EXPRESSIONS_ACROSS * side, floorf(cell / float(EXPRESSIONS_ACROSS)) * side, side, side)
	return picture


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
