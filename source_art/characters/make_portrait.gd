extends SceneTree
## Takes a character's portrait, 256 x 256, and one picture with all of its expressions for the
## dialogues (see CharacterData.expressions). Also two cut-outs, at rest and happy, for the
## character select (see CharacterBadge).
## Run: godot --path . --script source_art/characters/make_portrait.gd -- bolt

const SIZE := 256
const BACKGROUND := Color(0.137, 0.165, 0.212)
const ACROSS: int = 4
## How the head turns with each face, in degrees.
const HEAD: Dictionary[CharacterModel.Face, Vector3] = {
	CharacterModel.Face.JOY: Vector3(5, 0, 7),
	CharacterModel.Face.FOCUS: Vector3(-2, 0, 0),
	CharacterModel.Face.ANGRY: Vector3(-2, 0, -4),
	CharacterModel.Face.SAD: Vector3(-2, 0, 7),
	CharacterModel.Face.PANIC: Vector3(3, 0, -6),
	CharacterModel.Face.HURT: Vector3(0, 0, -8),
	CharacterModel.Face.DIZZY: Vector3(0, 0, 10),
	CharacterModel.Face.SURPRISED: Vector3(6, 0, 0),
	CharacterModel.Face.WINK: Vector3(0, 0, -8),
}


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
	camera.fov = 17.5
	view.add_child(camera)
	camera.look_at_from_position(middle + Vector3(-0.5, 0.05, -1.75), middle)
	camera.add_child(load("res://scenes/camera/ink_outline.tscn").instantiate() as Node)
	model.set_process(false)
	var faces: int = CharacterModel.Face.size()
	var sheet := Image.create(SIZE * ACROSS, SIZE * ceili(faces * 2.0 / ACROSS), false, Image.FORMAT_RGB8)
	var rest: Quaternion = model.head.quaternion
	for cell: int in faces * 2:
		model.head.set_instance_shader_parameter(&"expression", cell)
		var turned: Vector3 = HEAD.get(cell % faces, Vector3.ZERO)
		model.head.quaternion = rest * Quaternion.from_euler(turned * (PI / 180.0))
		for _frame: int in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var picture: Image = view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(0, 0, SIZE, SIZE), Vector2i(cell % ACROSS, floori(cell / float(ACROSS))) * SIZE)
		if cell == 0:
			picture.save_png("res://assets/characters/%s_portrait.png" % id)
	sheet.save_png("res://assets/characters/%s/%s_portraits.png" % [id, id])
	for face: CharacterModel.Face in [CharacterModel.Face.NEUTRAL, CharacterModel.Face.JOY]:
		model.head.set_instance_shader_parameter(&"expression", face)
		var turned: Vector3 = HEAD.get(face, Vector3.ZERO)
		model.head.quaternion = rest * Quaternion.from_euler(turned * (PI / 180.0))
		var cut_out: Image = await _cut_out(view, world.environment)
		cut_out.save_png("res://assets/characters/%s/%s_badge%s.png" % [id, id, "_happy" if face == CharacterModel.Face.JOY else ""])
	quit()


## What changes with the background is see-through.
func _cut_out(view: SubViewport, environment: Environment) -> Image:
	var shots: Array[Image] = []
	for background: Color in [Color.BLACK, Color.WHITE]:
		environment.background_color = background
		for _frame: int in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		shots.append(view.get_texture().get_image())
	var result := Image.create(shots[0].get_width(), shots[0].get_height(), false, Image.FORMAT_RGBA8)
	for y: int in result.get_height():
		for x: int in result.get_width():
			var on_black: Color = shots[0].get_pixel(x, y)
			var alpha: float = clampf(1.0 - (shots[1].get_pixel(x, y).g - on_black.g), 0.0, 1.0)
			if alpha > 0.01:
				result.set_pixel(x, y, Color(on_black.r / alpha, on_black.g / alpha, on_black.b / alpha, alpha))
	result.fix_alpha_edges()
	result.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return result
