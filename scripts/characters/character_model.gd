class_name CharacterModel
extends Node3D
## Root of a character's model, if it has a face that can change. The clips of its
## AnimationPlayer set `expression`; it blinks by itself meanwhile.

## The faces in the model's picture, in this order (see cel_face.gdshader).
enum Face { NEUTRAL, BLINK, TALK, JOY, FOCUS, ANGRY, SAD, PANIC, HURT, DIZZY, SURPRISED, WINK }

## With these the eyes are open, so that it can blink.
const OPEN_EYES: Array[Face] = [Face.NEUTRAL]

@export var expression: Face = Face.NEUTRAL
## What has the face.
@export var head: GeometryInstance3D
## Seconds from one blink to the next, at least and at most.
@export var blink_pause := Vector2(2.0, 5.0)
@export_range(0.0, 1.0, 0.01, "suffix:s") var blink_duration: float = 0.12

var _shown: int = -1
var _until_blink: float = 2.0


func _process(delta: float) -> void:
	_until_blink -= delta
	if _until_blink < -blink_duration:
		_until_blink = randf_range(blink_pause.x, blink_pause.y)
	var face: Face = expression
	if _until_blink < 0.0 and expression in OPEN_EYES:
		face = Face.BLINK
	if face != _shown:
		_shown = face
		head.set_instance_shader_parameter(&"expression", face)
