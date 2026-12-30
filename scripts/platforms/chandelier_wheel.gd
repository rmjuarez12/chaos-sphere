@tool
class_name ChandelierWheel
extends PlatformMotion
## Giant wheel of chandeliers that hangs in the middle of a tower. It turns to the left
## by one arm at a time and rests in between, so that there is always one in front of
## every ledge around it. Their rims are open toward the outside.
## Origin: its middle, at the height of the floors. The first arm points toward -Z.

@export_range(2, 12, 1) var arms: int = 6:
	set(value):
		arms = value
		_rebuild()
## From the middle of the wheel to the middle of each floor.
@export_range(3.0, 60.0, 0.1, "suffix:m") var arm_length: float = 15.0:
	set(value):
		arm_length = value
		_rebuild()
@export_range(1.0, 12.0, 0.1, "suffix:m") var radius: float = 3.6:
	set(value):
		radius = value
		_rebuild()
@export_range(1.0, 80.0, 0.5, "suffix:m") var chain_above: float = 30.0:
	set(value):
		chain_above = value
		_rebuild()

@export_group("Rhythm")
@export_range(0.5, 30.0, 0.1, "suffix:s") var turn_time: float = 4.6
@export_range(0.1, 30.0, 0.1, "suffix:s") var rest_time: float = 2.2

@export_group("Sound")
@export var turn_sound: AudioStream = preload("res://assets/audio/rock_sink.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = -10.0

var _generated_nodes: Array[Node] = []
var _player: AudioStreamPlayer3D
var _was_resting: bool = true


func _ready() -> void:
	collision_layer = StagePiece.STAGE_LAYER
	collision_mask = 0
	rest_transform = transform
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	super()
	add_to_group(&"camera_ignore")
	_player = AudioStreamPlayer3D.new()
	_player.stream = turn_sound
	_player.volume_db = volume_db
	_player.unit_size = 14.0
	_player.bus = &"Sounds"
	add_child(_player)


func is_resting() -> bool:
	return get_rest_left() > 0.0


## 0 while it turns.
func get_rest_left() -> float:
	return maxf(rest_time - fposmod(elapsed, turn_time + rest_time), 0.0)


## Middle of a floor right now, in global space.
func get_floor(arm: int) -> Vector3:
	return global_transform * (Basis(Vector3.UP, TAU * arm / arms) * Vector3.FORWARD * arm_length)


func _physics_process(delta: float) -> void:
	super(delta)
	if _was_resting and not is_resting() and turn_sound != null:
		_player.play()
	_was_resting = is_resting()


func _pose_at(time: float) -> Transform3D:
	var cycle: float = turn_time + rest_time
	var share: float = clampf((fposmod(time, cycle) - rest_time) / turn_time, 0.0, 1.0)
	var turns: float = floorf(time / cycle) + smoothstep(0.0, 1.0, share)
	return rest_transform * Transform3D(Basis(Vector3.UP, TAU * fposmod(turns, arms) / arms), Vector3.ZERO)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for node: Node in _generated_nodes:
		remove_child(node)
		node.queue_free()
	_generated_nodes.clear()
	var hub: float = 7.0
	for i: int in arms:
		var angle: float = TAU * i / arms
		var turn := Basis(Vector3.UP, angle)
		ChandelierLook.add_plate(self, _generated_nodes, turn * Vector3.FORWARD * arm_length, radius, [angle] as Array[float], deg_to_rad(48.0), hub)
		# The beam it hangs from.
		var beam := BoxMesh.new()
		beam.size = Vector3(0.7, 0.9, arm_length + 0.6)
		beam.material = Chandelier.GOLD if i % 2 == 0 else Chandelier.IRON
		var shape := BoxShape3D.new()
		shape.size = beam.size
		ChandelierLook._add(self, _generated_nodes, shape, beam, Transform3D(turn, turn * Vector3(0.0, hub + 0.3 + 0.03 * (i % 3), -arm_length * 0.5)))
	for part: Vector4 in [Vector4(1.8, 2.6, hub - 1.0, hub + 1.8), Vector4(0.2, 1.8, hub - 4.0, hub - 0.9), Vector4(2.6, 0.6, hub + 1.7, hub + 4.0)]:
		var drum := CylinderMesh.new()
		drum.bottom_radius = part.x
		drum.top_radius = part.y
		drum.height = part.w - part.z
		drum.radial_segments = 12
		drum.material = Chandelier.IRON if part.x == 1.8 else Chandelier.GOLD
		ChandelierLook._add(self, _generated_nodes, MeshBuilder.create_convex_shape(drum), drum, Transform3D(Basis.IDENTITY, Vector3.UP * (part.z + part.w) * 0.5))
	var chain := ForgeChain.new()
	chain.name = "Chain"
	chain.link = 2.2
	chain.length = chain_above
	chain.position = Vector3.UP * (hub + 3.0 + chain_above)
	add_child(chain)
	_generated_nodes.append(chain)
