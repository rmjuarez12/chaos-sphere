@tool
class_name TribePiece
extends CampPiece
## Base for what the people of the serpent left in the jungle: solid blocks and
## posts of carved stone, with what remains of their paint.

const WALL: Material = preload("res://materials/stages/temple_wall.tres")
const STONE: Material = preload("res://materials/stages/tribe_stone.tres")
const SHADE: Material = preload("res://materials/stages/tribe_shade.tres")
const MOSS: Material = preload("res://materials/stages/jungle_moss.tres")
const FADED_RED: Material = preload("res://materials/stages/tribe_red.tres")
const GOLD: Material = preload("res://materials/stages/tribe_gold.tres")
const TEAL: Material = preload("res://materials/stages/tribe_teal.tres")
const JEWEL: Material = preload("res://materials/stages/tribe_jewel.tres")
const DARK: Material = preload("res://materials/stages/temple_dark.tres")
const EYE: Material = preload("res://materials/stages/temple_light.tres")
const PAINTS: Array[Material] = [FADED_RED, TEAL, GOLD]
