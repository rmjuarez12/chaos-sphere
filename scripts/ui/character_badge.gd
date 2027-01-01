class_name CharacterBadge
extends Button
## A character to choose in the character select: looks out of a round frame like the gears
## on the floor. The selected one's is golden, bigger and turns, and they smile.

const TEETH: int = 12
const INK_WIDTH: float = 3.0
const PORTRAIT_SHADER: Shader = preload("res://shaders/badge_portrait.gdshader")

@export var selected_color: Color = Color("ffcf4d")
@export var idle_color: Color = Color("7f95c9")
## Behind the character.
@export var back_color: Color = Color("2f57a8")
@export var ink_color: Color = Color("0d1229")
## Of the one that isn't selected, compared with the one that is.
@export_range(0.1, 1.0, 0.01) var idle_scale: float = 0.8
@export_range(0.0, 1.0, 0.01) var idle_brightness: float = 0.72
@export_range(0.05, 2.0, 0.01, "suffix:s") var change_duration: float = 0.2
@export_range(0.0, 360.0, 1.0, "suffix:°/s") var turn_speed: float = 24.0

var character: CharacterData

var _selected: float = 0.0  # 0 to 1, a little more on the way
var _turned: float = 0.0
var _tween: Tween
var _portrait := TextureRect.new()


func _init(data: CharacterData = null) -> void:
	character = data


func _ready() -> void:
	for style: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed", &"disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	tooltip_text = character.display_name
	var cut := ShaderMaterial.new()
	cut.shader = PORTRAIT_SHADER
	_portrait.material = cut
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait)
	if character.badge == null:
		text = character.display_name.left(1)
	focus_entered.connect(_change.bind(true))
	focus_exited.connect(_change.bind(false))
	_change(false)


func _process(delta: float) -> void:
	_turned += deg_to_rad(turn_speed) * clampf(_selected, 0.0, 1.0) * delta
	queue_redraw()
	var radius: float = _get_radius()
	# Its lower edge is the circle's, and it is wider than that.
	_portrait.size = Vector2.ONE * radius * 1.95
	_portrait.position = _get_middle() + Vector2(-_portrait.size.x * 0.5, radius * 0.77 - _portrait.size.y)
	var cut := _portrait.material as ShaderMaterial
	cut.set_shader_parameter(&"middle", Vector2(0.5, 1.0 - 0.77 / 1.95))
	cut.set_shader_parameter(&"radius", 0.73 / 1.95)
	_portrait.self_modulate = Color.WHITE.darkened((1.0 - idle_brightness) * (1.0 - clampf(_selected, 0.0, 1.0)))


func _change(is_selected: bool) -> void:
	_portrait.texture = character.badge_selected if is_selected and character.badge_selected != null else character.badge
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_selected", float(is_selected), change_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _get_radius() -> float:
	return minf(size.x, size.y) * 0.46 * lerpf(idle_scale, 1.0, _selected)


## A little low: the head needs room above.
func _get_middle() -> Vector2:
	return size * Vector2(0.5, 0.53)


func _draw() -> void:
	var at: Vector2 = _get_middle()
	var radius: float = _get_radius()
	var lit: float = clampf(_selected, 0.0, 1.0)
	var metal: Color = idle_color.lerp(selected_color, lit)
	_draw_gear(at + Vector2(0.0, 5.0), radius, Color(0.0, 0.0, 0.0, 0.3))
	_draw_gear(at, radius, ink_color)
	_draw_gear(at, radius - INK_WIDTH, metal)
	draw_circle(at, radius * 0.73 + INK_WIDTH * 2.0, metal.darkened(0.3), true, -1.0, true)
	draw_circle(at, radius * 0.73 + INK_WIDTH, ink_color, true, -1.0, true)
	var back: Color = back_color.darkened(0.35 * (1.0 - lit))
	draw_circle(at, radius * 0.73, back.darkened(0.25), true, -1.0, true)
	draw_circle(at, radius * 0.56, back, true, -1.0, true)


func _draw_gear(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for tooth: int in TEETH:
		for corner: Vector2 in [Vector2(-0.34, 0.87), Vector2(-0.2, 1.0), Vector2(0.2, 1.0), Vector2(0.34, 0.87)]:
			points.append(at + Vector2.from_angle((tooth + corner.x) * TAU / TEETH + _turned) * radius * corner.y)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, color, 1.0, true)
