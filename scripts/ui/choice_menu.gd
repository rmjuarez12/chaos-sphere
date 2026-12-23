class_name ChoiceMenu
extends CanvasLayer
## Base for menus at the end of a run (results, game over): fades in, waits for
## one of its buttons and returns that choice. The caller acts on it and calls
## close() if the stage goes on; otherwise it stays up until the next scene.

signal _chosen(choice: int)

## Presses are ignored while fading in, so a stray one can't pick something.
@export_range(0.0, 3.0, 0.05, "suffix:s") var fade_duration: float = 0.35

var is_open: bool = false

var _accepts_input: bool = false

@onready var _root: Control = %Root
@onready var _hint_label: Label = %HintLabel
## Highlight behind the selected button; not every menu has one.
@onready var _cursor: MenuCursor = get_node_or_null(^"%Cursor")


func _ready() -> void:
	hide()


func close() -> void:
	is_open = false
	hide()


## `get_hint` returns the text shown while the button is selected.
func _set_up_choice(button: Button, choice: int, get_hint: Callable) -> void:
	button.pressed.connect(_choose.bind(choice))
	button.focus_entered.connect(func() -> void:
		_hint_label.text = get_hint.call()
		if _cursor != null:
			_cursor.show()
			_cursor.move_to(button))
	MouseFocus.follow(button)
	MenuSounds.watch(button)


func _wait_for_choice(first_button: Button) -> int:
	is_open = true
	_accepts_input = false
	_hint_label.text = ""
	if _cursor != null:
		_cursor.hide()  # until a button is selected
	_root.modulate.a = 0.0
	show()
	var tween: Tween = create_tween()
	tween.tween_property(_root, "modulate:a", 1.0, fade_duration)
	await tween.finished
	_accepts_input = true
	first_button.grab_focus()
	return await _chosen


func _choose(choice: int) -> void:
	if not _accepts_input:
		return
	_accepts_input = false
	MenuSounds.accept(self)
	_chosen.emit(choice)
