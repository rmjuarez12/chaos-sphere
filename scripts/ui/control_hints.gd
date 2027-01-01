class_name ControlHints
extends Control
## The controls along the bottom of the screen, for the device in use (see
## InputGlyph). Put it inside the Hud of a stage that should show them.
## Only there while the player can roll, and never in Time Attack.
## The pause menu shows them too, in every stage and mode (`is_always_shown`).

## Leaves it to its parent when they are there. Also shows how to put the camera
## back behind the ball.
@export var is_always_shown: bool = false

@onready var _ability: Control = %Ability
@onready var _reset_camera: Control = %ResetCamera


func _ready() -> void:
	var character: CharacterData = CharacterCatalog.get_selected(self)
	_ability.visible = character != null and character.power != null
	if _ability.visible:
		(%AbilityLabel as Label).text = character.power_hint
	_reset_camera.visible = is_always_shown
	if is_always_shown:
		return
	hide()
	var level: Level = Level.find_around(self)
	if level == null or level.is_time_attack():
		return
	level.ball_respawned.connect(show)
	level.level_completed.connect(hide)
	level.game_over.connect(hide)


## The pause menu's own ones take their place. Those go on while it's paused, so
## they never get told.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		modulate.a = 0.0
	elif what == NOTIFICATION_UNPAUSED:
		modulate.a = 1.0
