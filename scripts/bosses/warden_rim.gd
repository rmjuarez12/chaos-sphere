class_name WardenRim
extends Node
## The railing around the Warden's hall: it breaks away when the Warden smashes its sword
## into the floor for the third phase, and is back when the stage starts over. Put it after
## the rails, with the same parent: their posts have to go with them.

const FLIGHT_TIME: float = 1.6

@export var warden: Warden
## Only those that break. The ones beside the gates stay.
@export var rails: Array[Node3D] = []
## Swap for any AudioStream, or clear it for none.
@export var break_sound: AudioStream = preload("res://assets/audio/tile_crumble.wav")

var is_broken: bool = false

var _places: Array[Transform3D] = []
var _flight: float = FLIGHT_TIME


func _ready() -> void:
	# Also during the scene, while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	RailPosts.add_to(get_parent(), true)
	for rail: Node3D in rails:
		_places.append(rail.transform)
	set_physics_process(false)
	if warden != null:
		warden.hall_opened.connect(_on_hall_opened)


func _on_hall_opened(is_open: bool) -> void:
	if is_open == is_broken:
		return
	is_broken = is_open
	_flight = 0.0
	for i: int in rails.size():
		rails[i].transform = _places[i]
		rails[i].visible = true
		rails[i].process_mode = Node.PROCESS_MODE_DISABLED if is_open else Node.PROCESS_MODE_INHERIT
		rails[i].reset_physics_interpolation()
	set_physics_process(is_open)
	if is_open and break_sound != null:
		var player := AudioStreamPlayer.new()
		player.stream = break_sound
		player.bus = &"Sounds"
		add_child(player)
		player.finished.connect(player.queue_free)
		player.play()


## Out and down, one after the other.
func _physics_process(delta: float) -> void:
	_flight += delta
	for i: int in rails.size():
		var time: float = maxf(_flight - 0.012 * (i * 7 % rails.size()), 0.0)
		var middle: Vector3 = _places[i] * Vector3(0.0, 0.0, -1.3)
		var out: Vector3 = ((middle - warden.position) * Vector3(1.0, 0.0, 1.0)).normalized()
		var turn := Basis(out.cross(Vector3.UP).normalized(), -(2.0 + i % 3) * time)
		var from := Transform3D(_places[i].basis, _places[i].origin - middle)
		rails[i].transform = Transform3D(turn, middle + out * (3.0 + i % 4) * time + Vector3.UP * (4.0 * time - 14.0 * time * time)) * from
	if _flight > FLIGHT_TIME:
		set_physics_process(false)
		for rail: Node3D in rails:
			rail.hide()
