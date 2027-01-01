extends "res://source_art/characters/chibi_clips.gd"
## Makes Pip's clips.
## Run: godot --headless --path . --script source_art/characters/pip_animations.gd
##
## Her hair reaches down to her shoulders, so that her hands stay below them.


func _initialize() -> void:
	joints["sprout"] = BODY + "/Head/Sprout"
	joints["wing_l"] = BODY + "/WingLeft"
	joints["wing_r"] = BODY + "/WingRight"
	body_at = Vector3(0.0, -0.169455, 0.0)
	var library := AnimationLibrary.new()
	var stand: Dictionary = _both({"arm": Vector3(6, 0, 34), "fore": Vector3(10, 0, -16)})
	library.add_animation(&"RESET", _clip(0.001, CharacterModel.Face.NEUTRAL, [[0.0, stand]], false))

	# Swaying on her feet; now and then her wings beat twice.
	var sway: Dictionary = _with(stand, {"up": 0.005, "arm_l": Vector3(6, 0, -40), "arm_r": Vector3(6, 0, 40)})
	library.add_animation(&"idle", _clip(2.4, CharacterModel.Face.NEUTRAL, [
		[0.0, _with(stand, {"head": Vector3(0, 3, 4), "sprout": Vector3(0, 0, -6)})],
		[0.6, _with(sway, {"sprout": Vector3(6, 0, 0)})],
		[1.2, _with(stand, {"head": Vector3(0, -3, -4), "sprout": Vector3(0, 0, 6)})],
		[1.5, _with(sway, _wings(26))],
		[1.65, _with(sway, _wings(-8))],
		[1.8, _with(sway, _wings(26))],
		[1.95, _with(sway, {"sprout": Vector3(-6, 0, 0)})],
	]))

	# Two light steps, arms out.
	var stride: Dictionary = _with(_wings(18), {"body": Vector3(-5, 6, 0), "head": Vector3(4, -4, 3), "sprout": Vector3(12, 0, 0),
		"arm_l": Vector3(-30, 0, -42), "fore_l": Vector3(20, 0, 0), "arm_r": Vector3(30, 0, 42), "fore_r": Vector3(24, 0, 0),
		"leg_l": Vector3(38, 0, 0), "foot_l": Vector3(-12, 0, 0), "leg_r": Vector3(-30, 0, 0), "foot_r": Vector3(-36, 0, 0)})
	var passing: Dictionary = _with(_wings(-6), {"up": 0.024, "body": Vector3(-5, 0, 0), "head": Vector3(4, 0, 0), "sprout": Vector3(-8, 0, 0),
		"arm_l": Vector3(0, 0, -48), "fore_l": Vector3(20, 0, 0), "arm_r": Vector3(0, 0, 48), "fore_r": Vector3(20, 0, 0),
		"leg_r": Vector3(20, 0, 0), "foot_r": Vector3(-56, 0, 0)})
	library.add_animation(&"run", _clip(0.44, CharacterModel.Face.NEUTRAL, [
		[0.0, stride], [0.11, passing], [0.22, _mirrored(stride)], [0.33, _mirrored(passing)]]))

	# Flying: arms spread back, legs trailing, wings beating four times.
	var glide: Dictionary = _with(_both({"arm": Vector3(-28, 0, 58), "fore": Vector3(-8, 0, 8)}), {"head": Vector3(10, 0, 3), "sprout": Vector3(22, 0, 4),
		"leg_l": Vector3(-26, 0, -3), "foot_l": Vector3(-26, 0, 0), "leg_r": Vector3(-10, 0, 3), "foot_r": Vector3(-44, 0, 0)})
	var keys: Array = []
	for beat: int in 8:
		var pose: Dictionary = glide if beat < 4 else _mirrored(glide)
		keys.append([beat * 0.1, _with(_with(pose, _wings(34 if beat % 2 == 0 else -14)), {"up": 0.006 if beat % 2 == 0 else 0.0})])
	library.add_animation(&"float", _clip(0.8, CharacterModel.Face.NEUTRAL, keys))

	# Wings and arms flapping, legs pedalling.
	var high: Dictionary = _with(_wings(36), {"head": Vector3(6, 0, 0), "sprout": Vector3(-12, 0, 0),
		"arm_l": Vector3(0, 0, -76), "arm_r": Vector3(0, 0, 76),
		"leg_l": Vector3(32, 0, -6), "foot_l": Vector3(-46, 0, 0), "leg_r": Vector3(-14, 0, 6), "foot_r": Vector3(-24, 0, 0)})
	var low: Dictionary = _with(_wings(-14), {"up": 0.008, "head": Vector3(6, 0, 0), "sprout": Vector3(10, 0, 0),
		"arm_l": Vector3(0, 0, -46), "arm_r": Vector3(0, 0, 46),
		"leg_l": Vector3(8, 0, -6), "foot_l": Vector3(-36, 0, 0), "leg_r": Vector3(10, 0, 6), "foot_r": Vector3(-36, 0, 0)})
	library.add_animation(&"air", _clip(0.48, CharacterModel.Face.SURPRISED, [
		[0.0, high], [0.12, low], [0.24, _mirrored(high)], [0.36, _mirrored(low)]]))

	# Head over heels: limbs everywhere.
	var flail: Dictionary = _with(_wings(30), {"head": Vector3(-6, 0, 8), "sprout": Vector3(0, 0, 24),
		"arm_l": Vector3(0, 0, -72), "arm_r": Vector3(-30, 0, 48), "fore_r": Vector3(30, 0, 0),
		"leg_l": Vector3(40, 0, -12), "foot_l": Vector3(-46, 0, 0), "leg_r": Vector3(-18, 0, 12), "foot_r": Vector3(-20, 0, 0)})
	library.add_animation(&"roll", _clip(0.36, CharacterModel.Face.DIZZY, [[0.0, flail], [0.18, _with(_mirrored(flail), _wings(-14))]]))

	# Crouch, then a hop with a twirl of the hips and beating wings.
	var crouch: Dictionary = _with(_both({"arm": Vector3(-20, 0, 40), "fore": Vector3(30, 0, 0), "leg": Vector3(30, 0, 4), "foot": Vector3(-46, 0, 0)}),
		{"up": -0.014, "body": Vector3(-7, 0, 0), "head": Vector3(6, 0, 0), "sprout": Vector3(-14, 0, 0)})
	var cheer: Dictionary = _with(_both({"arm": Vector3(0, 0, 78), "fore": Vector3(0, 0, 0), "leg": Vector3(-8, 0, 12), "foot": Vector3(-36, 0, 0)}),
		{"up": 0.045, "head": Vector3(8, 0, 0)})
	library.add_animation(&"celebrate", _clip(0.8, CharacterModel.Face.JOY, [
		[0.0, _with(crouch, _wings(-14))],
		[0.22, _with(_with(cheer, _wings(36)), {"body": Vector3(0, 14, 8), "sprout": Vector3(0, 0, 14)})],
		[0.38, _with(_with(cheer, _wings(-14)), {"up": 0.05, "arm_l": Vector3(0, 0, -52), "arm_r": Vector3(0, 0, 52)})],
		[0.54, _with(_with(cheer, _wings(36)), {"up": 0.035, "body": Vector3(0, -14, -8), "sprout": Vector3(0, 0, -14)})]]))

	# Waving at whatever might stop the fall.
	var wave: Dictionary = _with(_wings(38), {"body": Vector3(0, 0, 5), "head": Vector3(-5, 0, -6), "sprout": Vector3(0, 0, -24),
		"arm_l": Vector3(0, 0, -76), "arm_r": Vector3(20, 0, 46), "fore_r": Vector3(0, 0, 26),
		"leg_l": Vector3(44, 0, -8), "foot_l": Vector3(-54, 0, 0), "leg_r": Vector3(-22, 0, 8), "foot_r": Vector3(-28, 0, 0)})
	library.add_animation(&"panic", _clip(0.32, CharacterModel.Face.PANIC, [[0.0, wave], [0.16, _with(_mirrored(wave), _wings(-16))]]))
	_save(library, "pip")


## Both wings, `back` degrees back from where they rest.
func _wings(back: float) -> Dictionary:
	return _both({"wing": Vector3(0, -back * 0.9, 0)})
