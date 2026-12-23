@tool
class_name StageLook
extends Node3D
## What a stage's floors and rails are made of. Goes on the node that holds the
## stage's pieces; pieces with a surface_material of their own keep that.

## Slopes and bridges (which are also the flat floors).
@export var floor_material: Material:
	set(value):
		floor_material = value
		_rebuild_pieces()
@export var rail_material: Material:
	set(value):
		rail_material = value
		_rebuild_pieces()
## Icicles under the floors. Empty = none.
@export var icicle_material: Material:
	set(value):
		icicle_material = value
		_rebuild_pieces()


## The look that applies to a piece, or null outside of a stage that has one.
static func of(piece: Node) -> StageLook:
	var node: Node = piece.get_parent()
	while node != null:
		if node is StageLook:
			return node
		node = node.get_parent()
	return null


func _rebuild_pieces() -> void:
	if not is_node_ready():
		return
	for piece: Node in find_children("*", "StaticBody3D", true, false):
		if piece is StagePiece:
			(piece as StagePiece).queue_rebuild()
