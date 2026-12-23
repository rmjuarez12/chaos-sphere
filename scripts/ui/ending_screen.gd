class_name EndingScreen
extends Node3D
## Shown after the last stage: the character celebrates next to the best times,
## ranks and shards of every stage. Finding every shard gives its own message.
## Time Attack has its own version (TimeAttackEnding).

const SCENE_PATH := "res://scenes/ui/ending_screen.tscn"

## The button ignores presses this long, so the one that led here can't skip it.
@export_range(0.0, 5.0, 0.05, "suffix:s") var fade_duration: float = 0.8

@export_group("Sound")
## Played as the screen opens. Swap for any AudioStream, or clear it for none.
@export var fanfare: AudioStream = preload("res://assets/audio/ending.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var fanfare_volume_db: float = -4.0

@export_group("Texts")
@export var title_text: String = "Congratulations!"
## %d = shards still missing.
@export_multiline var message: String = "You cleared every stage! But %d Star Shards are still out there..."
@export_multiline var message_single: String = "You cleared every stage! But one Star Shard is still out there..."
@export var complete_title_text: String = "Perfect!"
@export_multiline var complete_message: String = "Every stage cleared and every Star Shard found. Something new awaits on the title screen..."
@export var shard_found_text: String = "Shard"
@export var shard_missing_text: String = "Missing"
@export var no_time_text: String = "--.--"
@export var no_rank_text: String = "-"

@export_group("Colours")
@export var name_color: Color = Color(0.68, 0.72, 0.74)
@export var value_color: Color = Color(1.0, 1.0, 1.0)
@export var shard_color: Color = Color(0.4, 0.75, 1.0)
@export var missing_color: Color = Color(0.55, 0.6, 0.7)
@export var total_color: Color = Color(1.0, 0.85, 0.3)

var _accepts_input: bool = false

@onready var _ball: Ball = %Ball
@onready var _panel: Control = %Panel
@onready var _stats: GridContainer = %Stats
@onready var _title_button: Button = %TitleButton


func _ready() -> void:
	_ball.hold_still()
	(_ball.get_node("Character") as BallCharacter).play_reaction(BallCharacter.Reaction.CELEBRATE)
	_fill_in(get_node_or_null(^"/root/GameProgress") as PlayerProgress)
	_play_fanfare()
	_title_button.pressed.connect(_on_title_pressed)

	_panel.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_panel, "modulate:a", 1.0, fade_duration)
	await tween.finished
	_accepts_input = true
	_title_button.grab_focus()


## The music starts once the fanfare is over.
func _play_fanfare() -> void:
	if fanfare == null:
		GameMusic.play(self, GameMusic.Track.ENDING)
		return
	GameMusic.play(self, GameMusic.Track.NONE)
	var player: AudioStreamPlayer = $FanfarePlayer
	player.stream = fanfare
	player.volume_db = fanfare_volume_db
	player.finished.connect(func() -> void: GameMusic.play(self, GameMusic.Track.ENDING))
	player.play()


func _fill_in(progress: PlayerProgress) -> void:
	var total_time: float = 0.0
	var all_timed: bool = true
	var found: int = 0
	for stage: Dictionary in StageCatalog.STAGES:
		var best: float = progress.get_best_time(stage["id"]) if progress != null else -1.0
		all_timed = all_timed and best >= 0.0
		total_time += maxf(best, 0.0)
		var shard_text: String = ""
		var has_found: bool = progress != null and progress.has_shard(stage["id"])
		if stage["has_shard"]:
			shard_text = shard_found_text if has_found else shard_missing_text
			found += int(has_found)
		var rank: StageRank.Grade = progress.get_best_rank(stage["id"]) if progress != null else StageRank.Grade.NONE
		_add_row(stage["name"], name_color, Hud.format_time(best) if best >= 0.0 else no_time_text, value_color,
			no_rank_text if rank == StageRank.Grade.NONE else StageRank.get_letter(rank),
			missing_color if rank == StageRank.Grade.NONE else StageRank.get_color(rank),
			shard_text, shard_color if has_found else missing_color)

	var total: int = StageCatalog.get_shard_total()
	_add_row("Total", total_color, Hud.format_time(total_time) if all_timed else no_time_text, total_color,
		"", total_color, "%d / %d" % [found, total], total_color)

	var missing: int = total - found
	(%TitleLabel as Label).text = complete_title_text if missing == 0 else title_text
	var text: String = complete_message
	if missing > 0:
		text = message_single if missing == 1 else message % missing
	(%MessageLabel as Label).text = text


func _add_row(stage_name: String, name_tint: Color, time: String, time_tint: Color,
		rank: String, rank_tint: Color, shard: String, shard_tint: Color) -> void:
	_add_cell(stage_name, name_tint, HORIZONTAL_ALIGNMENT_LEFT)
	_add_cell(time, time_tint, HORIZONTAL_ALIGNMENT_RIGHT)
	_add_cell(rank, rank_tint, HORIZONTAL_ALIGNMENT_CENTER)
	_add_cell(shard, shard_tint, HORIZONTAL_ALIGNMENT_RIGHT)


func _add_cell(text: String, color: Color, alignment: HorizontalAlignment) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 28)
	_stats.add_child(label)


func _on_title_pressed() -> void:
	if not _accepts_input:
		return
	_accepts_input = false
	MenuSounds.accept(self)
	ScreenTransition.go_to(self, TitleScreen.SCENE_PATH)
