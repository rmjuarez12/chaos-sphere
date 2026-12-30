@tool
class_name ChessStatue
extends FortressPiece
## Giant chess piece that doesn't move: one that was taken, or that waits for its turn.
## Origin: the floor it stands on. Turn it to lay it down.

@export var kind: ChessShape.Kind = ChessShape.Kind.PAWN:
	set(value):
		kind = value
		queue_rebuild()
@export var is_white: bool = true:
	set(value):
		is_white = value
		queue_rebuild()
@export_range(0.2, 10.0, 0.05) var size: float = 1.0:
	set(value):
		size = value
		queue_rebuild()
## Of the plinth below it. 0 = none.
@export_range(0.0, 60.0, 0.1, "suffix:m") var plinth: float = 0.0:
	set(value):
		plinth = value
		queue_rebuild()


func _build() -> void:
	for shape: CollisionShape3D in ChessShape.create_collision(kind):
		var cylinder := shape.shape as CylinderShape3D
		cylinder.radius *= size
		cylinder.height *= size
		shape.position *= size
		_add_generated(shape)
	var look := MeshInstance3D.new()
	look.mesh = ChessShape.get_mesh(kind, is_white)
	look.scale = Vector3.ONE * size
	_add_generated(look)
	if plinth > 0.0:
		var wide: float = ChessShape.RADIUS * 2.0 * size
		_box(Vector3(wide + 0.7, 0.5, wide + 0.7), Vector3.DOWN * 0.25, GOLD)
		_box(Vector3(wide + 0.4, plinth - 0.4, wide + 0.4), Vector3.DOWN * (plinth + 0.4) * 0.5, STONE)
