extends SceneTree
## Headless check for the characters' models: whether they have every clip, stay inside the
## ball in all of them, and change their face if they can.
## Run: godot --headless --path . --script res://tests/test_character_models.gd

const CLIPS: Array[StringName] = [&"idle", &"run", &"air", &"roll", &"celebrate", &"panic"]
const STEPS := 12

var _failures: int = 0


func _initialize() -> void:
	await process_frame
	var ball: Ball = (load("res://scenes/ball/ball.tscn") as PackedScene).instantiate()
	var in_ball: BallCharacter = ball.get_node("Character")
	var room: float = ball.ball_radius / in_ball.model_scale
	var float_rise: float = (in_ball.float_height + in_ball.float_bob) / in_ball.model_scale
	ball.free()

	for id: String in ["bolt", "pip"]:
		var data: CharacterData = load("res://resources/characters/%s.tres" % id)
		var model: Node3D = data.model.instantiate()
		root.add_child(model)
		var animation: AnimationPlayer = CharacterData.find_animation_player(model)
		var clips: Array[StringName] = CLIPS.duplicate()
		if data.floats:
			clips.append(BallCharacter.ANIM_FLOAT)
		for clip: StringName in clips:
			if not animation.has_animation(clip):
				_check(false, "%s has the clip '%s'" % [id, clip])
				continue
			animation.play(clip)
			# Floating characters hover above the ball's middle.
			model.position.y = float_rise if clip == BallCharacter.ANIM_FLOAT else 0.0
			var furthest: float = 0.0
			for step: int in STEPS:
				animation.seek(animation.get_animation(clip).length * step / STEPS, true)
				furthest = maxf(furthest, _furthest_point(model))
			_check(furthest < room, "%s stays inside the ball in '%s' (%.3f of %.3f m)" % [id, clip, furthest, room])
		if model is CharacterModel:
			await _check_face(id, model as CharacterModel, animation)
		model.free()

	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_face(id: String, model: CharacterModel, animation: AnimationPlayer) -> void:
	for pair: Array in [[&"celebrate", CharacterModel.Face.JOY], [&"panic", CharacterModel.Face.PANIC],
			[&"idle", CharacterModel.Face.NEUTRAL]]:
		animation.play(pair[0])
		animation.seek(0.0, true)
		await process_frame
		_check(model.expression == pair[1], "%s's face fits '%s'" % [id, pair[0]])
	var blinked: bool = false
	for _step: int in 120:
		model._process(0.05)
		if model.head.get_instance_shader_parameter(&"expression") == CharacterModel.Face.BLINK:
			blinked = true
	_check(blinked, "%s blinks" % id)


func _furthest_point(model: Node3D) -> float:
	var furthest: float = 0.0
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface: int in part.mesh.get_surface_count():
			for point: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				furthest = maxf(furthest, (part.global_transform * point).length())
	return furthest


func _check(condition: bool, label: String) -> void:
	print("%s: %s" % ["ok  " if condition else "FAIL", label])
	if not condition:
		_failures += 1
