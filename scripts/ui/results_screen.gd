class_name ResultsScreen
extends ChoiceMenu
## Shown after a clear: rank, time, damage, HP and shard, then Next stage, Replay or
## Back to title. In Time Attack: the time of the stage and of the run so far,
## without rank or Replay.

enum Choice { NEXT_STAGE, REPLAY, BACK_TO_TITLE }

@export_group("Texts")
@export var new_best_text: String = "%s  New!"
## Added to the HP when clearing gives some back for the next stage; %d = how many.
@export var health_bonus_text: String = "  +%d"
@export var shard_missed_text: String = "Not Found"
@export var shard_obtained_text: String = "Obtained"
@export var shard_new_text: String = "New!"
@export var new_best_rank_text: String = "New Best!"
## %s = best rank so far.
@export var best_rank_text: String = "Best: %s"
## Shown while Replay is selected; %d = HP a replay starts with.
@export_multiline var replay_hint: String = "Play it again with the HP you came in with (%d)."
@export_multiline var title_hint: String = "Ends this run. Shards, best times and ranks are saved."

## Instead of title_hint in Time Attack.
@export_multiline var run_title_hint: String = "Ends this run. Only complete runs count."

@export_group("Colours")
@export var normal_color: Color = Color(1.0, 1.0, 1.0)
@export var highlight_color: Color = Color(0.45, 1.0, 0.5)
@export var total_color: Color = Color(1.0, 0.85, 0.3)
@export var missed_color: Color = Color(0.55, 0.6, 0.7)
@export var shard_color: Color = Color(0.4, 0.75, 1.0)

@export_group("Rank")
## The rank lands on the panel once the screen has faded in.
@export_range(0.0, 2.0, 0.05, "suffix:s") var rank_stamp_duration: float = 0.3
## Size it comes in with.
@export_range(1.0, 5.0, 0.1) var rank_stamp_scale: float = 2.6

var _replay_health: int = 0
var _is_time_attack: bool = false

@onready var _next_button: Button = %NextButton
@onready var _replay_button: Button = %ReplayButton
@onready var _buttons: VBoxContainer = %Buttons
@onready var _frame: MenuFrame = %Frame
@onready var _rank_label: Label = %RankLabel


func _ready() -> void:
	super()
	_set_up_choice(_next_button, Choice.NEXT_STAGE, func() -> String: return "")
	_set_up_choice(_replay_button, Choice.REPLAY, func() -> String: return replay_hint % _replay_health)
	_set_up_choice(%TitleButton, Choice.BACK_TO_TITLE, func() -> String:
		return run_title_hint if _is_time_attack else title_hint)
	_buttons.item_rect_changed.connect(_place_divider)
	_frame.resized.connect(_place_divider)


## Shows the results until the player picks what's next.
func ask(results: StageResults) -> Choice:
	_replay_health = results.replay_health
	_is_time_attack = results.run_time >= 0.0
	_fill_in(results)
	_stamp_rank()
	return await _wait_for_choice(_next_button if results.has_next_stage else _replay_button) as Choice


func _stamp_rank() -> void:
	_rank_label.modulate.a = 0.0
	_rank_label.scale = Vector2.ONE * rank_stamp_scale
	var tween: Tween = create_tween()
	tween.tween_interval(fade_duration)
	tween.tween_callback(func() -> void: _rank_label.pivot_offset = _rank_label.size / 2.0)
	tween.tween_property(_rank_label, "scale", Vector2.ONE, rank_stamp_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(_rank_label, "modulate:a", 1.0, rank_stamp_duration * 0.5)


## The frame's bright line separates the results from the buttons, however many
## results there are.
func _place_divider() -> void:
	if _frame.size.y > 0.0:
		_frame.sheen_position = (_buttons.global_position.y - _frame.global_position.y - 6.0) / _frame.size.y


func _fill_in(results: StageResults) -> void:
	_rank_label.text = StageRank.get_letter(results.rank)
	_rank_label.add_theme_color_override("font_color", StageRank.get_color(results.rank))
	var best_rank_label: Label = %BestRankLabel
	best_rank_label.text = new_best_rank_text if results.is_new_best_rank else best_rank_text % StageRank.get_letter(results.best_rank)
	best_rank_label.add_theme_color_override("font_color", highlight_color if results.is_new_best_rank else missed_color)
	(%RankBox as Control).visible = results.rank != StageRank.Grade.NONE

	var has_time: bool = results.time >= 0.0
	_set_row(%TimeName, %TimeValue, has_time, Hud.format_time(results.time), normal_color, results.time_grade)
	var best: String = Hud.format_time(results.best_time)
	_set_row(%BestName, %BestValue, results.best_time >= 0.0, new_best_text % best if results.is_new_best else best,
		highlight_color if results.is_new_best else normal_color)
	_set_row(%TotalName, %TotalValue, _is_time_attack, Hud.format_time(results.run_time), total_color)
	_set_row(%DamageName, %DamageValue, true, str(results.damage), normal_color, results.damage_grade)
	var health_text: String = str(results.health)
	if results.has_next_stage and results.health_bonus > 0:
		health_text += health_bonus_text % results.health_bonus
	_set_row(%HealthName, %HealthValue, true, health_text, normal_color)

	var shard_text: String = shard_missed_text
	var color: Color = missed_color
	match results.shard:
		StageResults.Shard.OBTAINED:
			shard_text = shard_obtained_text
			color = shard_color
		StageResults.Shard.NEW:
			shard_text = shard_new_text
			color = highlight_color
	_set_row(%ShardName, %ShardValue, results.shard != StageResults.Shard.NONE, shard_text, color)

	(%UnlockLabel as Control).visible = results.has_unlocked_time_attack

	_next_button.visible = results.has_next_stage
	_next_button.text = results.next_text
	_replay_button.visible = not _is_time_attack


## The row's third cell, right after its value, holds the grade.
func _set_row(name_label: Label, value_label: Label, shown: bool, text: String, color: Color,
		grade: StageRank.Grade = StageRank.Grade.NONE) -> void:
	var grade_label := value_label.get_parent().get_child(value_label.get_index() + 1) as Label
	grade_label.visible = shown
	grade_label.text = StageRank.get_letter(grade)
	grade_label.add_theme_color_override("font_color", StageRank.get_color(grade))
	name_label.visible = shown
	value_label.visible = shown
	value_label.text = text
	value_label.add_theme_color_override("font_color", color)
