extends SceneTree
## Takes a character's portrait, 256 x 256.
## Run: godot --path . --script source_art/characters/make_portrait.gd -- bolt

const SIZE := 256
const BACKGROUND := Color(0.137, 0.165, 0.212)


func _initialize() -> void:
	var id: String = OS.get_cmdline_user_args()[0]
	await process_frame
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE) * 2
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = BACKGROUND
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.78, 0.95)
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30.0, 205.0, 0.0)
	view.add_child(sun)
	var model: CharacterModel = load("res://scenes/characters/%s.tscn" % id).instantiate()
	view.add_child(model)
	var animation: AnimationPlayer = CharacterData.find_animation_player(model)
	animation.play(&"idle")
	animation.seek(0.0, true)
	animation.pause()
	var middle: Vector3 = model.head.global_position + Vector3.UP * 0.17
	var camera := Camera3D.new()
	camera.fov = 20.0
	view.add_child(camera)
	camera.look_at_from_position(middle + Vector3(-0.5, 0.05, -1.75), middle)
	camera.add_child(load("res://scenes/camera/ink_outline.tscn").instantiate() as Node)
	for _frame: int in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	picture.save_png("res://assets/characters/%s_portrait.png" % id)
	quit()
