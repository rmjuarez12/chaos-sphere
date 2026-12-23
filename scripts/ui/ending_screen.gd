class_name EndingScreen
extends Node3D
## Shown after a world's last stage: the character celebrates next to the best
## times, ranks and shards of its stages, and can go on to the next world. The
## last world gets the game's ending instead. Finding every shard gives its own
## message.
## Time Attack has its own version (TimeAttackEnding).

const SCENE_PATH := "res://scenes/ui/ending_screen.tscn"

## The button ignores presses this long, so the one that led here can't skip it.
@export_range(0.0, 5.0, 0.05, "suffix:s") var fade_duration: float = 0.8

@export_group("Sound")
## Played as the screen opens. Swap for any AudioStream, or clear it for none.
@export var fanfare: AudioStream = preload("res://assets/audio/ending.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var fanfare_volume_db: float = -4.0

@export_group("World Texts")
## %d = the world's number.
@export var world_title_text: String = "World %d Clear!"
## %d = shards still missing in the world.
@export_multiline var world_message: String = "On to the next one! But %d Star Shards are still hidden here..."
@export_multiline var world_message_single: String = "On to the next one! But one Star Shard is still hidden here..."
@export_multiline var world_complete_message: String = "And every Star Shard here is yours! The next world is waiting."
## %d = the next world's number.
@export var next_world_text: String = "Go to World %d"

## For the last world. The shards are those of the whole game.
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
@export var name_color: Color = Color(0.7, 0.8, 0.96)
@export var value_color: Color = Color(1.0, 1.0, 1.0)
@export var shard_color: Color = Color(0.4, 0.75, 1.0)
@export var missing_color: Color = Color(0.57, 0.67, 0.86)
@export var total_color: Color = Color(1.0, 0.85, 0.3)

var _accepts_input: bool = false
## The world just cleared.
var _world: WorldData
## Null after the last one.
var _next_world: WorldData

@onready var _ball: Ball = %Ball
@onready var _panel: Control = %Panel
@onready var _stats: GridContainer = %Stats
@onready var _title_button: Button = %TitleButton
@onready var _next_button: Button = %NextButton
@onready var _results: Control = %Results
@onready var _frame: MenuFrame = %Frame


func _ready() -> void:
	_ball.hold_still()
	(_ball.get_node("Character") as BallCharacter).play_reaction(BallCharacter.Reaction.CELEBRATE)
	var progress: PlayerProgress = _progress()
	_world = WorldCatalog.find(progress.current_world if progress != null else "")
	_next_world = _get_next_world()
	_fill_in(progress)
	_play_fanfare()
	_set_up_buttons()

	_panel.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_panel, "modulate:a", 1.0, fade_duration)
	await tween.finished
	_accepts_input = true
	(_next_button if _next_button.visible else _title_button).grab_focus()


func _get_next_world() -> WorldData:
	return WorldCatalog.get_next(_world)


func _set_up_buttons() -> void:
	_title_button.pressed.connect(_on_title_pressed)
	_next_button.visible = _next_world != null
	if _next_world != null:
		_next_button.text = next_world_text % _next_world.number
		_next_button.pressed.connect(_on_next_pressed)
	for button: Button in [_next_button, _title_button]:
		var highlight: MenuCursor = button.get_node("Highlight")
		highlight.visible = button == _next_button or _next_world == null
		button.focus_entered.connect(highlight.show)
		button.focus_exited.connect(highlight.hide)
		MouseFocus.follow(button)
		MenuSounds.watch(button)
	_results.item_rect_changed.connect(_place_divider)
	_frame.resized.connect(_place_divider)


## The frame's divider separates the results from the buttons.
func _place_divider() -> void:
	if _frame.size.y > 0.0:
		_frame.divider_position = (_results.get_global_rect().end.y - _frame.global_position.y) / _frame.size.y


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
	for stage: StageData in _world.stages:
		var best: float = progress.get_best_time(stage.id) if progress != null else -1.0
		all_timed = all_timed and best >= 0.0
		total_time += maxf(best, 0.0)
		var shard_text: String = ""
		var has_found: bool = progress != null and progress.has_shard(stage.id)
		if stage.has_shard:
			shard_text = shard_found_text if has_found else shard_missing_text
			found += int(has_found)
		var rank: StageRank.Grade = progress.get_best_rank(stage.id) if progress != null else StageRank.Grade.NONE
		_add_row(stage.display_name, name_color, Hud.format_time(best) if best >= 0.0 else no_time_text, value_color,
			no_rank_text if rank == StageRank.Grade.NONE else StageRank.get_letter(rank),
			missing_color if rank == StageRank.Grade.NONE else StageRank.get_color(rank),
			shard_text, shard_color if has_found else missing_color)

	var total: int = _world.get_shard_total()
	_add_row("Total", total_color, Hud.format_time(total_time) if all_timed else no_time_text, total_color,
		"", total_color, "%d / %d" % [found, total], total_color)

	if _next_world != null:
		(%TitleLabel as Label).text = world_title_text % _world.number
		(%MessageLabel as Label).text = _pick_message(total - found, world_complete_message, world_message_single, world_message)
		return
	var missing: int = 0
	for world: WorldData in WorldCatalog.get_playable():
		missing += world.get_shards_missing(progress)
	(%TitleLabel as Label).text = complete_title_text if missing == 0 else title_text
	(%MessageLabel as Label).text = _pick_message(missing, complete_message, message_single, message)


func _pick_message(missing: int, none: String, one: String, several: String) -> String:
	if missing == 0:
		return none
	return one if missing == 1 else several % missing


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


func _on_next_pressed() -> void:
	if not _accepts_input:
		return
	_accepts_input = false
	MenuSounds.accept(self)
	var progress: PlayerProgress = _progress()
	if progress != null:
		progress.start_new_run()  # every world starts with full health
	ScreenTransition.go_to(self, _next_world.stages[0].scene_path)


func _on_title_pressed() -> void:
	if not _accepts_input:
		return
	_accepts_input = false
	MenuSounds.accept(self)
	ScreenTransition.go_to(self, TitleScreen.SCENE_PATH)


func _progress() -> PlayerProgress:
	return get_node_or_null(^"/root/GameProgress") as PlayerProgress
