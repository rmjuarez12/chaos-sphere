class_name CharacterSelect
extends Node3D
## Comes after Start on the title: pick who rides in the ball. The stage select
## comes next, or the first stage right away while there's nothing else to choose.
## Lists every character in CharacterCatalog.

const SCENE_PATH := "res://scenes/ui/character_select.tscn"
const WIDE: float = 16.0 / 9.0

@export_group("Stage")
## The colours behind everybody change in this time.
@export_range(0.05, 3.0, 0.05, "suffix:s") var sweep_duration: float = 0.45

## A new name and ability pop in from this size.
@export_range(0.1, 3.0, 0.05) var pop_scale: float = 0.6
@export_range(0.05, 3.0, 0.05, "suffix:s") var pop_duration: float = 0.35
## From one stat to the next.
@export_range(0.0, 1.0, 0.01, "suffix:s") var stat_delay: float = 0.06
## Room between what they say and the panel.
@export_range(0.0, 200.0, 1.0, "suffix:px") var bubble_gap: float = 14.0

@export_group("Leaving")
## The panels are off the screen after this time.
@export_range(0.05, 3.0, 0.05, "suffix:s") var clear_duration: float = 0.4

@export_group("Roster")
@export var badge_size: Vector2 = Vector2(144.0, 144.0)

var _characters: Array[CharacterData] = []
var _shown: CharacterData
var _is_leaving: bool = false
var _has_greeted: bool = true
var _last_line: String = ""
var _sweep: Tween
var _pop: Tween

@onready var _camera: Camera3D = %Camera
@onready var _wide_fov: float = _camera.fov
@onready var _lineup: SelectLineup = %Lineup
@onready var _bubble: SpeechBubble = %Bubble
@onready var _backdrop: ShaderMaterial = (%Backdrop as MeshInstance3D).material_override
@onready var _ring: StandardMaterial3D = (%Ring as MeshInstance3D).material_override
@onready var _info_panel: Control = %InfoPanel
@onready var _roster: VBoxContainer = %Roster
@onready var _name_label: Label = %NameLabel
@onready var _name_tag: TitleSign = $Ui/Root/InfoPanel/NameSpot/NameLabel/Board
@onready var _power_box: Control = %PowerBox
@onready var _power_badge: PanelContainer = %PowerBadge
@onready var _description_label: Label = %DescriptionLabel


func _ready() -> void:
	GameMusic.play(self, GameMusic.Track.CHARACTER_SELECT)
	%BackButton.pressed.connect(_go_back)
	_characters = CharacterCatalog.get_all()
	if _characters.is_empty():
		push_warning("CharacterSelect: no characters in %s." % CharacterCatalog.FOLDER)
		_start.call_deferred()
		return
	_fit_view()
	get_viewport().size_changed.connect(_fit_view)
	_lineup.setup(_characters)
	_bubble.mouth_moved.connect(_on_mouth_moved)
	var progress: PlayerProgress = _progress()
	var first: Button
	for character: CharacterData in _characters:
		var button: Button = _add_badge(character)
		if first == null or (progress != null and progress.selected_character == character.id):
			first = button
	_link_badges()
	first.grab_focus()


func _process(_delta: float) -> void:
	if not _has_greeted and _lineup.is_settled():
		_has_greeted = true
		_say(_pick_line(_shown))
	if _bubble.visible and not _is_leaving:
		_place_bubble()


## On screens that are less wide, as much fits next to the panel as on a wide one.
func _fit_view() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var narrowness: float = maxf(WIDE * screen.y / screen.x, 1.0)
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_wide_fov) * 0.5) * narrowness))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _add_badge(character: CharacterData) -> Button:
	var badge := CharacterBadge.new(character)
	badge.custom_minimum_size = badge_size
	badge.focus_entered.connect(_show_character.bind(character))
	badge.pressed.connect(_choose.bind(character))
	MouseFocus.follow(badge)
	MenuSounds.watch(badge)
	_roster.add_child(badge)
	return badge


## They are above each other, but left and right go through them as well.
func _link_badges() -> void:
	for i: int in range(1, _roster.get_child_count()):
		var above := _roster.get_child(i - 1) as Control
		var below := _roster.get_child(i) as Control
		above.focus_neighbor_right = above.get_path_to(below)
		below.focus_neighbor_left = below.get_path_to(above)


func _show_character(character: CharacterData) -> void:
	if _is_leaving or character == _shown:
		return
	var is_first: bool = _shown == null
	_shown = character
	_has_greeted = false
	_bubble.stop()
	_lineup.bring_forward(character, is_first)
	_show_colors(character, is_first)
	_show_info(character)
	_show_best_run(character)


func _show_info(character: CharacterData) -> void:
	_name_label.text = character.display_name
	_name_label.reset_size()
	_name_tag.tag_color = character.select_color.darkened(0.1)
	_description_label.text = character.description
	var bars: Array[StatBar] = [%SpeedBar, %BrakeBar, %WeightBar, %AirBar]
	var values: Array[int] = [character.speed, character.brake, character.weight, character.air]
	for i: int in bars.size():
		bars[i].lit_color = character.select_color
		bars[i].flow_to(values[i], stat_delay * i)
	_power_box.visible = character.power != null
	(%PowerLabel as Label).text = character.power_name
	(%PowerDescriptionLabel as Label).text = character.power_description
	(%PowerIcon as TextureRect).texture = character.power_icon
	(_power_badge.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color = character.select_color
	_pop_in([_name_label, _power_badge])


func _pop_in(items: Array[Control]) -> void:
	if _pop != null:
		_pop.kill()
	_pop = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for item: Control in items:
		item.pivot_offset = item.size * 0.5
		_pop.tween_property(item, "scale", Vector2.ONE, pop_duration).from(Vector2.ONE * pop_scale)


## The new ones sweep across the old ones.
func _show_colors(character: CharacterData, is_instant: bool) -> void:
	if _sweep != null:
		_sweep.kill()
		_settle_colors()
	_backdrop.set_shader_parameter(&"next_color", character.select_color)
	_backdrop.set_shader_parameter(&"next_sign_texture", character.select_sign)
	if is_instant:
		_ring.albedo_color = character.select_color.lightened(0.45)
		_settle_colors()
		return
	_sweep = create_tween()
	_sweep.tween_property(_backdrop, "shader_parameter/sweep", 1.0, sweep_duration).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sweep.parallel().tween_property(_ring, "albedo_color", character.select_color.lightened(0.45), sweep_duration)
	_sweep.tween_callback(_settle_colors)


func _settle_colors() -> void:
	for parameter: String in ["color", "sign_texture"]:
		_backdrop.set_shader_parameter(parameter, _backdrop.get_shader_parameter("next_" + parameter))
	_backdrop.set_shader_parameter(&"sweep", 0.0)


## Not the same one twice in a row.
func _pick_line(character: CharacterData) -> String:
	var lines: Array = Array(character.select_lines)
	if lines.size() > 1:
		lines.erase(_last_line)
	_last_line = lines.pick_random() if not lines.is_empty() else ""
	return _last_line


func _say(line: String) -> void:
	var speaker: StoryCharacter = _lineup.get_front()
	if line.is_empty() or speaker == null:
		return
	speaker.speak(CharacterModel.Face.JOY)
	_bubble.say(line, SpeakerData.find(speaker.data.id, self))
	_place_bubble()


func _place_bubble() -> void:
	_bubble.right_limit = _info_panel.position.x - bubble_gap
	_bubble.target = _camera.unproject_position(_lineup.get_speech_place())


func _on_mouth_moved(is_moved: bool) -> void:
	var speaker: StoryCharacter = _lineup.get_front()
	if speaker != null:
		speaker.move_mouth(is_moved)


## Rank and time of the character's best Time Attack run; only shown in that
## mode, and hidden without one. With several worlds to choose from, the stage
## select shows them.
func _show_best_run(character: CharacterData) -> void:
	var progress: PlayerProgress = _progress()
	var world: WorldData = _get_only_run()
	var time: float = progress.get_best_run_time(character.id, world.id) if world != null else -1.0
	(%BestRun as Control).visible = time >= 0.0
	if time < 0.0:
		return
	var rank: StageRank.Grade = world.get_run_rank(character, time)
	(%RunRankLabel as Label).text = StageRank.get_letter(rank)
	(%RunRankLabel as Label).add_theme_color_override("font_color", StageRank.get_color(rank))
	(%RunTimeLabel as Label).text = Hud.format_time(time)


func _choose(character: CharacterData) -> void:
	if _is_leaving:
		return
	_show_character(character)
	_is_leaving = true
	MenuSounds.accept(self)
	var progress: PlayerProgress = _progress()
	if progress != null:
		progress.selected_character = character.id
	_has_greeted = true
	_say(character.chosen_line)
	_clear_screen()
	_lineup.rolling.connect(_bubble.stop)
	await _lineup.leave()
	_start()


## Everything but the characters, out over the nearest edge.
func _clear_screen() -> void:
	var away: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	var ways: Dictionary[Control, Vector2] = {
		_info_panel: Vector2(420.0, 0.0), %BestRun: Vector2(420.0, 0.0), _roster: Vector2(-300.0, 0.0),
		%TitleLabel: Vector2(0.0, -150.0), %BackButton: Vector2(0.0, 150.0),
	}
	for panel: Control in ways:
		away.tween_property(panel, "position", ways[panel], clear_duration).as_relative()


func _start() -> void:
	var progress: PlayerProgress = _progress()
	if progress != null:
		progress.start_new_run()
	var stages: Array[StageData] = WorldCatalog.get_stages()
	var first: StageData = stages[0]
	var has_choice: bool = stages.size() > 1 and WorldCatalog.is_unlocked(stages[1].id, progress)
	if progress != null and progress.is_time_attack:
		var world: WorldData = _get_only_run()
		has_choice = world == null
		if world != null:
			first = world.stages[0]
	if has_choice:
		ScreenTransition.go_to(self, StageSelect.SCENE_PATH)
		return
	var is_time_attack: bool = progress != null and progress.is_time_attack
	ScreenTransition.go_to(self, WorldCatalog.find_with_stage(first.id).get_way_to(first, is_time_attack))


## The world Time Attack starts in when there's no choice, or null if there is
## (or in the normal game).
func _get_only_run() -> WorldData:
	var progress: PlayerProgress = _progress()
	if progress == null or not progress.is_time_attack:
		return null
	var worlds: Array[WorldData] = WorldCatalog.get_time_attack_worlds(progress)
	if worlds.size() > 1:
		return null
	return worlds[0] if worlds.size() == 1 else WorldCatalog.get_playable()[0]


func _go_back() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	MenuSounds.cancel(self)
	ScreenTransition.go_to(self, TitleScreen.SCENE_PATH, ScreenTransition.Style.PANELS)


func _progress() -> PlayerProgress:
	return get_node_or_null(^"/root/GameProgress") as PlayerProgress
