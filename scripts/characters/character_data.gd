class_name CharacterData
extends Resource
## One playable character. To add one, put a new CharacterData file in
## res://resources/characters/ (see CharacterCatalog); no code needed.

## Names the character in GameProgress. Must be unique; keep it once chosen.
@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
## Place in the character select, lowest first.
@export var order: int = 0

@export_group("Looks")
## Square picture for dialogues.
@export var portrait: Texture2D
## The same with every expression, for dialogues: 4 next to each other, in the order of
## CharacterModel.Face, then all again with the mouth moved. Empty = always `portrait`.
@export var expressions: Texture2D
## Scene with the character's model: facing -Z, about 0.6 m tall, with its
## origin at the middle of the body, and an AnimationPlayer with the clips idle,
## run, air, roll, celebrate and panic (missing ones are skipped).
## Empty = the plain capsule.
@export var model: PackedScene
## Glides above the ground instead of running (see BallCharacter > Float),
## with the model's float clip if it has one.
@export var floats: bool = false

## What the character select shows while this one is selected.
@export_group("Character Select")
## Cut out, for the frame it is chosen with. Empty = the name's first letter.
@export var badge: Texture2D
## The same while it is selected. Empty = `badge`.
@export var badge_selected: Texture2D
## Behind everybody.
@export var select_color: Color = Color(0.35, 0.45, 0.7)
## White on nothing; drifts across it.
@export var select_sign: Texture2D
## One of them is said on being selected.
@export var select_lines: PackedStringArray = []
## On being chosen.
@export var chosen_line: String = ""

## Played by CharacterVoice. Lists can hold any number of sounds: one is picked
## at random, never the same twice in a row. Leave them empty for silence.
@export_group("Sounds")
## Hit by an enemy or an object, like a bumper.
@export var hit_sounds: Array[AudioStream] = []
## Hard hits into a wall and hard landings.
@export var impact_sounds: Array[AudioStream] = []
## Falling off the stage.
@export var fall_sound: AudioStream
## Going so fast that the character starts tumbling.
@export var lost_control_sounds: Array[AudioStream] = []
## Clearing the stage (not when the goal is still locked).
@export var goal_sound: AudioStream
## Reaching a checkpoint for the first time.
@export var checkpoint_sound: AudioStream
## Picking up the Star Shard.
@export var shard_sound: AudioStream
@export var game_over_sound: AudioStream
## Syllables to talk with in dialogues: a, e, i, o and u.
@export var talk_sounds: Array[AudioStream] = []
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var voice_volume_db: float = -4.0

## Shown in the character select, and change how the ball plays: 3 is average.
## How much each point does is set in CharacterHandling, for all characters.
@export_group("Stats")
## Push from tilting on the ground.
@export_range(1, 5, 1) var speed: int = 3
## Slowing down, by tilting back or letting go.
@export_range(1, 5, 1) var brake: int = 3
## Heavier = thrown less by bumpers and wall crashes.
@export_range(1, 5, 1) var weight: int = 3
## Steering in the air.
@export_range(1, 5, 1) var air: int = 3

## Special ability, used with the "power" action.
@export_group("Power")
## Scene with a CharacterPower as its root. Empty = none.
@export var power: PackedScene
## Short name, for the HUD and the character select.
@export var power_name: String = ""
@export_multiline var power_description: String = ""
## Next to its button in the control hints.
@export var power_hint: String = "Use Ability"
## White on nothing.
@export var power_icon: Texture2D

## Slowest total of a Time Attack run for each rank. Anything slower is a C.
@export_group("Time Attack")
@export_range(1.0, 3600.0, 1.0, "suffix:s") var s_run_time: float = 120.0
@export_range(1.0, 3600.0, 1.0, "suffix:s") var a_run_time: float = 160.0
@export_range(1.0, 3600.0, 1.0, "suffix:s") var b_run_time: float = 220.0


func get_run_rank(run_time: float) -> StageRank.Grade:
	return StageRank.rate(run_time, s_run_time, a_run_time, b_run_time)


## The model's AnimationPlayer, or null if it has none.
static func find_animation_player(model_instance: Node) -> AnimationPlayer:
	var players: Array[Node] = model_instance.find_children("*", "AnimationPlayer", true, false)
	return players[0] as AnimationPlayer if not players.is_empty() else null
