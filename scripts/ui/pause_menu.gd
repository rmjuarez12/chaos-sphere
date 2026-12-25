class_name PauseMenu
extends CanvasLayer
## Pause menu: the "pause" action (Esc, P, gamepad Start) opens and closes it,
## ui_cancel (gamepad B) closes it too. Freezes the whole game while open.
## The controls are shown along the bottom of the screen.
## The level decides when pausing is allowed and what retrying and
## restarting mean.

@export_group("References")
@export var level: Level

@export_group("Hints")
## Shown below the buttons for whichever is selected. In the retry hints, %d = HP it costs.
@export var resume_hint: String = ""
@export_multiline var retry_hint: String = "Back to the last checkpoint. Costs %d HP. Coins stay, the Star Shard doesn't."
## Instead of retry_hint while no checkpoint has been reached.
@export_multiline var retry_from_start_hint: String = "Back to the start point. Costs %d HP. Coins stay, the Star Shard doesn't."
## Instead of retry_hint without enough HP left.
@export_multiline var no_retry_hint: String = "Costs %d HP, and you don't have enough left!"
## %d = HP the stage starts over with.
@export_multiline var restart_hint: String = "Back to the very start, with the HP you came in with (%d). Coins and checkpoints are lost."
@export_multiline var options_hint: String = "Volume and fullscreen."
@export_multiline var title_hint: String = "Ends this run. Shards, best times and ranks are saved."
@export_multiline var quit_hint: String = "Ends this run. Shards, best times and ranks are saved."

@export_group("Time Attack")
@export var restart_run_text: String = "Restart Run"
## Instead of the hints above. %d = HP it costs.
@export_multiline var run_retry_hint: String = "Back to the start of this stage. Costs %d HP, and the clock doesn't go back."
@export_multiline var restart_run_hint: String = "Start over from Stage 1 with full HP and the clock at zero."
@export_multiline var run_leave_hint: String = "Ends this run. Only complete runs count."

var is_open: bool = false

@onready var _resume_button: Button = %ResumeButton
@onready var _retry_button: Button = %RetryButton
@onready var _restart_button: Button = %RestartButton
@onready var _options_button: Button = %OptionsButton
@onready var _title_button: Button = %TitleButton
@onready var _quit_button: Button = %QuitButton
@onready var _hint_label: Label = %HintLabel
@onready var _rows: VBoxContainer = %Rows
@onready var _cursor: MenuCursor = %Cursor
@onready var _panel: Control = %Panel
@onready var _control_hints: ControlHints = %ControlHints
@onready var _options_menu: OptionsMenu = %OptionsMenu


func _ready() -> void:
	hide()
	_resume_button.pressed.connect(_resume)
	_retry_button.pressed.connect(_on_retry_pressed)
	_restart_button.pressed.connect(_on_restart_pressed)
	_options_button.pressed.connect(_on_options_pressed)
	_options_menu.closed.connect(_on_options_closed)
	_title_button.pressed.connect(_on_title_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_set_up_hint(_resume_button, func() -> String: return resume_hint)
	_set_up_hint(_retry_button, _get_retry_hint)
	_set_up_hint(_restart_button, func() -> String:
		return restart_run_hint if level.is_time_attack() else restart_hint % level.entry_health)
	_set_up_hint(_options_button, func() -> String: return options_hint)
	_set_up_hint(_title_button, func() -> String:
		return run_leave_hint if level.is_time_attack() else title_hint)
	_set_up_hint(_quit_button, func() -> String:
		return run_leave_hint if level.is_time_attack() else quit_hint)
	_rows.sort_children.connect(_place_cursor)


func open() -> void:
	if is_open or level == null or not level.can_pause():
		return
	is_open = true
	get_tree().paused = true
	_update_retry_button()
	if level.is_time_attack():
		_restart_button.text = restart_run_text
	show()
	_resume_button.grab_focus()
	MenuSounds.pause_opened(self)
	GameMusic.set_quiet(self, true)


func close() -> void:
	if not is_open:
		return
	is_open = false
	GameMusic.set_quiet(self, false)
	hide()
	get_tree().paused = false


## Closes and carries on playing. Has its own sound instead of the accept one.
func _resume() -> void:
	MenuSounds.pause_closed(self)
	close()


## _input, not _unhandled_input: a focused button must not swallow the key.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if is_open:
			_resume()
		else:
			open()
			if not is_open:
				return
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed(&"ui_cancel"):
		_resume()
		get_viewport().set_input_as_handled()


func _set_up_hint(button: Button, get_hint: Callable) -> void:
	button.focus_entered.connect(func() -> void:
		_hint_label.text = get_hint.call()
		_cursor.move_to(button))
	MouseFocus.follow(button)
	MenuSounds.watch(button)


## Again once the rows have been laid out: the first time the menu opens, that
## happens after its first button is selected.
func _place_cursor() -> void:
	var selected := get_viewport().gui_get_focus_owner() as Button
	if selected != null and _rows.is_ancestor_of(selected):
		_cursor.move_to(selected)


## Without enough HP it's greyed out, but can still be selected to see why.
func _update_retry_button() -> void:
	_retry_button.disabled = not level.can_retry()


func _get_retry_hint() -> String:
	if not level.can_retry():
		return no_retry_hint % level.retry_cost
	if level.is_time_attack():
		return run_retry_hint % level.retry_cost
	return (retry_hint if level.has_reached_checkpoint() else retry_from_start_hint) % level.retry_cost


func _on_retry_pressed() -> void:
	MenuSounds.accept(self)
	close()
	level.retry_from_checkpoint()


func _on_restart_pressed() -> void:
	MenuSounds.accept(self)
	close()
	level.restart_from_menu()


## The options take this menu's place until they are closed.
func _on_options_pressed() -> void:
	MenuSounds.accept(self)
	_panel.hide()
	_control_hints.hide()
	_options_menu.open()


func _on_options_closed() -> void:
	_panel.show()
	_control_hints.show()
	_options_button.grab_focus()


func _on_title_pressed() -> void:
	MenuSounds.accept(self)
	close()
	level.go_to_title()


func _on_quit_pressed() -> void:
	MenuSounds.accept_and_quit(self)
