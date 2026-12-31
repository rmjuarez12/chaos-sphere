class_name EscapeStory
extends Node3D
## The end of the story, between the last stage and its results: the ball flies up into
## the cracks in the sky, and out of the Chaos Ball, which breaks to pieces on a meadow.
## The characters are free. Only the Warden isn't: it's stuck in a ball of its own.
## Accept skips each scene, except for the words. See WorldData.story_path.

signal _shot_ended

## When things happen, in seconds from the start...
const HIT: float = 3.7
const OUTSIDE: float = 4.1
const CRACK: float = 5.2
const SHATTER: float = 8.0
const FLIGHT_TIME: float = 1.5
const ROLL_TIME: float = 1.5
const POP: float = 11.9
const CHEER: float = 13.0
const ESCAPE_TIME: float = 14.2
## ...between the characters, one after the other...
const LATER: float = 0.35
## ...from the first words on...
const MARBLE_TIME: float = 3.4
const MARBLE_ROLL: float = 1.7
## ...and from the second ones on.
const RUN: float = 0.5
const SIGN: float = 2.6
const FAREWELL_TIME: float = 6.8

const MARBLE_RADIUS: float = 0.36
const MARBLE_PLACE := Vector3(2.3, MARBLE_RADIUS, 3.1)
const RISE: float = 34.0
const RUN_SPEED: float = 2.1
const SOUND_CRACK: AudioStream = preload("res://assets/audio/ice_crack.wav")
const SOUND_BREAK: AudioStream = preload("res://assets/audio/ice_break.wav")
const SOUND_CHARGE: AudioStream = preload("res://assets/audio/power_charge.wav")
const SOUND_BOOM: AudioStream = preload("res://assets/audio/golem_slam.wav")
const SOUND_WIND: AudioStream = preload("res://assets/audio/power_wind.wav")
const SOUND_BOUNCE: AudioStream = preload("res://assets/audio/impact_clank.wav")
const SOUND_KNOCK: AudioStream = preload("res://assets/audio/impact_clank.wav")

@export_file("*.tscn") var next_path: String = EndingScreen.SCENE_PATH
## Where they come to rest, the chosen character first.
@export var places: Array[Vector3] = [Vector3(-0.85, 0.0, 0.4), Vector3(0.95, 0.0, 0.0), Vector3(0.0, 0.0, -1.6)]
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.16

var characters: Array[StoryCharacter] = []
var is_playing: bool = false

var _tween: Tween
var _shot: Callable
var _length: float = 0.0
var _is_skipping: bool = false
var _last_time: float = 0.0
var _warden := WardenBody.new()
var _marble := Node3D.new()

@onready var _inside: Node3D = %Inside
@onready var _outside: Node3D = %Outside
@onready var _sky_cracks: Node3D = %SkyCracks
@onready var _chaos_ball: ChaosBall = %ChaosBall
@onready var _camera: Camera3D = %Camera
@onready var _flash: ColorRect = %Flash
@onready var _the_end: Control = %TheEnd
@onready var _world: WorldEnvironment = %WorldEnvironment
@onready var _night: Environment = _world.environment
@onready var _free_words: DialogueBox = %FreeWords
@onready var _warden_words: DialogueBox = %WardenWords

@export var morning: Environment


func _ready() -> void:
	_create_characters()
	_create_marble()
	_the_end.modulate.a = 0.0
	GameMusic.play(self, GameMusic.Track.NONE)
	_show_escape(0.0)
	_play()


func skip() -> void:
	if is_playing and _tween != null:
		_tween.kill()
		_is_skipping = true
		_shot.call(_length)
		_is_skipping = false
		_shot_ended.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_playing and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		skip()


func _play() -> void:
	await _run(_show_escape, ESCAPE_TIME)
	GameMusic.play(self, GameMusic.Track.ENDING)
	await _say(_free_words)
	await _run(_show_marble, MARBLE_TIME)
	await _say(_warden_words)
	await _run(_show_farewell, FAREWELL_TIME)
	ScreenTransition.go_to(self, next_path)


## `shot` gets the time since it began.
func _run(shot: Callable, length: float) -> void:
	_shot = shot
	_length = length
	_last_time = 0.0
	is_playing = true
	_tween = create_tween()
	_tween.tween_method(shot, 0.0, length, length)
	_tween.finished.connect(_shot_ended.emit)
	await _shot_ended
	is_playing = false


func _say(words: DialogueBox) -> void:
	words.open()
	await words.closed


## The one that was played, and next to it everybody else.
func _create_characters() -> void:
	var chosen: CharacterData = CharacterCatalog.get_selected(self)
	var all: Array[CharacterData] = CharacterCatalog.get_all().filter(func(one: CharacterData) -> bool: return one.model != null)
	all.sort_custom(func(a: CharacterData, b: CharacterData) -> bool:
		return chosen != null and a.id == chosen.id and b.id != chosen.id)
	for data: CharacterData in all.slice(0, places.size()):
		var character := StoryCharacter.new()
		add_child(character)
		character.setup(data)
		characters.append(character)


## The Warden, in the last ball of all.
func _create_marble() -> void:
	_outside.add_child(_marble)
	var glass := ShaderMaterial.new()
	glass.shader = StoryCharacter.SHELL_SHADER
	glass.set_shader_parameter(&"tint", Color(0.5, 0.16, 0.85))
	glass.set_shader_parameter(&"second_color", Color(0.78, 0.6, 1.0))
	glass.set_shader_parameter(&"center_alpha", 0.3)
	# Not in front of its face.
	glass.set_shader_parameter(&"glint_size", 0.1)
	glass.set_shader_parameter(&"glint_direction", Vector3(-0.62, 0.62, 0.45))
	var ball := SphereMesh.new()
	ball.radius = MARBLE_RADIUS
	ball.height = MARBLE_RADIUS * 2.0
	ball.material = glass
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = ball
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marble.add_child(shell)
	_marble.add_child(_warden)
	_warden.has_halo = false
	_warden.set_reborn(1.0)
	_warden.sword.hide()
	_warden.trail.hide()
	_warden.scale = Vector3.ONE * MARBLE_RADIUS * 0.145
	_warden.position.y = -MARBLE_RADIUS * 0.8
	_marble.hide()


## Beats against the glass the whole time.
func _process(delta: float) -> void:
	if _marble.visible:
		_warden.take_pose(WardenPose.pounding(Time.get_ticks_msec() * 0.011), Vector2(0.0, -12.0), [], delta)


# ---- Out of the Chaos Ball

func _show_escape(time: float) -> void:
	var is_out: bool = time >= OUTSIDE
	_inside.visible = not is_out
	_outside.visible = is_out
	_world.environment = morning if is_out else _night
	# White as it breaks through, and once more, but weaker, as the ball breaks.
	var white: float = smoothstep(HIT - 0.35, HIT, time) * (1.0 - smoothstep(OUTSIDE, OUTSIDE + 0.8, time))
	white = maxf(white, 0.75 * smoothstep(SHATTER - 0.25, SHATTER, time) * (1.0 - smoothstep(SHATTER, SHATTER + 0.6, time)))
	_flash.color.a = white
	if is_out:
		_show_outside(time)
	else:
		_show_flight(time)
	_play_escape_sounds(time)
	_last_time = time


## Up between the towers, faster and faster, toward the cracks.
func _show_flight(time: float) -> void:
	var share: float = time / HIT
	var up: float = RISE * share * share
	for i: int in characters.size():
		characters[i].visible = i == 0
	var hero: StoryCharacter = characters[0]
	hero.show_in_ball(Vector3(0.0, up, 0.0), time * 1.5, 0.0, PI + 0.5 * sin(time * 1.4))
	hero.play(BallCharacter.ANIM_CELEBRATE if share < 0.5 else BallCharacter.ANIM_AIR)
	for i: int in _sky_cracks.get_child_count():
		var crack := _sky_cracks.get_child(i) as Node3D
		var jolt: float = smoothstep(0.1 + 0.13 * i, 0.16 + 0.13 * i, share)
		crack.scale = Vector3.ONE * (0.35 + 0.5 * jolt + 0.9 * share * share)
	var turn: float = lerpf(0.75, 0.15, smoothstep(0.0, 1.0, share))
	var from: Vector3 = Vector3(sin(turn), 0.0, cos(turn)) * lerpf(5.2, 6.4, share) + Vector3.UP * lerpf(up + 0.4, up - 3.4, smoothstep(0.1, 0.7, share))
	_look(from, Vector3(0.0, up + lerpf(0.6, 2.4, share), 0.0), 0.6 * share * share)


func _show_outside(time: float) -> void:
	_show_chaos_ball(time)
	for i: int in characters.size():
		_show_landing(i, time - LATER * i)
	var ball: Vector3 = _chaos_ball.position
	if time < SHATTER + 0.35:
		var share: float = (time - OUTSIDE) / (SHATTER - OUTSIDE)
		var tremble: float = 0.5 * smoothstep(CRACK, SHATTER, time) + 1.6 * smoothstep(SHATTER - 0.05, SHATTER, time)
		_look(Vector3(lerpf(9.0, 4.0, share), lerpf(2.2, 1.7, share), lerpf(13.0, 7.0, share)), ball + Vector3.UP * lerpf(-2.0, 0.0, share), tremble)
		return
	# Along with the first of them, and down to where they stand.
	var near: float = smoothstep(SHATTER + 0.35, POP - 0.4, time)
	var from := Vector3(4.0, 1.7, 7.0).lerp(_get_place_to_watch(), near)
	var at: Vector3 = (ball).lerp(characters[0].position, smoothstep(SHATTER, SHATTER + FLIGHT_TIME, time)).lerp(Vector3(0.0, 0.18, 0.0), near)
	_look(from, at, 1.6 * exp(-3.0 * (time - SHATTER)))


func _show_chaos_ball(time: float) -> void:
	if time >= SHATTER:
		_chaos_ball.show_broken(time - SHATTER)
		return
	# In jolts.
	var share: float = 0.0
	for i: int in 3:
		share += 0.34 * smoothstep(CRACK + 0.8 * i, CRACK + 0.8 * i + 0.25, time)
	_chaos_ball.show_cracks(share, smoothstep(CRACK + 1.2, SHATTER, time))


func _get_place_to_watch() -> Vector3:
	return Vector3(0.55, 0.95, 4.0)


## Thrown out, bouncing twice, rolling to its place; there the ball bursts.
func _show_landing(which: int, time: float) -> void:
	var character: StoryCharacter = characters[which]
	character.visible = time >= SHATTER
	if not character.visible:
		return
	var place: Vector3 = _get_rest(which)
	var touch: Vector3 = place + Vector3(places[which].x * 0.6, 0.0, -5.5)
	var landed: float = SHATTER + FLIGHT_TIME
	var at: Vector3 = place
	if time < landed:
		var share: float = (time - SHATTER) / FLIGHT_TIME
		at = _chaos_ball.position.lerp(touch, share) + Vector3.UP * 26.0 * share * (1.0 - share)
	elif time < landed + ROLL_TIME:
		var since: float = time - landed
		var share: float = since / ROLL_TIME
		at = touch.lerp(place, 1.0 - (1.0 - share) * (1.0 - share))
		if since < 0.55:
			at.y += 1.5 * sin(PI * since / 0.55)
		elif since < 0.9:
			at.y += 0.45 * sin(PI * (since - 0.55) / 0.35)
	var yaw: float = PI + 0.35 * signf(places[which].x)
	var rolled: float = (at.z - _chaos_ball.position.z) / StoryCharacter.RADIUS
	if time < POP:
		var dizzy: float = 1.0 - smoothstep(landed + ROLL_TIME * 0.5, landed + ROLL_TIME, time)
		character.show_in_ball(at, rolled, -rolled * 0.35 * float(dizzy > 0.0) * dizzy, yaw)
		character.play(BallCharacter.ANIM_ROLL if dizzy > 0.4 else BallCharacter.ANIM_IDLE)
		return
	# It drops out of the ball, and jumps for joy a moment later.
	var age: float = time - POP
	var drop: float = maxf(StoryCharacter.RADIUS - character.foot_height - 4.9 * age * age, 0.0)
	character.show_free(places[which] + Vector3.UP * drop, yaw, place, age)
	character.play(BallCharacter.ANIM_CELEBRATE if time > CHEER else BallCharacter.ANIM_IDLE)


## Where its ball comes to rest, and bursts.
func _get_rest(which: int) -> Vector3:
	return places[which] + Vector3.UP * StoryCharacter.RADIUS


func _play_escape_sounds(time: float) -> void:
	_sound_at(0.05, time, SOUND_WIND, 0.8)
	_sound_at(1.2, time, SOUND_CRACK, 0.8)
	_sound_at(2.4, time, SOUND_CRACK, 0.65)
	_sound_at(HIT - 0.1, time, SOUND_BREAK, 0.6)
	for i: int in 3:
		_sound_at(CRACK + 0.8 * i, time, SOUND_CRACK, 0.75 - 0.08 * i)
	_sound_at(CRACK + 1.5, time, SOUND_CHARGE, 0.8)
	_sound_at(SHATTER, time, SOUND_BREAK, 0.55)
	_sound_at(SHATTER, time, SOUND_BOOM, 0.8)
	for i: int in characters.size():
		_sound_at(SHATTER + FLIGHT_TIME + LATER * i, time, SOUND_BOUNCE, 1.0, -8.0)
		_sound_at(POP + LATER * i, time, SOUND_BREAK, 1.5, -6.0)
		if _is_passing(CHEER + LATER * i * 2.0, time) and not _is_skipping:
			characters[i].say(characters[i].data.goal_sound)


# ---- The Warden

## It rolls past them into the foreground.
func _show_marble(time: float) -> void:
	_marble.show()
	for i: int in characters.size():
		characters[i].show_free(places[i], lerp_angle(PI, _get_heading(places[i], MARBLE_PLACE), smoothstep(0.5, 1.2, time)), _get_rest(i), time + ESCAPE_TIME - POP)
		characters[i].play(BallCharacter.ANIM_IDLE)
	var share: float = 1.0 - pow(1.0 - clampf(time / MARBLE_ROLL, 0.0, 1.0), 2.0)
	var from: Vector3 = MARBLE_PLACE + Vector3(4.6, 0.0, -2.4)
	_marble.position = from.lerp(MARBLE_PLACE, share)
	(_marble.get_node(^"Shell") as Node3D).basis = Basis(Vector3(-0.46, 0.0, -0.89).normalized(), -(1.0 - share) * 14.0)
	var way: Vector3 = _get_marble_view() - MARBLE_PLACE
	_warden.basis = Basis(Vector3.UP, atan2(way.x, way.z)).scaled(Vector3.ONE * MARBLE_RADIUS * 0.145)
	var near: float = smoothstep(0.2, 2.2, time)
	_look(_get_place_to_watch().lerp(_get_marble_view(), near), Vector3(0.0, 0.18, 0.0).lerp(MARBLE_PLACE + Vector3(-0.75, -0.42, 0.0), near), 0.0)
	for i: int in 4:
		_sound_at(1.9 + 0.36 * i, time, SOUND_KNOCK, 1.9 + 0.1 * (i % 2), -16.0)
	_last_time = time


func _get_marble_view() -> Vector3:
	return MARBLE_PLACE + Vector3(-0.35, 0.36, 1.75)


## The yaw that makes a character look from one place to another.
func _get_heading(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


# ---- Into the morning

## They run off toward the sun, with the camera behind them, and the Warden stays where it is.
func _show_farewell(time: float) -> void:
	var sun := Vector3(sin(deg_to_rad(-24.0)), 0.0, -cos(deg_to_rad(24.0)))
	for i: int in characters.size():
		var since: float = maxf(time - RUN - 0.25 * i, 0.0)
		var gone: float = RUN_SPEED * maxf(since - 0.2, 0.0)
		var hop: float = 0.35 * maxf(sin(PI * minf(since / 0.4, 1.0)), 0.0)
		var yaw: float = lerp_angle(_get_heading(places[i], MARBLE_PLACE), _get_heading(Vector3.ZERO, sun), smoothstep(0.0, 0.35, since))
		characters[i].show_free(places[i] + sun * gone + Vector3.UP * hop, yaw, _get_rest(i), time + ESCAPE_TIME)
		characters[i].play(BallCharacter.ANIM_IDLE if gone <= 0.0 else (BallCharacter.ANIM_FLOAT if characters[i].data.floats else BallCharacter.ANIM_RUN), 1.3)
	var middle: Vector3 = (characters[0].position + characters[mini(1, characters.size() - 1)].position) * 0.5 * Vector3(1.0, 0.0, 1.0)
	var along: float = smoothstep(0.7, 3.4, time)
	var pan: float = smoothstep(0.3, 2.4, time)
	_look(_get_marble_view().lerp(middle - sun * 4.4 + Vector3.UP * 1.5, along),
		(MARBLE_PLACE + Vector3(-0.75, -0.42, 0.0)).lerp(middle + sun * 6.0 + Vector3.UP * 1.5, pan), 0.0)
	_the_end.modulate.a = smoothstep(SIGN, SIGN + 0.7, time)
	_the_end.pivot_offset = Vector2(_the_end.size.x * 0.5, 145.0)
	_the_end.scale = Vector2.ONE * lerpf(1.6, 2.0, smoothstep(SIGN, SIGN + 0.5, time))
	_last_time = time


# ---- Helpers

func _look(from: Vector3, at: Vector3, strength: float) -> void:
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * strength
	_camera.transform = Transform3D(Basis.IDENTITY, from).looking_at(at).translated_local(offset)


func _is_passing(moment: float, time: float) -> bool:
	return _last_time < moment and time >= moment


func _sound_at(moment: float, time: float, sound: AudioStream, pitch: float = 1.0, volume_db: float = -2.0) -> void:
	if _is_skipping or not _is_passing(moment, time):
		return
	var player := AudioStreamPlayer.new()
	player.stream = sound
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.bus = &"Sounds"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
