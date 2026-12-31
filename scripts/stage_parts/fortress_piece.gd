@tool
class_name FortressPiece
extends CampPiece
## Base for the Warden's fortress: black stone, iron, old gold and violet light.

const BRICK: Material = preload("res://materials/stages/fortress_brick.tres")
const STONE: Material = preload("res://materials/stages/fortress_stone.tres")
const IRON: Material = preload("res://materials/stages/fortress_iron.tres")
const GOLD: Material = preload("res://materials/stages/fortress_gold.tres")
const GLOW: Material = preload("res://materials/stages/fortress_glow.tres")
const STEEL: Material = preload("res://materials/stages/warden_steel.tres")


func _default_material() -> Material:
	return BRICK
