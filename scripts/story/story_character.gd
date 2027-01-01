class_name StoryCharacter
extends Node3D
## One of the characters in a scene without a level: in its ball, or free of it. Whoever
## runs the scene places it. Origin: the middle of its ball. It looks toward -Z.

const SHELL_SHADER: Shader = preload("res://materials/ball_shell.gdshader")
const RADIUS: float = 0.75
## As in BallCharacter.
const MODEL_SCALE: float = 1.25

var data: CharacterData
## Between its middle and the soles of its feet.
var foot_height: float = 0.0

var _body := Node3D.new()
var _shell := MeshInstance3D.new()
var _shards := ShardBurst.new()
var _model: CharacterModel
var _animations: AnimationPlayer
var _voice := AudioStreamPlayer.new()


func setup(character: CharacterData) -> void:
	data = character
	add_child(_body)
	var model: Node3D = character.model.instantiate()
	_body.add_child(model)
	_model = model as CharacterModel
	_body.scale = Vector3.ONE * MODEL_SCALE
	_animations = CharacterData.find_animation_player(model)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var at: Transform3D = part.transform
		var above: Node = part.get_parent()
		while above != model and above is Node3D:
			at = (above as Node3D).transform * at
			above = above.get_parent()
		foot_height = maxf(foot_height, -(at * part.get_aabb()).position.y * MODEL_SCALE)
	var glass := ShaderMaterial.new()
	glass.shader = SHELL_SHADER
	glass.set_shader_parameter(&"center_alpha", 0.06)
	var ball := SphereMesh.new()
	ball.radius = RADIUS
	ball.height = RADIUS * 2.0
	ball.radial_segments = 48
	ball.rings = 24
	ball.material = glass
	_shell.mesh = ball
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shell)
	_shards.setup(RADIUS, 48, 2.6, 9.8, -RADIUS, 1.9, character.order + 2)
	add_child(_shards)
	_shards.top_level = true
	_voice.bus = &"Voices"
	_voice.volume_db = character.voice_volume_db
	add_child(_voice)


## The meshes of its model, without its ball.
func get_model_parts() -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []
	parts.assign(_body.find_children("*", "MeshInstance3D", true, false))
	return parts


## `rolled`: how far its ball has turned, in radians. `tumble`: the same for the character.
func show_in_ball(at: Vector3, rolled: float, tumble: float, yaw: float) -> void:
	position = at
	_shell.show()
	_shell.basis = Basis(Vector3.RIGHT, rolled)
	_shards.set_age(-1.0)
	_body.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tumble) * Basis.from_scale(Vector3.ONE * MODEL_SCALE)


## Out of its ball for `age` seconds. `feet`: where they are; `ball_at`: where its ball was.
func show_free(feet: Vector3, yaw: float, ball_at: Vector3, age: float) -> void:
	position = feet + Vector3.UP * foot_height
	_shell.hide()
	_shards.global_position = get_parent_node_3d().to_global(ball_at)
	_shards.set_age(age)
	_body.basis = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * MODEL_SCALE)


## Out of its ball, turned any way, e.g. in the air. `middle`: where the middle of its body is.
func show_loose(middle: Vector3, turned: Basis) -> void:
	position = middle
	_shell.hide()
	_shards.set_age(-1.0)
	_body.basis = turned * Basis.from_scale(Vector3.ONE * MODEL_SCALE)


## How big its ball is, compared with the usual size, e.g. while it closes around it.
func set_shell_size(size: float) -> void:
	_shell.scale = Vector3.ONE * size


## Goes on if it's the one playing. Models don't need to have every clip.
func play(clip: StringName, speed: float = 1.0) -> void:
	if _animations == null or not _animations.has_animation(clip):
		return
	_animations.speed_scale = speed
	if _animations.current_animation != clip:
		_animations.play(clip, 0.15)


## See CharacterModel. Models don't need to have a face that changes.
func speak(face: CharacterModel.Face) -> void:
	if _model != null:
		_model.speak(face)


func move_mouth(is_moved: bool) -> void:
	if _model != null:
		_model.move_mouth(is_moved)


func stop_speaking() -> void:
	if _model != null:
		_model.stop_speaking()


func say(sound: AudioStream) -> void:
	if sound != null:
		_voice.stream = sound
		_voice.play()
