class_name DialogueBox
extends CanvasLayer
## Small message box for talking to the player (stage intros, new items).
## A page can be said by somebody, whose portrait and name it shows then.
## Shows its pages one at a time, letter by letter, while whoever talks moves the mouth and
## makes a sound for each syllable. The button (or ui_accept: Enter, Space, gamepad A)
## shows the rest of the page, then moves on, and the last page closes the box.
##
## Display only: it doesn't stop the game. Whoever calls open() waits for
## `closed` and decides what is on hold meanwhile (see Level.intro_dialogue).

signal closed
## `speaker`: null if it's nobody in particular.
signal page_shown(speaker: SpeakerData, face: CharacterModel.Face)
signal mouth_moved(speaker: SpeakerData, is_moved: bool)

const VOWELS := "aeiou"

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
## How they feel about it: one of CharacterModel.Face in small letters, e.g. "joy", for
## each page. Empty or missing = neutral.
@export var expressions: PackedStringArray = []
## Button text while there are more pages.
@export var next_text: String = "Next"
## Button text on the last page.
@export var close_text: String = "Got It!"

@export_group("Animation")
## Pop-in time. The button only works once it's done, so a key press left over
## from before doesn't skip the message.
@export_range(0.0, 2.0, 0.05, "suffix:s") var open_duration: float = 0.3

@export_group("Talking")
@export_range(5.0, 200.0, 1.0) var letters_per_second: float = 42.0
## Extra time after a comma or one of several dots, and after a sentence.
@export_range(0.0, 1.0, 0.01, "suffix:s") var comma_pause: float = 0.12
@export_range(0.0, 1.0, 0.01, "suffix:s") var sentence_pause: float = 0.28
## Syllables come no faster than this.
@export_range(0.02, 1.0, 0.01, "suffix:s") var syllable_time: float = 0.1
## How long the mouth is moved for each.
@export_range(0.02, 1.0, 0.01, "suffix:s") var mouth_time: float = 0.06
## For pages that nobody in particular says, in place of syllables.
@export var tick_sound: AudioStream = preload("res://assets/audio/text_tick.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var talk_volume_db: float = -14.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var tick_volume_db: float = -16.0
## How much higher or lower a syllable can be than the one before.
@export_range(0.0, 0.5, 0.01) var pitch_variation: float = 0.07
## For words in capitals, and for the end of a question.
@export_range(1.0, 2.0, 0.01) var raised_pitch: float = 1.15

var is_open: bool = false

var _page: int = 0
var _speaker: SpeakerData
var _portraits: Array[Texture2D] = []  # mouth as it is, mouth moved
var _text: String = ""  # the page as it can be read, without BBCode
var _typed: int = 0
var _wait: float = 0.0  # until the next letter
var _since_syllable: float = 0.0
var _mouth_left: float = 0.0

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
@onready var _voice: AudioStreamPlayer = %Voice


func _ready() -> void:
	hide()
	set_process(false)
	_button.pressed.connect(_on_button_pressed)


func _process(delta: float) -> void:
	_since_syllable += delta
	if _mouth_left > 0.0:
		_mouth_left -= delta
		if _mouth_left <= 0.0:
			_move_mouth(false)
	_wait -= delta
	while _wait <= 0.0 and is_typing():
		_type_letter()
	if not is_typing() and _mouth_left <= 0.0:
		set_process(false)


func is_typing() -> bool:
	return _typed < _text.length()


## Shows the rest of the page.
func finish_typing() -> void:
	_typed = _text.length()
	_body_label.visible_characters = -1


func _type_letter() -> void:
	var letter: String = _text[_typed]
	var next: String = _text[_typed + 1] if _typed + 1 < _text.length() else ""
	_typed += 1
	_body_label.visible_characters = _typed if is_typing() else -1
	_wait += 1.0 / letters_per_second
	if letter in ".!?" and next == " ":
		_wait += sentence_pause
	elif letter in ",:" or (letter == "." and next == "."):
		_wait += comma_pause
	if _since_syllable >= syllable_time and letter.to_lower() in VOWELS + "y":
		_say_syllable(letter)


func _say_syllable(letter: String) -> void:
	_since_syllable = 0.0
	var sound: AudioStream = tick_sound
	if _speaker != null:
		var vowel: int = maxi(VOWELS.find(letter.to_lower().replace("y", "i")), 0)
		sound = _speaker.talk_sounds[vowel] if vowel < _speaker.talk_sounds.size() else null
		_mouth_left = mouth_time
		_move_mouth(true)
	if sound == null:
		return
	_voice.bus = &"Voices" if _speaker != null else &"Sounds"
	_voice.volume_db = talk_volume_db if _speaker != null else tick_volume_db
	_voice.pitch_scale = 1.0
	if _speaker != null:
		_voice.pitch_scale += randf_range(-pitch_variation, pitch_variation)
		if _is_raised(letter):
			_voice.pitch_scale *= raised_pitch
	_voice.stream = sound
	_voice.play()


## In a word in capitals, or the last one of a question.
func _is_raised(letter: String) -> bool:
	var after: String = _text[_typed] if is_typing() else ""
	var before: String = _text[_typed - 2] if _typed > 1 else ""
	if letter != letter.to_lower() and (before + after).to_lower() != before + after and (before + after).to_upper() == before + after:
		return true
	var word_end: int = _typed
	while word_end < _text.length() and not _text[word_end] in " .,!?":
		word_end += 1
	return word_end < _text.length() and _text[word_end] == "?"


func _move_mouth(is_moved: bool) -> void:
	if _speaker == null:
		return
	_portrait.texture = _portraits[1 if is_moved else 0]
	mouth_moved.emit(_speaker, is_moved)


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
	set_process(false)  # not before the box is there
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
	if not is_open:
		return
	set_process(true)
	_button.disabled = false
	_button.grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	set_process(false)
	hide()
	closed.emit()


func _show_page(index: int) -> void:
	_page = index
	_body_label.text = SpeakerData.fill_in(pages[index], self)
	var face: CharacterModel.Face = CharacterModel.find_face(expressions[index] if index < expressions.size() else "")
	_text = _body_label.get_parsed_text()
	_typed = 0
	_wait = 0.0
	_since_syllable = syllable_time
	_mouth_left = 0.0
	_body_label.visible_characters = 0
	_show_speaker(speakers[index] if index < speakers.size() else "", face)
	page_shown.emit(_speaker, face)
	set_process(true)
	_button.text = close_text if index >= pages.size() - 1 else next_text


func _show_speaker(id: String, face: CharacterModel.Face) -> void:
	var before: SpeakerData = _speaker
	_speaker = SpeakerData.find(id, self) if not id.is_empty() else null
	_speaker_box.visible = _speaker != null
	_title_label.visible = _speaker == null and not title.is_empty()
	# The line would run through the name.
	_frame.divider_position = _divider if _speaker == null else 0.0
	if _speaker == null:
		return
	_name_label.text = _speaker.display_name
	_portraits = [_speaker.get_portrait(face), _speaker.get_portrait(face, true)]
	_portrait.texture = _portraits[0]
	_portrait_frame.visible = _speaker.portrait != null
	if before == null or before.display_name != _speaker.display_name:
		# A little nod from whoever begins to talk.
		_portrait_frame.pivot_offset = _portrait_frame.custom_minimum_size * 0.5
		_portrait_frame.scale = Vector2.ONE * 0.8
		create_tween().tween_property(_portrait_frame, "scale", Vector2.ONE, open_duration) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_button_pressed() -> void:
	if is_typing():
		finish_typing()
		return
	MenuSounds.accept(self)
	if _page < pages.size() - 1:
		_show_page(_page + 1)
	else:
		close()
