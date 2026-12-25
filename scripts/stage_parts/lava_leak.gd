@tool
class_name LavaLeak
extends FireJet
## Lava that leaks from the roof of a cave in a stream, down to a puddle. It burns
## like a flame (see FireJet), but once it flows it goes on. It can also burst open
## only as the ball gets close: the crack in the roof drips and glows first.
## Origin: the crack. It pours along +Y, so turn it upside down.

const SIDES: int = 14
const LENGTH_STEPS: int = 16
## The stream goes on into the roof and the floor, so it never ends in the air
## where those slope. Less than the rock of a WindingTunnel is thick.
const SUNK: float = 0.85
const PUDDLE_RINGS: int = 6
const PUDDLE_SIDES: int = 24
## Puddle, compared to the stream.
const PUDDLE_SIZE: float = 1.9
## It runs no further up a bank that is steeper than this (rise per metre).
const PUDDLE_SLOPE: float = 0.9

## It bursts open when the ball gets this close. 0 = it flows all the time.
@export_range(0.0, 80.0, 0.5, "suffix:m") var trigger_distance: float = 0.0

var _ball: Ball
var _is_waiting: bool = false
var _is_fitted: bool = false

@onready var _puddle: MeshInstance3D = $Puddle
@onready var _splash: GPUParticles3D = $Splash


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	if trigger_distance <= 0.0:
		calm_time = 0.0
		warning_time = 0.0
		return
	var level: Level = Level.find_around(self)
	_ball = level.ball if level != null else null
	if _ball != null:
		_ball.teleported.connect(close_up)
	close_up()


## Dry again, waiting for the ball.
func close_up() -> void:
	set_running(false)
	set_physics_process(true)
	_is_waiting = true


func burst() -> void:
	if _is_waiting:
		_is_waiting = false
		set_running(true)


func _physics_process(delta: float) -> void:
	if not _is_fitted:
		_is_fitted = true
		_fit()
	if _is_waiting:
		if _ball != null and _ball.global_position.distance_to(to_global(Vector3.UP * length)) < trigger_distance:
			burst()
		return
	# Never back to the start of the rhythm.
	_time = minf(_time, calm_time + warning_time + burn_time * 0.5)
	super(delta)


func _show_flame() -> void:
	super()
	_flame.position.y = -SUNK
	_flame.scale.y = (length + SUNK * 2.0) * maxf(_flame_size, 0.01)
	# It grows from the first drops on, which shows where the stream will land.
	var grown: float = 0.0
	if phase == Phase.BURNING:
		grown = 1.0
	elif phase == Phase.WARNING:
		grown = clampf((_time - calm_time) / maxf(warning_time, 0.01), 0.1, 1.0)
	_puddle.visible = grown > 0.0
	_puddle.scale = Vector3.ONE * maxf(grown, 0.01)
	_splash.emitting = _flame_size >= 1.0


func _apply_size() -> void:
	if not is_node_ready():
		return
	super()
	_flame.mesh = _create_stream()
	_splash.position = Vector3.UP * (length - 0.2)


## Down to the floor that's really there, with the puddle lying on it and the
## crack flat against the roof.
func _fit() -> void:
	var floor_hit: Dictionary = _find_rock(Vector3.UP * (length - 2.0), Vector3.UP * (length + 2.0))
	if not floor_hit.is_empty():
		length = to_local(floor_hit["position"]).y
	_puddle.position = Vector3.UP * length
	_puddle.mesh = _create_puddle()
	var roof_hit: Dictionary = _find_rock(Vector3.UP, Vector3.DOWN)
	if not roof_hit.is_empty():
		var out: Vector3 = global_basis.inverse() * (roof_hit["normal"] as Vector3)
		_nozzle.transform = Transform3D(Basis(Quaternion(Vector3.UP, out)).scaled_local(Vector3(radius, 1.0, radius)), to_local(roof_hit["position"]))


func _find_rock(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(to_global(from), to_global(to), StagePiece.STAGE_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(query)


## Follows every slope of the floor. Its middle is the origin.
func _create_puddle() -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	for ring in PUDDLE_RINGS + 1:
		var points := PackedVector3Array()
		for side in PUDDLE_SIDES:
			var angle: float = TAU * side / PUDDLE_SIDES
			var wide: float = radius * PUDDLE_SIZE * ring / PUDDLE_RINGS * (1.0 + 0.12 * sin(angle * 3.0) + 0.06 * sin(angle * 5.0 + 1.0))
			var place := Vector3(cos(angle) * wide, length, sin(angle) * wide)
			var hit: Dictionary = _find_rock(place + Vector3.DOWN * 1.5, place + Vector3.UP * 1.5)
			if not hit.is_empty():
				place = to_local((hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.05)
			place -= Vector3.UP * length
			if ring > 0:
				var before: Vector3 = rings[ring - 1][side]
				# -Y is up here.
				if hit.is_empty() or absf(place.y - before.y) > PUDDLE_SLOPE * Vector2(place.x - before.x, place.z - before.z).length() + 0.02:
					place = before
			points.append(place)
		rings.append(points)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in PUDDLE_RINGS:
		for side in PUDDLE_SIDES:
			var after: int = (side + 1) % PUDDLE_SIDES
			for point: Vector3 in [rings[ring][side], rings[ring + 1][side], rings[ring + 1][after], rings[ring][side], rings[ring + 1][after], rings[ring][after]] as Array[Vector3]:
				surface.add_vertex(point)
	return surface.commit()


## A tube of one metre by one, wider where it leaves the roof and meets the floor.
## Its UV is in metres once it's stretched to its size.
func _create_stream() -> ArrayMesh:
	var total: float = length + SUNK * 2.0
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in LENGTH_STEPS:
		for side in SIDES:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)] as Array[Vector2i]:
				var angle: float = TAU * (side + corner.x) / SIDES
				var along: float = float(step + corner.y) / LENGTH_STEPS
				var from_middle: float = minf(absf(along * 2.0 - 1.0) * total / length, 1.0)
				var wide: float = 0.8 + 0.45 * pow(from_middle, 6.0) + 0.05 * sin(angle * 3.0)
				surface.set_uv(Vector2((side + corner.x) * TAU * radius / SIDES, along * total))
				surface.add_vertex(Vector3(cos(angle) * wide, along, sin(angle) * wide))
	return surface.commit()
