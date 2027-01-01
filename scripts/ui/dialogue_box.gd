class_name DialogueBox
extends CanvasLayer
## Small message box for talking to the player (stage intros, new items).
## A page can be said by somebody, whose portrait and name it shows then.
## Shows its pages one at a time; the button (or ui_accept: Enter, Space,
## gamepad A) moves on, and the last page closes the box.
##
## Display only: it doesn't stop the game. Whoever calls open() waits for
## `closed` and decides what is on hold meanwhile (see Level.intro_dialogue).

signal closed

@export_group("Content")
## Only above pages that nobody in particular says: whoever talks has a name instead.
@export var title: String = ""
## One entry per page. BBCode works, e.g. [color=gold]coins[/color], and so do the names
## {player} and {partner}.
@export_multiline var pages: PackedStringArray = []
## Who says each page: "player" (the chosen character), "partner" (the other one), a
## character's id or a file in resources/speakers (see SpeakerData). Empty or missing =
## nobody in particular: the game itself, which explains or introduces something.
@export var speakers: PackedStringArray = []
## Button text while there are more pages.
@export var next_text: String = "Next"
## Button text on the last page.
@export var close_text: String = "Got It!"

@export_group("Animation")
## Pop-in time. The button only works once it's done, so a key press left over
## from before doesn't skip the message.
@export_range(0.0, 2.0, 0.05, "suffix:s") var open_duration: float = 0.3

var is_open: bool = false

var _page: int = 0
var _speaker: SpeakerData

@onready var _panel: PanelContainer = %Panel
@onready var _frame: MenuFrame = %Frame
@onready var _divider: float = _frame.divider_position
@onready var _title_label: Label = %TitleLabel
@onready var _body_label: RichTextLabel = %BodyLabel
@onready var _button: Button = %ContinueButton
@onready var _speaker_box: Control = %Speaker
@onready var _portrait_frame: Control = %PortraitFrame
@onready var _portrait: TextureRect = %Portrait
@onready var _name_label: Label = %NameLabel


func _ready() -> void:
	hide()
	_button.pressed.connect(_on_button_pressed)


## Shows the first page. With no pages it closes again right away.
func open() -> void:
	if is_open:
		return
	if pages.is_empty():
		closed.emit.call_deferred()
		return
	is_open = true
	_title_label.text = title
	_show_page(0)
	_button.disabled = true
	show()
	await get_tree().process_frame  # let the containers size the panel first
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2.ONE * 0.8
	_panel.modulate.a = 0.0
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(_panel, "scale", Vector2.ONE, open_duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate:a", 1.0, open_duration * 0.5)
	await tween.finished
	_button.disabled = false
	_button.grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	hide()
	closed.emit()


func _show_page(index: int) -> void:
	_page = index
	_body_label.text = SpeakerData.fill_in(pages[index], self)
	_show_speaker(speakers[index] if index < speakers.size() else "")
	_button.text = close_text if index >= pages.size() - 1 else next_text


func _show_speaker(id: String) -> void:
	var before: SpeakerData = _speaker
	_speaker = SpeakerData.find(id, self) if not id.is_empty() else null
	_speaker_box.visible = _speaker != null
	_title_label.visible = _speaker == null and not title.is_empty()
	# The line would run through the name.
	_frame.divider_position = _divider if _speaker == null else 0.0
	if _speaker == null:
		return
	_name_label.text = _speaker.display_name
	_portrait.texture = _speaker.portrait
	_portrait_frame.visible = _speaker.portrait != null
	if before == null or before.display_name != _speaker.display_name:
		# A little nod from whoever begins to talk.
		_portrait_frame.pivot_offset = _portrait_frame.custom_minimum_size * 0.5
		_portrait_frame.scale = Vector2.ONE * 0.8
		create_tween().tween_property(_portrait_frame, "scale", Vector2.ONE, open_duration) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_button_pressed() -> void:
	MenuSounds.accept(self)
	if _page < pages.size() - 1:
		_show_page(_page + 1)
	else:
		close()
