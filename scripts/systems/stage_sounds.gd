class_name StageSounds
extends Node
## Plays the sounds of stage events that don't come from a place in the stage
## (those bring their own, e.g. coins), and starts the stage music, which then
## carries on through every stage of the world, except while something chases
## the ball or a boss fights it. Listens only; never changes the game.

@export_group("References")
@export var level: Level
@export var level_timer: LevelTimer

@export_group("Sounds")
## Swap any of them for another AudioStream (wav, ogg, mp3), or clear it for none.
@export var goal_sound: AudioStream = preload("res://assets/audio/goal.wav")
## Once, as the clock runs into LevelTimer.warning_threshold (10 s).
@export var time_warning_sound: AudioStream = preload("res://assets/audio/time_warning.wav")
@export var time_over_sound: AudioStream = preload("res://assets/audio/time_over.wav")

## One for each of the last seconds, in the order they play: 5, 4, 3, 2, 1. The
## last one is always for 1, so adding one in front starts the countdown at 6.
## Each cuts off the one before, so keep them under a second.
@export var countdown_sounds: Array[AudioStream] = [
	preload("res://assets/audio/countdown_5.wav"),
	preload("res://assets/audio/countdown_4.wav"),
	preload("res://assets/audio/countdown_3.wav"),
	preload("res://assets/audio/countdown_2.wav"),
	preload("res://assets/audio/countdown_1.wav"),
]
@export var game_over_sound: AudioStream = preload("res://assets/audio/game_over.wav")

@export_group("Volume")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var goal_volume_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var time_warning_volume_db: float = -6.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var time_over_volume_db: float = -4.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var countdown_volume_db: float = -5.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var game_over_volume_db: float = -4.0

## Whole seconds left when the clock last changed, counted like a countdown (4.2 s = 5).
var _last_number: int = 0

@onready var _player: AudioStreamPlayer = $Player


func _ready() -> void:
	play_stage_music()
	if level != null:
		level.level_completed.connect(func() -> void: _play(goal_sound, goal_volume_db))
		level.time_over.connect(func() -> void: _play(time_over_sound, time_over_volume_db))
		level.game_over.connect(_on_game_over)
		level.respawn_started.connect(_on_respawn_started)
		for node: Node in level.find_children("*", "Area3D", true, false):
			if node is Chase:
				(node as Chase).has_set_off.connect(GameMusic.play.bind(self, GameMusic.Track.CHASE))
				(node as Chase).escaped.connect(play_stage_music)
				(node as Chase).called_off.connect(play_stage_music)
		for golem: Node in level.find_children("*", "LavaGolem", true, false):
			(golem as LavaGolem).woke.connect(GameMusic.play.bind(self, GameMusic.Track.DANGER))
			(golem as LavaGolem).defeated.connect(play_stage_music)
			(golem as LavaGolem).went_dormant.connect(play_stage_music)
		for serpent: Node in level.find_children("*", "TreeSerpent", true, false):
			(serpent as TreeSerpent).woke.connect(GameMusic.play.bind(self, GameMusic.Track.DANGER))
			(serpent as TreeSerpent).resumed.connect(GameMusic.play.bind(self, GameMusic.Track.DANGER))
			(serpent as TreeSerpent).defeated.connect(play_stage_music)
		for warden: Node in level.find_children("*", "Warden", true, false):
			(warden as Warden).woke.connect(GameMusic.play.bind(self, GameMusic.Track.DANGER, (warden as Warden).music, (warden as Warden).music_gain_db))
			(warden as Warden).resumed.connect(GameMusic.play.bind(self, GameMusic.Track.DANGER, (warden as Warden).music, (warden as Warden).music_gain_db))
			(warden as Warden).defeated.connect(play_stage_music)
	if level_timer != null:
		level_timer.state_changed.connect(_on_timer_state_changed)
		level_timer.time_changed.connect(_on_time_changed)


## Also brings it back after music for a special moment.
func play_stage_music() -> void:
	var world: WorldData = level.get_world() if level != null else null
	if world != null:
		GameMusic.play(self, GameMusic.Track.STAGE, world.music, world.music_gain_db)
	else:
		GameMusic.play(self, GameMusic.Track.STAGE)


func _on_game_over() -> void:
	GameMusic.set_quiet(self, true)
	_play(game_over_sound, game_over_volume_db)


## A quick retry cuts off the game over sound; others may end over the respawn.
func _on_respawn_started() -> void:
	GameMusic.set_quiet(self, false)
	if _player.stream == game_over_sound:
		_player.stop()


## The timer also changes state when it's refilled, stopped: that's no warning.
func _on_timer_state_changed(new_state: LevelTimer.State) -> void:
	if new_state == LevelTimer.State.WARNING and level_timer.is_running:
		_play(time_warning_sound, time_warning_volume_db)


func _on_time_changed(time_remaining: float) -> void:
	var number: int = ceili(time_remaining)
	var is_next: bool = number < _last_number
	_last_number = number
	if is_next and level_timer.is_running and number >= 1 and number <= countdown_sounds.size():
		_play(countdown_sounds[countdown_sounds.size() - number], countdown_volume_db)


## One at a time: the goal or time over cuts off a warning still playing.
func _play(sound: AudioStream, volume_db: float) -> void:
	if sound == null:
		return
	_player.stream = sound
	_player.volume_db = volume_db
	_player.play()
