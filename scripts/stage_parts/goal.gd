class_name Goal
extends Area3D
## Goal gate trigger. Only reports that the ball passed through; the level
## decides what reaching the goal means (including whether it is locked).
##
## It can show a locked state (set by the level, e.g. while coins are missing):
## the portal turns red with a padlock and the sign shows how many are left.

signal goal_reached(ball: Ball)

@export_group("Locked Look")
@export var locked_ribbon_color: Color = Color(1.0, 0.25, 0.2, 0.35)
@export var locked_sign_color: Color = Color(1.0, 0.35, 0.3)
## Sign text while locked; %d is replaced by the number of coins left.
@export var locked_text: String = "%d COINS LEFT"
## Sign text when only one is left.
@export var locked_text_single: String = "1 COIN LEFT"

var is_locked: bool = false

var _ribbon_material: ShaderMaterial
var _open_ribbon_color: Color
var _open_text: String
var _open_sign_color: Color

@onready var _ribbon: MeshInstance3D = $Ribbon
@onready var _sign: Label3D = $Label3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# Own copy, so locking one goal never recolours another.
	_ribbon_material = _ribbon.mesh.surface_get_material(0).duplicate()
	_ribbon.material_override = _ribbon_material
	_open_ribbon_color = _ribbon_material.get_shader_parameter(&"color")
	_open_text = _sign.text
	_open_sign_color = _sign.modulate


## Shows the gate as locked (with how many items are still missing) or open.
func set_locked(locked: bool, items_left: int = 0) -> void:
	is_locked = locked
	if not is_node_ready():
		return
	_ribbon_material.set_shader_parameter(&"locked", locked)
	_ribbon_material.set_shader_parameter(&"color", locked_ribbon_color if locked else _open_ribbon_color)
	if locked:
		_sign.text = locked_text_single if items_left == 1 else locked_text % items_left
		_sign.modulate = locked_sign_color
	else:
		_sign.text = _open_text
		_sign.modulate = _open_sign_color


func _on_body_entered(body: Node3D) -> void:
	if body is Ball:
		goal_reached.emit(body)
