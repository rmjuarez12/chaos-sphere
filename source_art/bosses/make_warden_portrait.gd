extends SceneTree
## Takes the Warden's portrait for its dialogues, 256 x 256.
## Run: godot --path . --script source_art/bosses/make_warden_portrait.gd

const SIZE := 256
const BACKGROUND := Color(0.137, 0.165, 0.212)


func _initialize() -> void:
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
	sun.rotation_degrees = Vector3(-30.0, 25.0, 0.0)
	view.add_child(sun)
	var body := WardenBody.new()
	view.add_child(body)
	body.sword.hide()
	body.mood = WardenBody.Mood.SMUG
	body.take_pose(WardenPose.create({lean = 0.0, hilt = Vector3(2.9, 3.3, 0.9), left_hand = Vector3(-2.9, 3.3, 0.9)}), Vector2(-4.0, 4.0))
	var middle: Vector3 = body.head.global_position + Vector3.UP * 1.45
	var camera := Camera3D.new()
	camera.fov = 17.5
	view.add_child(camera)
	camera.look_at_from_position(middle + Vector3(-5.0, -0.6, 16.5), middle)
	camera.add_child(load("res://scenes/camera/ink_outline.tscn").instantiate() as Node)
	for _frame: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	picture.save_png("res://assets/portraits/warden.png")
	quit()
