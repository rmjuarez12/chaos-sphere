class_name GameMusic
extends Node
## Background music, registered as the MusicAudio autoload so it carries on
## from one stage to the next. Asking for the track that is already playing
## changes nothing; asking for another one fades over to it.
##
## Scenes use the static functions, which do nothing if the autoload is missing.

enum Track { NONE, TITLE, STAGE, ENDING, CHARACTER_SELECT, DANGER, CHASE }

@export_group("Music")
## Swap any of them for another AudioStream (mp3, ogg or wav), or clear
## it for silence. They always loop, whatever their import settings say.
@export var title_music: AudioStream = preload("res://assets/audio/music/title.mp3")
@export var character_select_music: AudioStream = preload("res://assets/audio/music/character_select.mp3")
## In stages of a world without its own (see WorldData).
@export var stage_music: AudioStream = preload("res://assets/audio/music_stage.wav")
@export var ending_music: AudioStream = preload("res://assets/audio/music/ending.mp3")
## For boss fights.
@export var danger_music: AudioStream = preload("res://assets/audio/music/boss.mp3")
## While something chases the ball.
@export var chase_music: AudioStream = preload("res://assets/audio/music/chase.mp3")

@export_group("Volume")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var title_volume_db: float = -14.5
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var character_select_volume_db: float = -12.5
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var stage_volume_db: float = -14.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var ending_volume_db: float = -0.5
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var danger_volume_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var chase_volume_db: float = -20.0
## How much quieter it gets while paused and during a game over.
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var quiet_db: float = -10.0

@export_group("Fades")
@export_range(0.0, 5.0, 0.05, "suffix:s") var fade_out_duration: float = 0.5
@export_range(0.0, 5.0, 0.05, "suffix:s") var quiet_fade_duration: float = 0.25

var current_track: Track = Track.NONE
## Plays instead of the track's usual music. Null = none.
var _replacement: AudioStream
## On top of the track's usual volume: evens out how loud the replacement was recorded.
var _replacement_gain_db: float = 0.0

var _is_quiet: bool = false
var _is_switching: bool = false
var _tween: Tween

@onready var _player: AudioStreamPlayer = $Player


## `replacement` plays instead of the track's usual music, e.g. a world's own,
## louder or quieter than it by `gain_db`.
static func play(from: Node, track: Track, replacement: AudioStream = null, gain_db: float = 0.0) -> void:
	var music: GameMusic = _find(from)
	if music != null:
		music._switch_to(track, replacement, gain_db)


static func set_quiet(from: Node, quiet: bool) -> void:
	var music: GameMusic = _find(from)
	if music != null and music._is_quiet != quiet:
		music._is_quiet = quiet
		music._fade_to_level()


## True while the old track fades out, before the new one starts.
static func is_switching(from: Node) -> bool:
	var music: GameMusic = _find(from)
	return music != null and music._is_switching


static func _find(from: Node) -> GameMusic:
	if not from.is_inside_tree():
		return null
	return from.get_node_or_null(^"/root/MusicAudio") as GameMusic


func _switch_to(track: Track, replacement: AudioStream = null, gain_db: float = 0.0) -> void:
	if track == current_track and replacement == _replacement:
		return
	current_track = track
	_replacement = replacement
	_replacement_gain_db = gain_db if replacement != null else 0.0
	_is_quiet = false
	if _tween != null:
		_tween.kill()
	if not _player.playing:
		_start_current()
		return
	_is_switching = true
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", -60.0, fade_out_duration)
	_tween.tween_callback(_start_current)


func _start_current() -> void:
	_is_switching = false
	_player.stop()
	_player.stream = _get_stream()
	if _player.stream == null:
		return
	_make_loop(_player.stream)
	_player.volume_db = _get_level()
	_player.play()


func _fade_to_level() -> void:
	# While fading over to another track, that one starts at the right level itself.
	if _player.stream != _get_stream():
		return
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", _get_level(), quiet_fade_duration)


func _get_stream() -> AudioStream:
	if _replacement != null:
		return _replacement
	match current_track:
		Track.TITLE:
			return title_music
		Track.CHARACTER_SELECT:
			return character_select_music
		Track.STAGE:
			return stage_music
		Track.ENDING:
			return ending_music
		Track.DANGER:
			return danger_music
		Track.CHASE:
			return chase_music
	return null


func _get_level() -> float:
	var level: float = stage_volume_db
	if current_track == Track.TITLE:
		level = title_volume_db
	elif current_track == Track.CHARACTER_SELECT:
		level = character_select_volume_db
	elif current_track == Track.ENDING:
		level = ending_volume_db
	elif current_track == Track.DANGER:
		level = danger_volume_db
	elif current_track == Track.CHASE:
		level = chase_volume_db
	return level + _replacement_gain_db + (quiet_db if _is_quiet else 0.0)


func _make_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_begin = 0
			wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
