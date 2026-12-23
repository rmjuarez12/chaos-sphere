class_name OptionsMenu
extends CanvasLayer
## Volumes and fullscreen, on top of the menu that opens it (title or pause).
## That menu waits for `closed` and then takes the selection back. Everything
## applies right away and is saved by GameSettings.

signal closed

var is_open: bool = false

var _settings: GameSettings

@onready var _rows: VBoxContainer = %Rows
@onready var _music_row: OptionRow = %MusicRow
@onready var _sounds_row: OptionRow = %SoundsRow
@onready var _voices_row: OptionRow = %VoicesRow
@onready var _fullscreen_row: OptionRow = %FullscreenRow
@onready var _back_button: Button = %BackButton
@onready var _voice_player: AudioStreamPlayer = $VoicePlayer


func _ready() -> void:
	hide()
	_settings = GameSettings.find(self)
	for button: Button in [_music_row, _sounds_row, _voices_row, _fullscreen_row, _back_button]:
		var cursor := MenuCursor.new()
		cursor.show_behind_parent = true
		cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cursor.hide()
		button.add_child(cursor)
		cursor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.focus_entered.connect(cursor.show)
		button.focus_exited.connect(cursor.hide)
		MouseFocus.follow(button)
		MenuSounds.watch(button)
	_back_button.pressed.connect(close)
	_music_row.value_changed.connect(_on_volume_changed.bind(GameSettings.MUSIC))
	_sounds_row.value_changed.connect(_on_volume_changed.bind(GameSettings.SOUNDS))
	_voices_row.value_changed.connect(_on_volume_changed.bind(GameSettings.VOICES))
	_fullscreen_row.value_changed.connect(_on_fullscreen_changed)


func open() -> void:
	if is_open:
		return
	is_open = true
	if _settings != null:
		_music_row.value = _settings.get_volume(GameSettings.MUSIC)
		_sounds_row.value = _settings.get_volume(GameSettings.SOUNDS)
		_voices_row.value = _settings.get_volume(GameSettings.VOICES)
		_fullscreen_row.value = int(_settings.is_fullscreen)
	show()
	_music_row.grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	MenuSounds.cancel(self)
	hide()
	closed.emit()


## Before the pause menu's own _input, which would close that one too.
func _input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		close()


func _on_volume_changed(volume: int, bus: StringName) -> void:
	if _settings != null:
		_settings.set_volume(bus, volume)
	if bus == GameSettings.VOICES:
		_say_something()
	else:
		MenuSounds.move(self)


func _on_fullscreen_changed(value: int) -> void:
	MenuSounds.accept(self)
	if _settings != null:
		_settings.is_fullscreen = value == 1


## A line of the chosen character (or the first one), to hear how loud it is.
func _say_something() -> void:
	var character: CharacterData = CharacterCatalog.get_selected(self)
	if character == null:
		character = CharacterCatalog.get_all().front()
	if character == null or character.checkpoint_sound == null:
		return
	_voice_player.stream = character.checkpoint_sound
	_voice_player.volume_db = character.voice_volume_db
	_voice_player.play()
