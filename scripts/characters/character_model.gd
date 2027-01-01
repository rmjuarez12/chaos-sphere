class_name CharacterModel
extends Node3D
## Root of a character's model, if it has a face that can change. The clips of its
## AnimationPlayer set `expression`; it blinks by itself meanwhile.

## The faces in the model's picture, in this order (see cel_face.gdshader). After them come
## the same ones with the mouth the other way, for talking.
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
## Over `expression`, while there's a dialogue. -1 = none.
var _spoken: int = -1
var _is_mouth_moved: bool = false
var _until_blink: float = 2.0


func _process(delta: float) -> void:
	_until_blink -= delta
	if _until_blink < -blink_duration:
		_until_blink = randf_range(blink_pause.x, blink_pause.y)
	var face: int = expression if _spoken < 0 else _spoken
	if _until_blink < 0.0 and face in OPEN_EYES:
		face = Face.BLINK
	if _is_mouth_moved:
		face += Face.size()
	if face != _shown:
		_shown = face
		head.set_instance_shader_parameter(&"expression", face)


## Keeps this face, whatever clip is playing.
func speak(face: Face) -> void:
	_spoken = face
	_is_mouth_moved = false


## `is_moved`: as in the middle of a syllable.
func move_mouth(is_moved: bool) -> void:
	_is_mouth_moved = is_moved


## Back to the face of the clip.
func stop_speaking() -> void:
	_spoken = -1
	_is_mouth_moved = false


## By name, e.g. "joy". Neutral if it's empty or there's none like that.
static func find_face(face_name: String) -> Face:
	return Face.get(face_name.to_upper(), Face.NEUTRAL)
