class_name GameOverMenu
extends ChoiceMenu
## Shown when the last HP are lost: retry the stage (in Time Attack, start the
## whole run over) or back to the title.

enum Choice { RETRY_STAGE, BACK_TO_TITLE }

@export_group("Hints")
## %d = HP a retry starts with.
@export_multiline var retry_hint: String = "Start this stage over with %d HP."
@export_multiline var title_hint: String = "Ends this run. Shards, best times and ranks are saved."

@export_group("Time Attack")
@export var restart_run_text: String = "Restart Run"
## %d = HP the new run starts with.
@export_multiline var restart_run_hint: String = "Start over from Stage 1 with %d HP and the clock at zero."
@export_multiline var run_title_hint: String = "Ends this run. Only complete runs count."

var _retry_health: int = 0
var _is_time_attack: bool = false


func _ready() -> void:
	super()
	_set_up_choice(%RetryButton, Choice.RETRY_STAGE, func() -> String: 
		return (restart_run_hint if _is_time_attack else retry_hint) % _retry_health)
	_set_up_choice(%TitleButton, Choice.BACK_TO_TITLE, func() -> String: return run_title_hint if _is_time_attack else title_hint)


func ask(retry_health: int, is_time_attack: bool = false) -> Choice:
	_retry_health = retry_health
	_is_time_attack = is_time_attack
	if is_time_attack:
		(%RetryButton as Button).text = restart_run_text
	return await _wait_for_choice(%RetryButton) as Choice
