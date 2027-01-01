extends SceneTree
## Makes clips from poses of a character's joints in degrees. Each character has a script that
## extends this one.
##
## Arms and legs hang straight down without a rotation. The characters look toward -Z, so their
## left is -X: x swings a limb forward, z to their right. Their heads are wider than their arms
## are long, so that hands raised beyond about 100 degrees end up in their hair.

const BODY := "Model/Body"
const LIMBS: Dictionary[String, String] = {
	"body": BODY,
	"head": BODY + "/Head",
	"arm_l": BODY + "/ArmLeft",
	"arm_r": BODY + "/ArmRight",
	"fore_l": BODY + "/ArmLeft/ForearmLeft",
	"fore_r": BODY + "/ArmRight/ForearmRight",
	"leg_l": BODY + "/LegLeft",
	"leg_r": BODY + "/LegRight",
	"foot_l": BODY + "/LegLeft/FootLeft",
	"foot_r": BODY + "/LegRight/FootRight",
}

## Every joint that moves: name in the poses -> path in the scene.
var joints: Dictionary[String, String] = LIMBS.duplicate()
## Where the body is at rest.
var body_at := Vector3.ZERO


func _save(library: AnimationLibrary, id: String) -> void:
	print(error_string(ResourceSaver.save(library, "res://scenes/characters/%s_animations.tres" % id)))
	quit()


## The same for both sides; written for the right.
func _both(pose: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for joint: String in pose:
		var turned: Vector3 = pose[joint]
		result[joint + "_r"] = turned
		result[joint + "_l"] = turned * Vector3(1, -1, -1)
	return result


func _with(pose: Dictionary, changes: Dictionary) -> Dictionary:
	return pose.duplicate().merged(changes, true)


func _mirrored(pose: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for joint: String in pose:
		if joint == "up":
			result[joint] = pose[joint]
			continue
		var other: String = joint
		if joint.ends_with("_l"):
			other = joint.trim_suffix("_l") + "_r"
		elif joint.ends_with("_r"):
			other = joint.trim_suffix("_r") + "_l"
		result[other] = (pose[joint] as Vector3) * Vector3(1, -1, -1)
	return result


## `keys`: [time, pose]. Looping clips end as they begin.
func _clip(length: float, expression: CharacterModel.Face, keys: Array, loops: bool = true) -> Animation:
	var clip := Animation.new()
	clip.length = length
	clip.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	var all: Array = keys.duplicate()
	if loops:
		all.append([length, keys[0][1]])
	for joint: String in joints:
		var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, joints[joint])
		clip.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
		for key: Array in all:
			var turned: Vector3 = (key[1] as Dictionary).get(joint, Vector3.ZERO)
			clip.rotation_track_insert_key(track, key[0], Quaternion.from_euler(turned * (PI / 180.0)))
	var height: int = clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(height, BODY)
	clip.track_set_interpolation_type(height, Animation.INTERPOLATION_CUBIC)
	for key: Array in all:
		clip.position_track_insert_key(height, key[0], body_at + Vector3.UP * float((key[1] as Dictionary).get("up", 0.0)))
	var face: int = clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(face, ".:expression")
	clip.value_track_set_update_mode(face, Animation.UPDATE_DISCRETE)
	clip.track_insert_key(face, 0.0, expression)
	return clip
