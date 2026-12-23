class_name TimeAttackEnding
extends EndingScreen
## The ending of a Time Attack run: the time of each stage of the world, the total, and the
## rank the total earns with the chosen character (see CharacterData).

const RUN_SCENE_PATH := "res://scenes/ui/time_attack_ending.tscn"

@export_group("Run Texts")
@export var run_title_text: String = "Run Complete!"
@export_multiline var run_message: String = "All five trials in one go! Think you can do it even faster?"
@export var new_best_title_text: String = "New Record!"
@export_multiline var new_best_message: String = "That's your fastest run yet! Can anyone stop you now?"
@export var best_text: String = "Best"


## A run ends with its world.
func _get_next_world() -> WorldData:
	return null


func _fill_in(progress: PlayerProgress) -> void:
	for stage: StageData in _world.stages:
		var time: float = progress.get_stage_run_time(stage.id) if progress != null else -1.0
		_add_time(stage.display_name, time, name_color, value_color)
	var total: float = progress.get_run_time() if progress != null else 0.0
	_add_time("Total", total, total_color, total_color)
	_add_time(best_text, progress.get_best_run_time(progress.selected_character) if progress != null else -1.0, name_color, value_color)

	var is_new_best: bool = progress != null and progress.is_new_best_run
	(%TitleLabel as Label).text = new_best_title_text if is_new_best else run_title_text
	(%MessageLabel as Label).text = new_best_message if is_new_best else run_message
	var character: CharacterData = CharacterCatalog.get_selected(self)
	if character == null:
		character = CharacterData.new()  # the plain capsule: standard times
	var rank: StageRank.Grade = _world.get_run_rank(character, total)
	var rank_label: Label = %RankLabel
	rank_label.text = StageRank.get_letter(rank)
	rank_label.add_theme_color_override("font_color", StageRank.get_color(rank))


func _add_time(row_name: String, time: float, name_tint: Color, time_tint: Color) -> void:
	_add_cell(row_name, name_tint, HORIZONTAL_ALIGNMENT_LEFT)
	_add_cell(Hud.format_time(time) if time >= 0.0 else no_time_text, time_tint, HORIZONTAL_ALIGNMENT_RIGHT)
