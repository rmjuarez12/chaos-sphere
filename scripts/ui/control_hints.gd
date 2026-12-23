class_name ControlHints
extends Control
## The controls along the bottom of the screen, for the device in use (see
## InputGlyph). Put it inside the Hud of a stage that should show them.
## Only there while the player can roll, and never in Time Attack.

@onready var _ability: Control = %Ability


func _ready() -> void:
	hide()
	var level: Level = Level.find_around(self)
	if level == null or level.is_time_attack():
		return
	var character: CharacterData = CharacterCatalog.get_selected(self)
	_ability.visible = character != null and character.power != null
	level.ball_respawned.connect(show)
	level.level_completed.connect(hide)
	level.game_over.connect(hide)
