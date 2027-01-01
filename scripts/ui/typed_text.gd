class_name TypedText
extends AudioStreamPlayer
## Shows a text letter by letter, with a sound for each syllable, as if somebody was saying
## it. For dialogue boxes and speech bubbles, which show the text and move the mouth.

signal mouth_moved(is_moved: bool)

const VOWELS := "aeiou"

@export_range(5.0, 200.0, 1.0) var letters_per_second: float = 42.0
## Extra time after a comma or one of several dots, and after a sentence.
@export_range(0.0, 1.0, 0.01, "suffix:s") var comma_pause: float = 0.12
@export_range(0.0, 1.0, 0.01, "suffix:s") var sentence_pause: float = 0.28
## Syllables come no faster than this.
@export_range(0.02, 1.0, 0.01, "suffix:s") var syllable_time: float = 0.1
## How long the mouth is moved for each.
@export_range(0.02, 1.0, 0.01, "suffix:s") var mouth_time: float = 0.06
## For texts that nobody in particular says, in place of syllables.
@export var tick_sound: AudioStream = preload("res://assets/audio/text_tick.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var talk_volume_db: float = -14.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var tick_volume_db: float = -16.0
## How much higher or lower a syllable can be than the one before.
@export_range(0.0, 0.5, 0.01) var pitch_variation: float = 0.07
## For words in capitals, and for the end of a question.
@export_range(1.0, 2.0, 0.01) var raised_pitch: float = 1.15

var _label: Control
var _speaker: SpeakerData
var _text: String = ""
var _typed: int = 0
var _wait: float = 0.0  # until the next letter
var _since_syllable: float = 0.0
var _mouth_left: float = 0.0


func _ready() -> void:
	set_process(false)


## `label`: a Label or RichTextLabel that has the text already. `text`: what can be read of it,
## without BBCode. `speaker`: null if it's nobody in particular.
func start(label: Control, text: String, speaker: SpeakerData) -> void:
	_label = label
	_speaker = speaker
	_text = text
	_typed = 0
	_wait = 0.0
	_since_syllable = syllable_time
	_mouth_left = 0.0
	_label.set(&"visible_characters", 0)
	set_process(true)


func is_typing() -> bool:
	return _typed < _text.length()


## Shows the rest of it.
func finish() -> void:
	_typed = _text.length()
	if _label != null:
		_label.set(&"visible_characters", -1)


func _process(delta: float) -> void:
	_since_syllable += delta
	if _mouth_left > 0.0:
		_mouth_left -= delta
		if _mouth_left <= 0.0:
			mouth_moved.emit(false)
	_wait -= delta
	while _wait <= 0.0 and is_typing():
		_type_letter()
	if not is_typing() and _mouth_left <= 0.0:
		set_process(false)


func _type_letter() -> void:
	var letter: String = _text[_typed]
	var next: String = _text[_typed + 1] if _typed + 1 < _text.length() else ""
	_typed += 1
	_label.set(&"visible_characters", _typed if is_typing() else -1)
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
		mouth_moved.emit(true)
	if sound == null:
		return
	bus = &"Voices" if _speaker != null else &"Sounds"
	volume_db = talk_volume_db if _speaker != null else tick_volume_db
	pitch_scale = 1.0
	if _speaker != null:
		pitch_scale += randf_range(-pitch_variation, pitch_variation)
		if _is_raised(letter):
			pitch_scale *= raised_pitch
	stream = sound
	play()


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
