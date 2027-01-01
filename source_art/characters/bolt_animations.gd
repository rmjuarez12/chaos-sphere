extends SceneTree
## Makes Bolt's clips, from poses of his joints in degrees.
## Run: godot --headless --path . --script source_art/characters/bolt_animations.gd
##
## Arms and legs hang straight down without a rotation. He looks toward -Z, so his left is
## -X: x swings a limb forward, z to his right. His head is wider than his arms are long, so
## that hands raised beyond about 100 degrees end up in his hair.

const TARGET := "res://scenes/characters/bolt_animations.tres"
const BODY := "Model/Body"
const BODY_AT := Vector3(0.0, -0.18198, 0.0)
const JOINTS: Dictionary[String, String] = {
	"body": BODY,
	"head": BODY + "/Head",
	"antenna": BODY + "/Head/Antenna",
	"arm_l": BODY + "/ArmLeft",
	"arm_r": BODY + "/ArmRight",
	"fore_l": BODY + "/ArmLeft/ForearmLeft",
	"fore_r": BODY + "/ArmRight/ForearmRight",
	"leg_l": BODY + "/LegLeft",
	"leg_r": BODY + "/LegRight",
	"foot_l": BODY + "/LegLeft/FootLeft",
	"foot_r": BODY + "/LegRight/FootRight",
}


func _initialize() -> void:
	var library := AnimationLibrary.new()
	var stand: Dictionary = _both({"arm": Vector3(4, 0, 24), "fore": Vector3(14, 0, -6)})
	library.add_animation(&"RESET", _clip(0.001, CharacterModel.Face.NEUTRAL, [[0.0, stand]], false))

	# Breathing, looking around a little.
	library.add_animation(&"idle", _clip(2.4, CharacterModel.Face.NEUTRAL, [
		[0.0, _with(stand, {"head": Vector3(0, -3, 2)})],
		[0.6, _with(stand, {"up": 0.006, "arm_l": Vector3(4, 0, -28), "arm_r": Vector3(4, 0, 28), "antenna": Vector3(0, 0, 4)})],
		[1.2, _with(stand, {"head": Vector3(0, 3, -2)})],
		[1.8, _with(stand, {"up": 0.006, "arm_l": Vector3(4, 0, -28), "arm_r": Vector3(4, 0, 28), "antenna": Vector3(0, 0, -4)})],
	]))

	# Two steps.
	var stride: Dictionary = {"body": Vector3(-8, 7, 0), "head": Vector3(6, -5, 0), "antenna": Vector3(14, 0, 0),
		"arm_l": Vector3(-50, 0, -16), "fore_l": Vector3(60, 0, 0), "arm_r": Vector3(40, 0, 18), "fore_r": Vector3(52, 0, 0),
		"leg_l": Vector3(46, 0, 0), "foot_l": Vector3(-14, 0, 0), "leg_r": Vector3(-36, 0, 0), "foot_r": Vector3(-40, 0, 0)}
	var passing: Dictionary = {"up": 0.022, "body": Vector3(-8, 0, 0), "head": Vector3(6, 0, 0), "antenna": Vector3(-6, 0, 0),
		"arm_l": Vector3(-6, 0, -22), "fore_l": Vector3(56, 0, 0), "arm_r": Vector3(-6, 0, 22), "fore_r": Vector3(56, 0, 0),
		"leg_l": Vector3(0, 0, 0), "foot_l": Vector3(0, 0, 0), "leg_r": Vector3(24, 0, 0), "foot_r": Vector3(-70, 0, 0)}
	library.add_animation(&"run", _clip(0.4, CharacterModel.Face.NEUTRAL, [
		[0.0, stride], [0.1, passing], [0.2, _mirrored(stride)], [0.3, _mirrored(passing)]]))

	# Arms wide, flapping and pedalling a little.
	var high: Dictionary = {"head": Vector3(6, 0, 0), "antenna": Vector3(-10, 0, 0),
		"arm_l": Vector3(0, 0, -98), "fore_l": Vector3(0, 0, 0), "arm_r": Vector3(0, 0, 72), "fore_r": Vector3(0, 0, 16),
		"leg_l": Vector3(34, 0, -8), "foot_l": Vector3(-50, 0, 0), "leg_r": Vector3(-16, 0, 8), "foot_r": Vector3(-24, 0, 0)}
	library.add_animation(&"air", _clip(0.6, CharacterModel.Face.SURPRISED, [[0.0, high], [0.3, _mirrored(high)]]))

	# Head over heels: limbs everywhere.
	var flail: Dictionary = {"head": Vector3(-8, 0, 10), "antenna": Vector3(0, 0, 18),
		"arm_l": Vector3(0, 0, -84), "fore_l": Vector3(0, 0, 14), "arm_r": Vector3(-30, 0, 62), "fore_r": Vector3(30, 0, 0),
		"leg_l": Vector3(44, 0, -14), "foot_l": Vector3(-50, 0, 0), "leg_r": Vector3(-20, 0, 14), "foot_r": Vector3(-20, 0, 0)}
	library.add_animation(&"roll", _clip(0.36, CharacterModel.Face.DIZZY, [[0.0, flail], [0.18, _mirrored(flail)]]))

	# Crouch, hop, and a cheer at the top.
	var crouch: Dictionary = _with(_both({"arm": Vector3(-24, 0, 34), "fore": Vector3(40, 0, 0), "leg": Vector3(34, 0, 4), "foot": Vector3(-52, 0, 0)}),
		{"up": -0.018, "body": Vector3(-8, 0, 0), "head": Vector3(6, 0, 0)})
	var cheer: Dictionary = _with(_both({"arm": Vector3(0, 0, 98), "fore": Vector3(0, 0, 0), "leg": Vector3(-10, 0, 16), "foot": Vector3(-34, 0, 0)}),
		{"up": 0.045, "head": Vector3(8, 0, 0), "antenna": Vector3(0, 0, 14)})
	library.add_animation(&"celebrate", _clip(0.8, CharacterModel.Face.JOY, [
		[0.0, crouch], [0.24, _with(cheer, {"body": Vector3(0, 0, 8)})],
		[0.38, _with(cheer, {"up": 0.05, "arm_l": Vector3(0, 0, -62), "arm_r": Vector3(0, 0, 62), "fore_l": Vector3(0, 0, -34), "fore_r": Vector3(0, 0, 34)})],
		[0.52, _with(cheer, {"up": 0.035, "body": Vector3(0, 0, -8)})]]))

	# Waving at whatever might stop the fall.
	var wave: Dictionary = {"body": Vector3(0, 0, 5), "head": Vector3(-6, 0, -8), "antenna": Vector3(0, 0, -20),
		"arm_l": Vector3(0, 0, -98), "fore_l": Vector3(0, 0, 0), "arm_r": Vector3(20, 0, 52), "fore_r": Vector3(0, 0, 40),
		"leg_l": Vector3(50, 0, -10), "foot_l": Vector3(-60, 0, 0), "leg_r": Vector3(-26, 0, 10), "foot_r": Vector3(-30, 0, 0)}
	library.add_animation(&"panic", _clip(0.32, CharacterModel.Face.PANIC, [[0.0, wave], [0.16, _mirrored(wave)]]))

	print(error_string(ResourceSaver.save(library, TARGET)))
	quit()


## The same for both sides; written for his right.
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
	for joint: String in JOINTS:
		var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, JOINTS[joint])
		clip.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
		for key: Array in all:
			var turned: Vector3 = (key[1] as Dictionary).get(joint, Vector3.ZERO)
			clip.rotation_track_insert_key(track, key[0], Quaternion.from_euler(turned * (PI / 180.0)))
	var height: int = clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(height, BODY)
	clip.track_set_interpolation_type(height, Animation.INTERPOLATION_CUBIC)
	for key: Array in all:
		clip.position_track_insert_key(height, key[0], BODY_AT + Vector3.UP * float((key[1] as Dictionary).get("up", 0.0)))
	var face: int = clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(face, ".:expression")
	clip.value_track_set_update_mode(face, Animation.UPDATE_DISCRETE)
	clip.track_insert_key(face, 0.0, expression)
	return clip
