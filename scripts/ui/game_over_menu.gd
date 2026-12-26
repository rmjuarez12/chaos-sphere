class_name GameOverMenu
extends ChoiceMenu
## Shown when the last HP are lost: retry the stage (in Time Attack, start the
## whole run over) or back to the title.

enum Choice { RETRY_STAGE, BACK_TO_TITLE }

@export_group("Hints")
## %d = HP a retry starts with.
@export_multiline var retry_hint: String = "Start this stage over with %d HP."
## For a stage that lets the player keep their checkpoint.
@export var checkpoint_text: String = "Retry from Checkpoint"
@export_multiline var checkpoint_hint: String = "Go on from the last checkpoint with %d HP."
@export_multiline var title_hint: String = "Ends this run. Shards, best times and ranks are saved."

@export_group("Time Attack")
@export var restart_run_text: String = "Restart Run"
## %d = HP the new run starts with.
@export_multiline var restart_run_hint: String = "Start over from Stage 1 with %d HP and the clock at zero."
@export_multiline var run_title_hint: String = "Ends this run. Only complete runs count."

var _retry_health: int = 0
var _is_time_attack: bool = false
var _is_from_checkpoint: bool = false

@onready var _retry_text: String = (%RetryButton as Button).text


func _ready() -> void:
	super()
	_set_up_choice(%RetryButton, Choice.RETRY_STAGE, func() -> String: 
		return _get_retry_hint() % _retry_health)
	_set_up_choice(%TitleButton, Choice.BACK_TO_TITLE, func() -> String: return run_title_hint if _is_time_attack else title_hint)


func _get_retry_hint() -> String:
	if _is_time_attack:
		return restart_run_hint
	return checkpoint_hint if _is_from_checkpoint else retry_hint


func ask(retry_health: int, is_time_attack: bool = false, is_from_checkpoint: bool = false) -> Choice:
	_is_from_checkpoint = is_from_checkpoint
	_retry_health = retry_health
	_is_time_attack = is_time_attack
	(%RetryButton as Button).text = restart_run_text if is_time_attack else (checkpoint_text if is_from_checkpoint else _retry_text)
	return await _wait_for_choice(%RetryButton) as Choice
