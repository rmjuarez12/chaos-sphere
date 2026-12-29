@tool
class_name TripHammer
extends PlatformMotion
## The hammer above the great anvil: slowly up, a moment of rest, and down.
## Origin: middle of its face, where it strikes.

## Every time it comes down (hook for sparks and sound).
signal struck

@export_range(0.5, 20.0, 0.1, "suffix:m") var lift: float = 3.4

@export_group("Rhythm")
@export_range(0.0, 20.0, 0.05, "suffix:s") var hold_duration: float = 1.2
@export_range(0.05, 5.0, 0.05, "suffix:s") var fall_duration: float = 0.3
@export_range(0.0, 20.0, 0.05, "suffix:s") var rest_duration: float = 0.6
@export_range(0.1, 20.0, 0.05, "suffix:s") var rise_duration: float = 2.4

var _was_up: bool = true


func _ready() -> void:
	_add_box(Vector3(3.0, 2.6, 2.6), 1.5, ForgePiece.IRON)
	_add_box(Vector3(3.2, 0.5, 2.8), 0.25, ForgePiece.DARK)
	_add_box(Vector3(3.2, 0.45, 2.8), 2.3, ForgePiece.BRONZE)
	_add_box(Vector3(1.0, 6.2, 1.0), 5.8, ForgePiece.BRONZE)
	rest_transform = transform
	set_physics_process(not Engine.is_editor_hint())
	if not Engine.is_editor_hint():
		super()


func _physics_process(delta: float) -> void:
	super(delta)
	var is_up: bool = _get_share(elapsed) > 0.0
	if _was_up and not is_up:
		struck.emit()
	_was_up = is_up


func _pose_at(time: float) -> Transform3D:
	return rest_transform.translated_local(Vector3.UP * lift * _get_share(time))


## How far up it is: 0 = on the anvil, 1 = at the top.
func _get_share(time: float) -> float:
	var cycle: float = hold_duration + fall_duration + rest_duration + rise_duration
	var t: float = fposmod(time + phase_offset * cycle, cycle)
	if t < hold_duration:
		return 1.0
	t -= hold_duration
	if t < fall_duration:
		return 1.0 - pow(t / fall_duration, 2.0)
	t -= fall_duration
	if t < rest_duration:
		return 0.0
	return smoothstep(0.0, 1.0, (t - rest_duration) / rise_duration)


func _add_box(size: Vector3, height: float, material: Material) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = height
	add_child(collision)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position.y = height
	instance.set_instance_shader_parameter(&"half_size", size * 0.5)
	add_child(instance)
