class_name CharacterVoice
extends AudioStreamPlayer
## Voice of the character in the ball. Listens to the ball and the level, and
## plays the sounds of the chosen character's file (CharacterData > Sounds).
##
## One line at a time. A more important line cuts off the one playing, a less
## important one is dropped, and an equal one needs min_interval in between.
## Keeps going while the game is paused, so the message at the first checkpoint
## doesn't freeze a line halfway.

## From least to most important.
enum Line { NONE, LOST_CONTROL, IMPACT, HIT, CHECKPOINT, SHARD, FALL, GOAL, GAME_OVER }

@export_group("References")
## The ball to listen to. Empty = the parent node, if it is a Ball.
@export var ball: Ball
## Tells when the character loses control. Empty = that line is never said.
@export var ball_character: BallCharacter

@export_group("When")
## Hits into walls and landings softer than this stay silent.
## Landing from 1.5 m up is about 8.5 m/s.
@export_range(0.0, 60.0, 0.5, "suffix:m/s") var impact_min_strength: float = 8.0
## Shortest time between two lines, so quick bounces don't chatter.
@export_range(0.0, 3.0, 0.05, "suffix:s") var min_interval: float = 0.35
## Shortest time between two "lost control" lines: on a fast stage the ball
## passes that speed again and again.
@export_range(0.0, 30.0, 0.5, "suffix:s") var lost_control_interval: float = 4.0

@export_group("Sound")
## Random pitch spread, so repeated lines don't sound identical.
@export_range(0.0, 0.5, 0.01) var pitch_variation: float = 0.04

var last_line: Line = Line.NONE

var _character: CharacterData
var _level: Level
var _time_since_line: float = INF
var _time_since_lost_control: float = INF
## Last sound used of each list, to avoid playing it twice in a row.
var _last_sounds: Dictionary[Line, AudioStream] = {}


func _ready() -> void:
	if ball == null:
		ball = get_parent() as Ball
	assert(ball != null, "CharacterVoice: 'ball' is not assigned and the parent is not a Ball.")
	_character = CharacterCatalog.get_selected(self)
	ball.was_hit.connect(_on_ball_was_hit)
	ball.impacted.connect(_on_ball_impacted)
	_level = Level.find_around(ball)
	if _level != null:
		_level.ball_fell_out.connect(_on_ball_fell_out)
		_level.level_completed.connect(_on_level_completed)
		_level.checkpoint_reached.connect(_on_checkpoint_reached)
		_level.shard_changed.connect(_on_shard_changed)
		_level.game_over.connect(_on_game_over)
	if ball_character != null:
		ball_character.lost_control.connect(_on_lost_control)


func _process(delta: float) -> void:
	_time_since_line += delta
	_time_since_lost_control += delta


func _on_ball_was_hit() -> void:
	if _character != null and _is_in_play():
		_say(Line.HIT, _character.hit_sounds)


func _on_ball_impacted(_contact_position: Vector3, _normal: Vector3, strength: float) -> void:
	if _character != null and strength >= impact_min_strength and _is_in_play():
		_say(Line.IMPACT, _character.impact_sounds)


func _on_ball_fell_out() -> void:
	if _character != null:
		_say(Line.FALL, [_character.fall_sound])


func _on_lost_control() -> void:
	if _character == null or not _is_in_play() or _time_since_lost_control < lost_control_interval:
		return
	if _say(Line.LOST_CONTROL, _character.lost_control_sounds):
		_time_since_lost_control = 0.0


func _on_level_completed() -> void:
	if _character != null:
		_say(Line.GOAL, [_character.goal_sound])


func _on_checkpoint_reached(_healed: int) -> void:
	if _character != null:
		_say(Line.CHECKPOINT, [_character.checkpoint_sound])


## Also emitted when the shard is put back or secured at the goal.
func _on_shard_changed(held: bool, _obtained: bool) -> void:
	if _character != null and held and _is_in_play():
		_say(Line.SHARD, [_character.shard_sound])


func _on_game_over() -> void:
	if _character != null:
		_say(Line.GAME_OVER, [_character.game_over_sound])


## Not while the ball drops in at the start or after a respawn.
func _is_in_play() -> bool:
	return _level == null or _level.state == Level.State.PLAYING


## Returns whether the line was said.
func _say(line: Line, sounds: Array[AudioStream]) -> bool:
	if (playing and line < last_line) or (_time_since_line < min_interval and line <= last_line):
		return false
	var choices: Array[AudioStream] = sounds.filter(func(sound: AudioStream) -> bool: return sound != null)
	if choices.is_empty():
		return false
	if choices.size() > 1:
		choices.erase(_last_sounds.get(line))
	last_line = line
	_time_since_line = 0.0
	stream = choices.pick_random()
	_last_sounds[line] = stream
	volume_db = _character.voice_volume_db
	pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	play()
	return true
