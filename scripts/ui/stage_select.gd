class_name StageSelect
extends Node3D
## Comes after the character select once more than the first stage is unlocked:
## the stages of a world with their best time, rank and shard, and the selected
## one behind the menu, under its own sky. Left and right switch worlds. The
## chosen stage starts a new run with full health.
## In Time Attack, once there's more than one world to run: the best run of each
## world instead of its stages.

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
## In place of the stages of a world that has none yet.
@export var coming_soon_text: String = "Coming soon!"
@export var run_title_text: String = "Choose a World"
@export var run_text: String = "Start Run"
@export_multiline var run_locked_text: String = "Find every Star Shard in this world to unlock its Time Attack."

@export_group("Rows")
@export var row_height: float = 48.0
@export var time_color: Color = Color(1.0, 1.0, 1.0)
@export var shard_color: Color = Color(0.4, 0.75, 1.0)
@export var missing_color: Color = Color(0.57, 0.67, 0.86)

var _worlds: Array[WorldData] = []
## Place of the shown world in _worlds.
var _world_index: int = 0
## The stage that belongs behind the menu. Until it's ready the last one stays.
var _shown: StageData
## The stage that is behind the menu.
var _backdrop_stage: StageData
var _is_leaving: bool = false
var _backdrop: Node3D
var _center: Vector3
var _distance: float = 1.0
var _angle: float = 0.0

@onready var _camera: Camera3D = %Camera3D
@onready var _loader: BackdropLoader = %BackdropLoader
@onready var _rows: VBoxContainer = %Rows
@onready var _switcher: WorldSwitcher = %WorldSwitcher
@onready var _message_label: Label = %MessageLabel


func _ready() -> void:
	GameMusic.play(self, GameMusic.Track.CHARACTER_SELECT)
	%BackButton.pressed.connect(_go_back)
	_loader.prepared.connect(_on_backdrop_prepared)
	_angle = deg_to_rad(start_angle)
	_switcher.switched.connect(_switch_world)
	if _is_time_attack():
		(%TitleLabel as Label).text = run_title_text
	_worlds = WorldCatalog.get_all()
	# A world without rows is as tall as one with five stages.
	var gap: int = _rows.get_theme_constant("separation")
	_message_label.custom_minimum_size.y = (%Header as Control).custom_minimum_size.y + 5.0 * (row_height + gap)
	_world_index = _find_first_world()
	_show_world()


func _process(delta: float) -> void:
	_angle = wrapf(_angle + deg_to_rad(orbit_speed) * delta, -PI, PI)
	_place_camera()


## Not _unhandled_input(): the selected row would use left and right up.
func _input(event: InputEvent) -> void:
	for step: int in [-1, 1]:
		var action: StringName = &"ui_left" if step < 0 else &"ui_right"
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			# A stick keeps sending events while it's held.
			if not event is InputEventJoypadMotion or Input.is_action_just_pressed_by_event(action, event):
				_switch_world(step)
			return


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _place_camera() -> void:
	var pitch: float = deg_to_rad(view_angle)
	var direction := Vector3(sin(_angle) * cos(pitch), sin(pitch), cos(_angle) * cos(pitch))
	_camera.look_at_from_position(_center + direction * _distance, _center)
	_camera.h_offset = -_distance * view_shift


## The world to go on with: the furthest one that's unlocked. In Time Attack, the
## one last played.
func _find_first_world() -> int:
	var progress: PlayerProgress = _progress()
	var first: int = 0
	for index: int in _worlds.size():
		var world: WorldData = _worlds[index]
		if not world.has_stages():
			continue
		if _is_time_attack():
			if world.id == progress.current_world:
				first = index
		elif WorldCatalog.is_unlocked(world.stages[0].id, progress):
			first = index
	return first


func _switch_world(step: int) -> void:
	var index: int = _world_index + step
	if _is_leaving or index < 0 or index >= _worlds.size():
		return
	_world_index = index
	MenuSounds.move(self)
	_show_world()


func _show_world() -> void:
	var world: WorldData = _worlds[_world_index]
	var progress: PlayerProgress = _progress()
	_switcher.show_world(world, _world_index > 0, _world_index < _worlds.size() - 1)
	for row: Node in _rows.get_children():
		if row != %Header:
			_rows.remove_child(row)
			row.queue_free()

	var message: String = ""
	if not world.has_stages():
		message = coming_soon_text
	elif _is_time_attack() and not WorldCatalog.is_time_attack_unlocked(world, progress):
		message = run_locked_text
	_message_label.text = message
	_message_label.visible = not message.is_empty()
	_rows.visible = message.is_empty()
	(%ShardHeader as Control).visible = not _is_time_attack()
	if not message.is_empty():
		if world.has_stages():
			_show_stage(world.stages[0])
		return
	if _is_time_attack():
		_add_run_row(world, progress).grab_focus()
		return

	var first: Button
	for stage: StageData in world.stages:
		var button: Button = _add_stage_row(stage, progress)
		# The stage to go on with, or the first one if all are cleared.
		var is_cleared: bool = progress != null and progress.is_cleared(stage.id)
		if not button.disabled and (first == null or not is_cleared):
			first = button
	if first != null:
		first.grab_focus()
	else:  # a locked world: a look at what's to come
		_show_stage(world.stages[0])


func _add_stage_row(stage: StageData, progress: PlayerProgress) -> Button:
	if not WorldCatalog.is_unlocked(stage.id, progress):
		var locked: Button = _add_row(stage.display_name)
		locked.disabled = true
		locked.focus_mode = Control.FOCUS_NONE
		_add_cell(locked, %TimeHeader, locked_text, missing_color)
		return locked

	var button: Button = _add_open_row(stage.display_name, stage)
	_add_result(button, progress.get_best_time(stage.id) if progress != null else -1.0,
		progress.get_best_rank(stage.id) if progress != null else StageRank.Grade.NONE)
	if stage.has_shard:
		var is_found: bool = progress != null and progress.has_shard(stage.id)
		_add_cell(button, %ShardHeader, shard_found_text if is_found else shard_missing_text,
			shard_color if is_found else missing_color)
	return button


## Time Attack: the chosen character's best run through the world.
func _add_run_row(world: WorldData, progress: PlayerProgress) -> Button:
	var button: Button = _add_open_row(run_text, world.stages[0])
	var time: float = progress.get_best_run_time(progress.selected_character, world.id)
	var character: CharacterData = CharacterCatalog.get_selected(self)
	if character == null:
		character = CharacterData.new()  # the plain capsule: standard times
	_add_result(button, time, world.get_run_rank(character, time) if time >= 0.0 else StageRank.Grade.NONE)
	return button


func _add_row(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = row_height
	_rows.add_child(button)
	return button


## A row that can be selected, showing the stage it starts.
func _add_open_row(text: String, stage: StageData) -> Button:
	var button: Button = _add_row(text)
	var cursor := MenuCursor.new()
	cursor.show_behind_parent = true
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor.hide()
	button.add_child(cursor)
	cursor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.focus_entered.connect(cursor.show)
	button.focus_exited.connect(cursor.hide)
	button.focus_entered.connect(_show_stage.bind(stage))
	button.pressed.connect(_choose.bind(stage))
	MouseFocus.follow(button)
	MenuSounds.watch(button)
	return button


func _add_result(row: Button, time: float, rank: StageRank.Grade) -> void:
	_add_cell(row, %TimeHeader, Hud.format_time(time) if time >= 0.0 else no_time_text, time_color)
	_add_cell(row, %RankHeader, no_rank_text if rank == StageRank.Grade.NONE else StageRank.get_letter(rank),
		missing_color if rank == StageRank.Grade.NONE else StageRank.get_color(rank))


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


func _show_stage(stage: StageData) -> void:
	if _is_leaving or stage == _shown:
		return
	_shown = stage
	if _backdrop == null:  # the first one: the screen isn't visible yet
		_backdrop = StageBackdrop.create(load(stage.scene_path))
		add_child(_backdrop)
		_frame_backdrop()
	elif stage == _backdrop_stage:
		_loader.cancel()
	else:
		_loader.request(stage.scene_path)


func _on_backdrop_prepared(backdrop: Node3D) -> void:
	remove_child(_backdrop)
	_backdrop.queue_free()
	_backdrop = backdrop
	_loader.reveal(_backdrop)
	_frame_backdrop()


## Points the camera at the stage behind the menu.
func _frame_backdrop() -> void:
	_backdrop_stage = _shown
	var bounds: AABB = StageBackdrop.get_bounds(_backdrop)
	_center = bounds.get_center()
	_distance = bounds.size.length() * view_distance
	StageBackdrop.surround(_backdrop, _center, _distance)
	_place_camera()


func _choose(stage: StageData) -> void:
	if _is_leaving:
		return
	_is_leaving = true
	_loader.cancel()
	MenuSounds.accept(self)
	var progress: PlayerProgress = _progress()
	if progress != null:
		progress.start_new_run()
	ScreenTransition.go_to(self, _worlds[_world_index].get_way_to(stage, _is_time_attack()))


func _go_back() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	_loader.cancel()
	MenuSounds.cancel(self)
	ScreenTransition.go_to(self, CharacterSelect.SCENE_PATH)


func _is_time_attack() -> bool:
	var progress: PlayerProgress = _progress()
	return progress != null and progress.is_time_attack


func _progress() -> PlayerProgress:
	return get_node_or_null(^"/root/GameProgress") as PlayerProgress
