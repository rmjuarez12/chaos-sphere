class_name Snowfall
extends CPUParticles3D
## Snow falling around the camera, wherever it goes, or anything else in the
## air, like embers rising. Only for looks.

## Middle of it, in front of the camera.
@export_range(0.0, 50.0, 0.5, "suffix:m") var distance_ahead: float = 10.0
@export_range(0.0, 30.0, 0.5, "suffix:m") var height: float = 8.0


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var ahead: Vector3 = (-camera.global_basis.z * Vector3(1.0, 0.0, 1.0)).normalized()
	global_position = camera.global_position + ahead * distance_ahead + Vector3.UP * height
