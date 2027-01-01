class_name SpeechBubble
extends Control
## A few words from somebody on the screen, typed out like in a DialogueBox. Its tail points
## to `target`, down on the left.

signal mouth_moved(is_moved: bool)

const PADDING := Vector2(18.0, 10.0)
const TAIL := Vector2(18.0, 20.0)
const INK_WIDTH: float = 4.0

@export var paper_color: Color = Color(1.0, 0.99, 0.95)
@export var ink_color: Color = Color("0d1229")
## It stays that long after the last letter.
@export_range(0.0, 20.0, 0.1, "suffix:s") var stay_duration: float = 1.8

## On the screen.
var target := Vector2.ZERO:
	set(value):
		target = value
		_place()

## It doesn't go further right than this.
var right_limit: float = INF

var _stay: float = 0.0
var _tween: Tween

@onready var _label: Label = %Words
@onready var _voice: TypedText = %Voice


func _ready() -> void:
	hide()
	_voice.mouth_moved.connect(mouth_moved.emit)


func say(words: String, speaker: SpeakerData) -> void:
	_label.text = words
	_label.reset_size()
	size = _label.get_minimum_size() + PADDING * 2.0
	_label.position = PADDING
	pivot_offset = Vector2(0.0, size.y)
	_stay = stay_duration
	_place()
	queue_redraw()
	show()
	_voice.start(_label, words, speaker)
	_pop(Vector2.ONE * 0.5, Vector2.ONE, 0.25)


func stop() -> void:
	_voice.finish()
	_voice.set_process(false)
	hide()


func _process(delta: float) -> void:
	if not visible or _voice.is_typing():
		return
	_stay -= delta
	if _stay <= 0.0:
		stop()


func _place() -> void:
	position = target + Vector2(TAIL.x * 0.5, -TAIL.y - size.y)
	position.x = minf(position.x, right_limit - size.x)
	queue_redraw()


func _pop(from: Vector2, to: Vector2, duration: float) -> void:
	if _tween != null:
		_tween.kill()
	scale = from
	_tween = create_tween()
	_tween.tween_property(self, "scale", to, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	# The tail starts near `target`, but on the straight part of the lower edge.
	var tip: float = target.x - position.x
	var base: float = clampf(tip + TAIL.x * 1.4, 16.0, maxf(size.x - 16.0 - TAIL.x, 16.0))
	var tail := PackedVector2Array([Vector2(base, size.y - INK_WIDTH), Vector2(tip, size.y + TAIL.y), Vector2(base + TAIL.x, size.y - INK_WIDTH)])
	MenuFrame.draw_box(self, box, ink_color, 18.0)
	draw_colored_polygon(tail, ink_color)
	MenuFrame.draw_box(self, box.grow(-INK_WIDTH), paper_color, 18.0 - INK_WIDTH)
	draw_colored_polygon(PackedVector2Array([tail[0] + Vector2(5.0, -2.0), tail[1] + Vector2(5.0, -8.0), tail[2] + Vector2(-6.0, -2.0)]), paper_color)
