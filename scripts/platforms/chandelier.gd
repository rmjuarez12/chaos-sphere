@tool
class_name Chandelier
extends PlatformMotion
## Huge chandelier that swings on its chain, with a floor to ride on. It swings along
## local Z like a real pendulum: on it, down is always toward its floor, so whoever keeps
## still stays where they are. At both ends of its way it stops for a moment, with the
## edge of its floor level with the origin: that's where ledges go (see get_reach()).
## There is a low rim around it, open where the ledges are. Turned by 90° it sweeps
## across a path instead.
## Origin: at the height of the ledges, below where it hangs.

const FLOOR: Material = preload("res://materials/stages/floor_fortress_01.tres")
const GOLD: Material = preload("res://materials/stages/fortress_gold.tres")
const IRON: Material = preload("res://materials/stages/fortress_iron.tres")
const GLOW: Material = preload("res://materials/stages/fortress_glow.tres")
const GRAVITY: float = 24.0
const THICKNESS: float = 0.5
const SIDES: int = 24
## Where the chains from the rim meet, above the floor.
const KNOT: float = 5.5

@export_range(1.0, 12.0, 0.1, "suffix:m") var radius: float = 3.0:
	set(value):
		radius = value
		_rebuild()
## From where it hangs to its floor.
@export_range(6.0, 80.0, 0.5, "suffix:m") var rope: float = 20.0:
	set(value):
		rope = value
		_rebuild()
@export_range(0.0, 45.0, 0.5, "suffix:°") var swing_degrees: float = 18.0:
	set(value):
		swing_degrees = value
		_rebuild()
## Half of each of the two openings in the rim.
@export_range(0.0, 90.0, 1.0, "suffix:°") var opening_degrees: float = 42.0:
	set(value):
		opening_degrees = value
		_rebuild()
## How far it goes down below its floor.
@export_range(0.1, 6.0, 0.1, "suffix:m") var bowl_depth: float = 1.0:
	set(value):
		bowl_depth = value
		_rebuild()
## Seen above where it hangs.
@export_range(0.0, 80.0, 0.5, "suffix:m") var chain_above: float = 12.0:
	set(value):
		chain_above = value
		_rebuild()
@export var swing_sound: AudioStream = preload("res://assets/audio/log_swing.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = -14.0

var _generated_nodes: Array[Node] = []
var _player: AudioStreamPlayer3D
var _last_share: float = 0.0


func _ready() -> void:
	collision_layer = StagePiece.STAGE_LAYER
	collision_mask = 0
	rest_transform = transform
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	super()
	transform = _pose_at(0.0)
	add_to_group(&"camera_ignore")
	_player = AudioStreamPlayer3D.new()
	_player.stream = swing_sound
	_player.volume_db = volume_db
	_player.unit_size = 8.0
	_player.bus = &"Sounds"
	add_child(_player)


## Time there and back.
func get_period() -> float:
	return TAU * sqrt(rope / GRAVITY)


## Where in its swing it is, now or in a while: 1 = at the far end (-Z), -1 = at the near one.
func get_share(seconds_ahead: float = 0.0) -> float:
	return -cos(TAU * ((elapsed + seconds_ahead) / get_period() + phase_offset))


## From the origin to the edge of its floor at either end of the swing.
func get_reach() -> float:
	var angle: float = deg_to_rad(swing_degrees)
	return rope * sin(angle) + radius * cos(angle)


## Where it hangs, above the origin.
func get_hang_height() -> float:
	var angle: float = deg_to_rad(swing_degrees)
	return rope * cos(angle) - radius * sin(angle)


func _physics_process(delta: float) -> void:
	super(delta)
	var share: float = get_share()
	if swing_sound != null and signf(share) != signf(_last_share):
		_player.pitch_scale = randf_range(0.75, 0.85)
		_player.play()
	_last_share = share


func _pose_at(time: float) -> Transform3D:
	var angle: float = deg_to_rad(swing_degrees) * -cos(TAU * (time / get_period() + phase_offset))
	# Toward -Z when it's positive.
	var turn := Basis(Vector3.RIGHT, angle)
	return rest_transform * Transform3D(turn, Vector3.UP * get_hang_height() + turn * Vector3.DOWN * rope)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for node: Node in _generated_nodes:
		remove_child(node)
		node.queue_free()
	_generated_nodes.clear()
	ChandelierLook.add_plate(self, _generated_nodes, Vector3.ZERO, radius, [0.0, PI] as Array[float], deg_to_rad(opening_degrees), KNOT, bowl_depth)
	var chain := ForgeChain.new()
	chain.name = "Chain"
	chain.length = rope - KNOT + 0.6
	chain.link = 1.0
	chain.position = Vector3.UP * rope
	add_child(chain)
	_generated_nodes.append(chain)
	if chain_above > 0.0 and not Engine.is_editor_hint():
		var above := ForgeChain.new()
		above.name = "ChainAbove"
		above.length = chain_above
		above.link = 1.0
		above.top_level = true
		add_child(above)
		above.global_transform = Transform3D(Basis.IDENTITY, (get_parent() as Node3D).global_transform * rest_transform * (Vector3.UP * (get_hang_height() + chain_above - 0.7)))
		_generated_nodes.append(above)
