extends "res://source_art/characters/chibi_clips.gd"
## Makes Bolt's clips.
## Run: godot --headless --path . --script source_art/characters/bolt_animations.gd


func _initialize() -> void:
	joints["antenna"] = BODY + "/Head/Antenna"
	body_at = Vector3(0.0, -0.18198, 0.0)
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
	_save(library, "bolt")
