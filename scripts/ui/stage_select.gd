class_name StageSelect
extends Node3D
## Comes after the character select once more than the first stage is unlocked:
## every stage in StageCatalog with its best time, rank and shard, and the selected
## one behind the menu, under its own sky. The chosen stage starts a new run
## with full health.

const SCENE_PATH := "res://scenes/ui/stage_select.tscn"

@export_group("Backdrop")
@export_range(-90.0, 90.0, 0.5, "suffix:°/s") var orbit_speed: float = 6.0
@export_range(-180.0, 180.0, 1.0, "suffix:°") var start_angle: float = 12.0
## How steeply the camera looks down on the stage.
@export_range(5.0, 85.0, 1.0, "suffix:°") var view_angle: float = 18.0
## Distance to the stage, compared with its size.
@export_range(0.2, 3.0, 0.05) var view_distance: float = 0.8
## Moves the stage to the right, out from behind the menu (share of the distance).
@export_range(0.0, 1.0, 0.01) var view_shift: float = 0.38

@export_group("Texts")
@export var locked_text: String = "Locked"
@export var no_time_text: String = "--.--"
@export var no_rank_text: String = "-"
@export var shard_found_text: String = "Found"
@export var shard_missing_text: String = "Missing"

@export_group("Rows")
@export var row_height: float = 48.0
@export var time_color: Color = Color(1.0, 1.0, 1.0)
@export var shard_color: Color = Color(0.4, 0.75, 1.0)
@export var missing_color: Color = Color(0.57, 0.67, 0.86)

var _shown: int = -1
var _is_leaving: bool = false
var _backdrop: Node3D
var _center: Vector3
var _distance: float = 1.0
var _angle: float = 0.0

@onready var _camera: Camera3D = %Camera3D
@onready var _rows: VBoxContainer = %Rows


func _ready() -> void:
	GameMusic.play(self, GameMusic.Track.CHARACTER_SELECT)
	%BackButton.pressed.connect(_go_back)
	_angle = deg_to_rad(start_angle)
	var progress: PlayerProgress = _progress()
	var first: Button
	for index: int in StageCatalog.STAGES.size():
		var button: Button = _add_row(index, progress)
		# The stage to go on with, or the first one if all are cleared.
		var is_cleared: bool = progress != null and progress.is_cleared(StageCatalog.STAGES[index]["id"])
		if first == null or (not button.disabled and not is_cleared):
			first = button
	first.grab_focus()


func _process(delta: float) -> void:
	_angle = wrapf(_angle + deg_to_rad(orbit_speed) * delta, -PI, PI)
	_place_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _place_camera() -> void:
	var pitch: float = deg_to_rad(view_angle)
	var direction := Vector3(sin(_angle) * cos(pitch), sin(pitch), cos(_angle) * cos(pitch))
	_camera.look_at_from_position(_center + direction * _distance, _center)
	_camera.h_offset = -_distance * view_shift


func _add_row(index: int, progress: PlayerProgress) -> Button:
	var stage: Dictionary = StageCatalog.STAGES[index]
	var button := Button.new()
	button.text = stage["name"]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = row_height
	_rows.add_child(button)
	if not StageCatalog.is_unlocked(index, progress):
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE
		_add_cell(button, %TimeHeader, locked_text, missing_color)
		return button

	var cursor := MenuCursor.new()
	cursor.show_behind_parent = true
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor.hide()
	button.add_child(cursor)
	cursor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.focus_entered.connect(cursor.show)
	button.focus_exited.connect(cursor.hide)
	button.focus_entered.connect(_show_stage.bind(index))
	button.pressed.connect(_choose.bind(index))
	MouseFocus.follow(button)
	MenuSounds.watch(button)

	var best: float = progress.get_best_time(stage["id"]) if progress != null else -1.0
	_add_cell(button, %TimeHeader, Hud.format_time(best) if best >= 0.0 else no_time_text, time_color)
	var rank: StageRank.Grade = progress.get_best_rank(stage["id"]) if progress != null else StageRank.Grade.NONE
	_add_cell(button, %RankHeader, no_rank_text if rank == StageRank.Grade.NONE else StageRank.get_letter(rank),
		missing_color if rank == StageRank.Grade.NONE else StageRank.get_color(rank))
	if stage["has_shard"]:
		var is_found: bool = progress != null and progress.has_shard(stage["id"])
		_add_cell(button, %ShardHeader, shard_found_text if is_found else shard_missing_text,
			shard_color if is_found else missing_color)
	return button


## Lines up with the header above it, which hangs from the panel's right edge too.
func _add_cell(row: Button, header: Label, text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 26)
	# The same outline as the row's own text, to stand out on the highlight too.
	label.add_theme_color_override("font_outline_color", row.get_theme_color("font_outline_color"))
	label.add_theme_constant_override("outline_size", row.get_theme_constant("outline_size"))
	row.add_child(label)
	label.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	label.offset_left = header.offset_left
	label.offset_right = header.offset_right
	label.offset_top = 0.0
	label.offset_bottom = 0.0


func _show_stage(index: int) -> void:
	if _is_leaving or index == _shown:
		return
	_shown = index
	if _backdrop != null:
		remove_child(_backdrop)
		_backdrop.queue_free()
	_backdrop = StageBackdrop.create(load(StageCatalog.STAGES[index]["path"]))
	add_child(_backdrop)
	var bounds: AABB = StageBackdrop.get_bounds(_backdrop)
	_center = bounds.get_center()
	_distance = bounds.size.length() * view_distance
	_place_camera()


func _choose(index: int) -> void:
	if _is_leaving:
		return
	_is_leaving = true
	MenuSounds.accept(self)
	var progress: PlayerProgress = _progress()
	if progress != null:
		progress.start_new_run()
	ScreenTransition.go_to(self, StageCatalog.STAGES[index]["path"])


func _go_back() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	MenuSounds.cancel(self)
	ScreenTransition.go_to(self, CharacterSelect.SCENE_PATH)


func _progress() -> PlayerProgress:
	return get_node_or_null(^"/root/GameProgress") as PlayerProgress
