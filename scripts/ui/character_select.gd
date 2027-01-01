class_name CharacterSelect
extends Node3D
## Comes after Start on the title: pick who rides in the ball. The stage select
## comes next, or the first stage right away while there's nothing else to choose.
## Lists every character in CharacterCatalog.

const SCENE_PATH := "res://scenes/ui/character_select.tscn"

@export_group("Model")
## How fast the shown model turns.
@export_range(-180.0, 180.0, 1.0, "suffix:°/s") var turn_speed: float = 30.0
## Where it starts turning from (0 = facing the player).
@export_range(-180.0, 180.0, 1.0, "suffix:°") var start_angle: float = -20.0
## The model celebrates this long before the stage loads.
@export_range(0.0, 3.0, 0.05, "suffix:s") var chosen_duration: float = 0.7

@export_group("Roster")
@export var portrait_size: Vector2 = Vector2(92.0, 92.0)

var _characters: Array[CharacterData] = []
var _shown: CharacterData
var _animation_player: AnimationPlayer
var _is_leaving: bool = false

@onready var _pivot: Node3D = %ModelPivot
@onready var _roster: HBoxContainer = %Roster
@onready var _name_label: Label = %NameLabel
@onready var _power_label: Label = %PowerLabel
@onready var _description_label: Label = %DescriptionLabel


func _ready() -> void:
	GameMusic.play(self, GameMusic.Track.CHARACTER_SELECT)
	%BackButton.pressed.connect(_go_back)
	_characters = CharacterCatalog.get_all()
	if _characters.is_empty():
		push_warning("CharacterSelect: no characters in %s." % CharacterCatalog.FOLDER)
		_start.call_deferred()
		return
	var progress: PlayerProgress = _progress()
	var first: Button
	for character: CharacterData in _characters:
		var button: Button = _add_portrait(character)
		if first == null or (progress != null and progress.selected_character == character.id):
			first = button
	first.grab_focus()


func _process(delta: float) -> void:
	_pivot.rotation.y = wrapf(_pivot.rotation.y + deg_to_rad(turn_speed) * delta, -PI, PI)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _add_portrait(character: CharacterData) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"PortraitButton"
	button.custom_minimum_size = portrait_size
	button.tooltip_text = character.display_name
	if character.portrait != null:
		button.icon = character.portrait
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		button.text = character.display_name.left(1)
	button.focus_entered.connect(_show_character.bind(character))
	button.pressed.connect(_choose.bind(character))
	MouseFocus.follow(button)
	MenuSounds.watch(button)
	_roster.add_child(button)
	return button


func _show_character(character: CharacterData) -> void:
	if _is_leaving or character == _shown:
		return
	_shown = character
	_name_label.text = character.display_name
	_description_label.text = character.description
	(%SpeedPips as StatPips).value = character.speed
	(%BrakePips as StatPips).value = character.brake
	(%WeightPips as StatPips).value = character.weight
	(%AirPips as StatPips).value = character.air
	_power_label.visible = character.power != null
	_power_label.text = "%s: %s" % [character.power_name, character.power_description]
	_show_best_run(character)
	for old: Node in _pivot.get_children():
		_pivot.remove_child(old)
		old.queue_free()
	_animation_player = null
	# Models face -Z; the camera looks from +Z.
	_pivot.rotation.y = PI + deg_to_rad(start_angle)
	if character.model == null:
		return
	var model: Node = character.model.instantiate()
	_pivot.add_child(model)
	_animation_player = CharacterData.find_animation_player(model)
	_play(BallCharacter.ANIM_IDLE)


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
	_play(BallCharacter.ANIM_CELEBRATE)
	await get_tree().create_timer(chosen_duration).timeout
	_start()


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


func _play(clip: StringName) -> void:
	if _animation_player != null and _animation_player.has_animation(clip):
		_animation_player.play(clip)


func _progress() -> PlayerProgress:
	return get_node_or_null(^"/root/GameProgress") as PlayerProgress
