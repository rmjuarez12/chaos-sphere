class_name TitleBackdrop
extends Node3D
## A real stage under its own sky behind the title, with the camera slowly going
## around it.

@export_file("*.tscn") var stage_path: String = "res://scenes/levels/stage_01.tscn"

@export_group("Camera")
@export_range(-90.0, 90.0, 0.5, "suffix:°/s") var orbit_speed: float = 4.0
@export_range(-180.0, 180.0, 1.0, "suffix:°") var start_angle: float = 35.0
## How steeply it looks down on the stage.
@export_range(0.0, 85.0, 1.0, "suffix:°") var view_angle: float = 16.0
## Distance to the stage, compared with its size.
@export_range(0.2, 3.0, 0.05) var view_distance: float = 0.6

var _center: Vector3
var _distance: float = 1.0
var _angle: float = 0.0

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	_angle = deg_to_rad(start_angle)
	var stage: Node3D = StageBackdrop.create(load(stage_path))
	add_child(stage)
	var bounds: AABB = StageBackdrop.get_bounds(stage)
	_center = bounds.get_center()
	_distance = bounds.size.length() * view_distance
	StageBackdrop.surround(stage, _center, _distance)
	_place_camera()


func _process(delta: float) -> void:
	_angle = wrapf(_angle + deg_to_rad(orbit_speed) * delta, -PI, PI)
	_place_camera()


func _place_camera() -> void:
	var pitch: float = deg_to_rad(view_angle)
	var direction := Vector3(sin(_angle) * cos(pitch), sin(pitch), cos(_angle) * cos(pitch))
	_camera.look_at_from_position(_center + direction * _distance, _center)
