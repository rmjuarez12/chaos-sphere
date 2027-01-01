class_name SnowWake
extends MeshInstance3D
## The body of an Avalanche: the wave at its front and the heaps of snow it leaves behind
## on the floors, for good. Where there is no floor, or one that breaks away, nothing
## stays. Its shape is in avalanche_body.gdshader; this lays a strip for it along the way.

## Floors in this group don't outlast the avalanche (see Wreckage).
const COLLAPSING_GROUP := &"collapses"
const STEP: float = 0.7
const COLUMNS: int = 26

var _chase: Chase
var _is_laid: bool = false

@onready var _material := material_override as ShaderMaterial


func setup(chase: Chase, width: float, height: float) -> void:
	_chase = chase
	_material.set_shader_parameter(&"half_width", width * 0.5)
	_material.set_shader_parameter(&"crest_height", height)
	_material.set_shader_parameter(&"wave_length", chase.length)
	# The floors have to be there to be found.
	for _i: int in 2:
		await get_tree().physics_frame
	_lay(width * 0.5)


func _process(_delta: float) -> void:
	if _chase == null or not _is_laid:
		return
	var passed: float = _chase.get_passed()
	visible = _chase.is_moving or passed > _chase.start_front
	_material.set_shader_parameter(&"front", passed)


func _lay(half_width: float) -> void:
	var way: Curve3D = _chase.way
	var length: float = way.get_baked_length()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = ceili(length / STEP)
	for ring: int in rings + 1:
		var at: float = minf(ring * STEP, length)
		var here: Vector3 = way.sample_baked(at)
		# Smoothed, so that it isn't torn at the corners.
		var ahead: Vector3 = (way.sample_baked(minf(at + 2.0, length)) - way.sample_baked(maxf(at - 2.0, 0.0))).normalized()
		var side: Vector3 = ahead.cross(Vector3.UP).normalized()
		var up: Vector3 = side.cross(ahead)
		var floor_width: float = _get_floor_width(here, side, half_width)
		for column: int in COLUMNS + 1:
			surface.set_normal(up)
			surface.set_tangent(Plane(side, 1.0))
			surface.set_uv(Vector2(column * 2.0 / COLUMNS - 1.0, at))
			surface.set_color(Color(1.0 if floor_width > 0.0 else 0.0, clampf((floor_width + 0.9) / half_width, 0.0, 1.0), 0.0))
			surface.add_vertex(here)
		if ring == 0:
			continue
		for column: int in COLUMNS:
			var corner: int = ring * (COLUMNS + 1) + column
			var before: int = corner - COLUMNS - 1
			for index: int in [before, corner, before + 1, before + 1, corner, corner + 1]:
				surface.add_index(index)
	mesh = surface.commit()
	_is_laid = true


## From the middle to its edge; 0 = no floor.
func _get_floor_width(middle: Vector3, side: Vector3, most: float) -> float:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var reached: float = 0.0
	for metres: int in ceili(most) + 1:
		for way: float in [-1.0, 1.0]:
			var over: Vector3 = middle + side * way * metres + Vector3.UP * 3.0
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 5.0, StagePiece.STAGE_LAYER))
			if hit.is_empty() or hit["collider"] is ThinIce or (hit["collider"] as Node).is_in_group(COLLAPSING_GROUP):
				return reached
		reached = maxf(metres, 0.5)
	return reached
