class_name TitleScreen
extends Control
## First screen of the game: its name (from Project Settings > Application) over
## an animated backdrop, Start, Time Attack, Options and Quit.
## Start and Time Attack set the game mode and lead to the character select,
## which begins a new run: fresh health, but shards and best times stay.
## Time Attack is a locked mystery until every shard of a world has been found.

## Also the scene the level's menus come back to.
const SCENE_PATH := "res://scenes/ui/title_screen.tscn"

## Shown in place of Time Attack while it's locked.
@export var locked_text: String = "???"

@export_group("Name")
## The name drifts up and down by this much.
@export_range(0.0, 30.0, 0.5, "suffix:px") var sway_height: float = 4.0
@export_range(0.5, 30.0, 0.5, "suffix:s") var sway_duration: float = 6.0

var _time: float = 0.0
var _is_leaving: bool = false

@onready var _name: Control = %Name
@onready var _name_label: Label = %NameLabel
@onready var _start_button: Button = %StartButton
@onready var _time_attack_button: Button = %TimeAttackButton
@onready var _options_button: Button = %OptionsButton
@onready var _quit_button: Button = %QuitButton
@onready var _panel: Control = %Panel
@onready var _options_menu: OptionsMenu = %OptionsMenu


func _ready() -> void:
	_name_label.text = str(ProjectSettings.get_setting("application/config/name")).to_upper()
	GameMusic.play(self, GameMusic.Track.TITLE)
	_start_button.pressed.connect(_start.bind(false))
	_time_attack_button.pressed.connect(_start.bind(true))
	_options_button.pressed.connect(_on_options_pressed)
	_options_menu.closed.connect(_on_options_closed)
	_quit_button.pressed.connect(_on_quit_pressed)
	var buttons: Array[Button] = [_start_button, _options_button, _quit_button]
	if not WorldCatalog.get_time_attack_worlds(_progress()).is_empty():
		buttons.append(_time_attack_button)
	else:
		_time_attack_button.text = locked_text
		_time_attack_button.disabled = true
		_time_attack_button.focus_mode = Control.FOCUS_NONE
	for button: Button in buttons:
		var highlight: MenuCursor = button.get_node("Highlight")
		button.focus_entered.connect(highlight.show)
		button.focus_exited.connect(highlight.hide)
		MouseFocus.follow(button)
		MenuSounds.watch(button)
	_start_button.grab_focus()


func _process(delta: float) -> void:
	_time += delta
	_name.position.y = sin(_time * TAU / sway_duration) * sway_height


func _start(is_time_attack: bool) -> void:
	if _is_leaving:
		return
	_is_leaving = true
	MenuSounds.accept(self)
	var progress: PlayerProgress = _progress()
	if progress != null:
		progress.is_time_attack = is_time_attack
	ScreenTransition.go_to(self, CharacterSelect.SCENE_PATH, ScreenTransition.Style.PANELS)


## The options take the menu's place until they are closed.
func _on_options_pressed() -> void:
	if _is_leaving:
		return
	MenuSounds.accept(self)
	_name.hide()
	_panel.hide()
	_options_menu.open()


func _on_options_closed() -> void:
	_name.show()
	_panel.show()
	_options_button.grab_focus()


func _on_quit_pressed() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	MenuSounds.accept_and_quit(self)


func _progress() -> PlayerProgress:
	return get_node_or_null(^"/root/GameProgress") as PlayerProgress
