@tool
class_name BrokenChessPiece
extends FortressPiece
## White chess piece that a black one has taken: its foot still stands, and the rest lies
## beside it among the crumbs. Fits on one square of a ChessBoard; put it where no
## ChessPiece comes by. Origin: middle of the square.

@export var kind: ChessShape.Kind = ChessShape.Kind.PAWN:
	set(value):
		kind = value
		queue_rebuild()
@export_range(0.2, 3.0, 0.05) var size: float = 0.75:
	set(value):
		size = value
		queue_rebuild()
## Another number: broken in another way.
@export var number: int = 1:
	set(value):
		number = value
		queue_rebuild()


func _build() -> void:
	var halves: Array[Array] = ChessShape.create_halves(kind, number)
	_add_half(halves[0], Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3(-0.7, 0.0, 0.0)))
	# The rest has tipped over and rolled a little.
	var turn := Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, number * 1.3)
	var points: PackedVector3Array = halves[1][0]
	var box := AABB(turn * points[0] * size, Vector3.ZERO)
	for point: Vector3 in points:
		box = box.expand(turn * point * size)
	var middle: Vector3 = box.get_center()
	_add_half(halves[1], Transform3D(turn.scaled(Vector3.ONE * size), Vector3(0.95 - middle.x, -box.position.y - 0.04, -middle.z)))
	var random := RandomNumberGenerator.new()
	random.seed = number
	var crumb := BoxMesh.new()
	crumb.size = Vector3(0.3, 0.2, 0.24)
	crumb.material = ChessShape.WHITE
	for i: int in 7:
		var bit := MeshInstance3D.new()
		bit.mesh = crumb
		var at: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 7.0 + random.randf_range(-0.3, 0.3)) * random.randf_range(1.35, 1.8)
		bit.transform = Transform3D(Basis.from_euler(Vector3(random.randf_range(-0.4, 0.4), random.randf() * TAU, 0.3)).scaled(Vector3.ONE * random.randf_range(0.6, 1.2)), at + Vector3.UP * 0.07)
		_add_generated(bit)


func _add_half(half: Array, at: Transform3D) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = at * (half[0] as PackedVector3Array)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	_add_generated(collision)
	var look := MeshInstance3D.new()
	look.mesh = half[1]
	look.transform = at
	_add_generated(look)
