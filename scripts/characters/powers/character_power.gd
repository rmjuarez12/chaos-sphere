class_name CharacterPower
extends Node3D
## Base of the characters' special abilities, used with the "power" action.
## CharacterHandling puts the chosen character's one (CharacterData.power) in
## the ball. Each power decides how it spends and regains `energy`.
##
## Stays at the ball's position without turning with it, so effects can simply
## be children of the power's scene.

const ACTION := &"power"

## 0 (empty) to 1 (full), shown in the HUD.
var energy: float = 1.0
var is_active: bool = false
var ball: Ball

var _level: Level
var _character: BallCharacter


## Call before adding it to the tree.
func setup(new_ball: Ball) -> void:
	ball = new_ball


func _ready() -> void:
	top_level = true
	# Placed every frame from the ball's interpolated transform.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_level = Level.find_around(ball)
	_character = ball.get_node_or_null(^"Character") as BallCharacter
	ball.teleported.connect(reset)


## Unhandled, so the press that closes a message or menu doesn't use the power.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and can_use():
		get_viewport().set_input_as_handled()
		_use()


func _process(_delta: float) -> void:
	global_position = ball.get_global_transform_interpolated().origin


func can_use() -> bool:
	return _is_in_play()


## Full again and not in use (the ball respawned).
func reset() -> void:
	energy = 1.0
	is_active = false


## Not while the ball drops in, or is held at the goal or game over.
func _is_in_play() -> bool:
	return not ball.freeze and (_level == null or _level.state == Level.State.PLAYING)


## Pressed while it can be used. To be overridden.
func _use() -> void:
	pass
