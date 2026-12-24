@tool
class_name FrozenWaterfall
extends StagePiece
## Wall of frozen water that pours over an edge. Solid, so the camera stays in
## front of it.
## Origin: middle of the top edge. It hangs down from there and faces +Z.

## Metres between the points of the surface.
const DETAIL: float = 0.5
## How far back the water comes from, and how round it goes over the edge.
const LIP: float = 3.0
## The strands end at different heights, up to this far above the bottom.
const RAGGED_END: float = 5.0

@export var size: Vector2 = Vector2(30.0, 20.0):
	set(value):
		size = value
		queue_rebuild()
## How far the frozen strands stand out.
@export_range(0.0, 3.0, 0.05, "suffix:m") var bulge: float = 0.8:
	set(value):
		bulge = value
		queue_rebuild()


func _build() -> void:
	# A plain block instead of every strand: the camera glides along it.
	var block := BoxShape3D.new()
	block.size = Vector3(size.x, size.y - RAGGED_END, LIP + bulge)
	_add_shape_and_mesh(block, _create_sheet(), Transform3D.IDENTITY)
	(_generated_nodes[0] as Node3D).position = Vector3(0.0, -block.size.y * 0.5, bulge - block.size.z * 0.5)


func _create_sheet() -> ArrayMesh:
	var columns: int = ceili(size.x / DETAIL)
	var rows: int = ceili(size.y + LIP)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows + 1:
		for column in columns + 1:
			var along: float = (float(column) / columns - 0.5) * size.x
			var down: float = float(row) / rows * (size.y + LIP)
			surface.set_uv(Vector2(along, down))
			surface.add_vertex(_point(along, down))
	for row in rows:
		for column in columns:
			var corner: int = row * (columns + 1) + column
			for index: int in [0, 1, columns + 1, 1, columns + 2, columns + 1]:
				surface.add_index(corner + index)
	surface.generate_normals()
	surface.set_material(_material())
	return surface.commit()


## `down` is measured along the water: back to front over the lip, then down.
func _point(along: float, down: float) -> Vector3:
	var strands: float = absf(sin(along * 0.9 + sin(along * 0.37) * 2.0)) * 0.7 + absf(sin(along * 2.3 + 1.0)) * 0.3
	var end: float = size.y - (1.0 - strands) * RAGGED_END
	var out: float = strands * bulge
	if down < LIP:
		var turn: float = down / LIP * PI * 0.5
		return Vector3(along, cos(turn) - 1.0 + out * 0.3, (sin(turn) - 1.0) * LIP + out * sin(turn))
	return Vector3(along, -1.0 + out * 0.3 - (down - LIP) / size.y * (end - 1.0), out)


func _default_material() -> Material:
	return preload("res://materials/stages/frozen_waterfall.tres")
