class_name CharacterHandling
extends Node
## Makes the chosen character's stats (CharacterData > Stats) change how the
## ball plays. A stat of 3 is the ball's own tuning, and so is having no chosen
## character; each point above or below shifts it by the steps set here.
## Also gives the ball the character's power.

const AVERAGE_STAT := 3

@export_group("References")
## The ball to set up. Empty = the parent node, if it is a Ball.
@export var ball: Ball

@export_group("Change per stat point")
## Speed: push from tilting while on the ground.
@export_range(0.0, 0.4, 0.01) var speed_step: float = 0.1
## Brake: tilting against the motion, and slowing down without tilting.
@export_range(0.0, 0.4, 0.01) var brake_step: float = 0.2
## Air: push from tilting while in the air.
@export_range(0.0, 0.4, 0.01) var air_step: float = 0.2
## Weight: how much less (or more, if light) bumpers and crashes throw the ball.
@export_range(0.0, 0.4, 0.01) var weight_step: float = 0.12


## The chosen character's power, or null.
var power: CharacterPower


## The power of that ball's character, or null.
static func find_power(of_ball: Ball) -> CharacterPower:
	var handling := of_ball.get_node_or_null(^"Handling") as CharacterHandling
	return handling.power if handling != null else null


## Asks on behalf of something thrown that's about to hit that ball at `place`: the
## character's power may keep it off.
static func shrugs_off(of_ball: Ball, place: Vector3) -> bool:
	var its_power: CharacterPower = find_power(of_ball)
	if its_power == null or not its_power.is_shielded():
		return false
	its_power.shrug_off(place)
	return true


func _ready() -> void:
	if ball == null:
		ball = get_parent() as Ball
	assert(ball != null, "CharacterHandling: 'ball' is not assigned and the parent is not a Ball.")
	var character: CharacterData = CharacterCatalog.get_selected(self)
	if character != null:
		apply(character)
		_add_power(character)


func apply(character: CharacterData) -> void:
	ball.ground_control = _factor(character.speed, speed_step)
	ball.brake_control = _factor(character.brake, brake_step)
	ball.air_control = _factor(character.air, air_step)
	ball.knockback = _factor(character.weight, -weight_step)


func _add_power(character: CharacterData) -> void:
	if character.power == null:
		return
	power = character.power.instantiate() as CharacterPower
	power.setup(ball)
	add_child(power)


func _factor(stat: int, step: float) -> float:
	return 1.0 + (stat - AVERAGE_STAT) * step
