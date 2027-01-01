class_name CaptureStory
extends StoryScene
## The beginning of the story, before the first stage: on a meadow, the characters find a
## small ball of glass with a fortress in it. It opens its eyes, grows, and draws them in.
## It's the meadow and the Chaos Ball of EscapeStory. Accept skips a shot,
## except for the words; cancel skips everything. See WorldData.prologue_path.

## When things happen, in seconds from the start.
const ARRIVE: float = 3.3
const FACES: float = 4.1
## The words come up in between: about what they found...
const WONDER: float = 5.5
const BEHIND: float = 5.9
const EYES: float = 6.5
## ...and once it has seen them.
const VOICE: float = 7.25
const LIFT: float = 7.3
const FULL: float = 9.4
const PULL: float = 9.4
const LIFT_OFF: float = 10.8
const FLIGHT_TIME: float = 1.7
const DIVE: float = 12.2
const TUNNEL: float = 13.2
const SNAP: float = 14.3
const END: float = 15.8
## Between the characters, one after the other.
const LATER: float = 0.45

## Where the ball lies, how small it is, and where it goes: in front of the sun.
const FOUND_AT := Vector3(0.05, 0.0, -1.3)
const FOUND_SIZE: float = 0.045
const LOOMS_AT := Vector3(-10.5, 11.0, -27.0)
## Where they come from.
const START := Vector3(9.4, 0.0, -2.6)

## What the sky's colors turn into.
const DARK_SKY: Dictionary[StringName, Color] = {
	&"top_color": Color(0.05, 0.02, 0.14),
	&"horizon_color": Color(0.36, 0.12, 0.5),
	&"cloud_color": Color(0.32, 0.16, 0.5),
	&"cloud_shade": Color(0.17, 0.07, 0.32),
	&"sea_far_color": Color(0.36, 0.12, 0.5),
	&"sea_near_color": Color(0.08, 0.04, 0.2),
	&"fog_color": Color(0.36, 0.12, 0.5),
	&"disc_color": Color(0.9, 0.6, 1.0),
	&"halo_color": Color(0.7, 0.3, 0.95),
}
const DARK_AMBIENT := Color(0.72, 0.62, 0.95)
const DARK_SUN := Color(0.86, 0.74, 1.0)

const SOUND_WIND: AudioStream = preload("res://assets/audio/wind_gust.wav")
const SOUND_GLINT: AudioStream = preload("res://assets/audio/shard_chime.wav")
const SOUND_HOP: AudioStream = preload("res://assets/audio/mushroom_bounce.wav")
const SOUND_CHARGE: AudioStream = preload("res://assets/audio/power_charge.wav")
const SOUND_ROAR: AudioStream = preload("res://assets/audio/golem_roar.wav")
const SOUND_RUMBLE: AudioStream = preload("res://assets/audio/avalanche.wav")
const SOUND_DRAFT: AudioStream = preload("res://assets/audio/updraft.wav")
const SOUND_RUSH: AudioStream = preload("res://assets/audio/power_wind.wav")
const SOUND_SNAP: AudioStream = preload("res://assets/audio/impact_clank.wav")

@export_file("*.tscn") var next_path: String = "res://scenes/levels/stage_01.tscn"
## Where they stand next to the ball, the chosen character first.
@export var places: Array[Vector3] = [Vector3(-0.9, 0.0, 0.1), Vector3(1.0, 0.0, 0.2)]
@export var tunnel_sky: Environment

var _is_leaving: bool = false
var _sky_colors: Dictionary[StringName, Color] = {}
var _sky: ShaderMaterial
var _grass: ShaderMaterial
var _tunnel_material: ShaderMaterial

@onready var _finding_words: DialogueBox = %FindingWords
@onready var _voice_words: DialogueBox = %VoiceWords
@onready var _skip_hint: Control = %SkipHint
@onready var _outside: Node3D = %Outside
@onready var _meadow: Node3D = %Meadow
@onready var _chaos_ball: ChaosBall = %ChaosBall
@onready var _leaves: LeafStorm = %LeafStorm
@onready var _tunnel: MeshInstance3D = %Tunnel
@onready var _sun: DirectionalLight3D = %Sun
@onready var _world: WorldEnvironment = %WorldEnvironment
## Its own copies of what changes color: the ending uses the same ones.
@onready var _day: Environment = _world.environment.duplicate(true)
@onready var _day_ambient: Color = _day.ambient_light_color
@onready var _day_sun: Color = _sun.light_color


func _ready() -> void:
	_create_characters(places.size())
	_copy_colors()
	_tunnel_material = _tunnel.mesh.surface_get_material(0)
	GameMusic.play(self, GameMusic.Track.NONE)
	_show_capture(0.0)
	_play()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		MenuSounds.cancel(self)
		leave()
	else:
		super(event)


## On to the stage, whatever is still to come.
func leave() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	if _tween != null:
		_tween.kill()
	is_playing = false
	_skip_hint.hide()
	ScreenTransition.go_to(self, next_path)


## The last shot needs no last look: it would only be a white flash.
func skip() -> void:
	if is_playing and _length == END:
		leave()
	else:
		super()


func _play() -> void:
	await _run(_show_capture, WONDER)
	await _say(_finding_words)
	await _run(_show_capture, VOICE, WONDER)
	await _say(_voice_words)
	await _run(_show_capture, END, VOICE)
	leave()


func _copy_colors() -> void:
	_sky = _day.sky.sky_material.duplicate()
	_day.sky = _day.sky.duplicate()
	_day.sky.sky_material = _sky
	for color: StringName in DARK_SKY:
		var value: Variant = _sky.get_shader_parameter(color)
		_sky_colors[color] = value
	for node: Node in _meadow.get_children():
		var land := node as MeshInstance3D
		if land != null and land.mesh is PrimitiveMesh:
			if _grass == null:
				_grass = (land.mesh as PrimitiveMesh).material.duplicate()
			land.material_override = _grass


func _show_capture(time: float) -> void:
	var is_out: bool = time < TUNNEL
	_outside.visible = is_out
	_tunnel.visible = not is_out
	_world.environment = _day if is_out else tunnel_sky
	if is_out:
		_show_sky(smoothstep(EYES, FULL, time))
		_show_ball(time)
		_leaves.show_at(time - LIFT - 0.5, _leaves.to_local(_chaos_ball.global_position))
		for i: int in characters.size():
			_show_character(i, time)
		_show_view(time)
	else:
		_show_tunnel(time - TUNNEL)
	# Violet on the way in, white on the way out.
	var glare: float = smoothstep(TUNNEL - 0.3, TUNNEL - 0.02, time) * (1.0 - smoothstep(TUNNEL, TUNNEL + 0.4, time))
	var white: float = smoothstep(END - 0.55, END - 0.1, time)
	_flash.color = Color(Color(0.86, 0.7, 1.0).lerp(Color.WHITE, white), maxf(glare, white))
	_play_sounds(time)
	_last_time = time


# ---- The meadow

func _show_sky(dark: float) -> void:
	for color: StringName in DARK_SKY:
		_sky.set_shader_parameter(color, _sky_colors[color].lerp(DARK_SKY[color], dark))
	_grass.set_shader_parameter(&"haze_color", _sky_colors[&"horizon_color"].lerp(DARK_SKY[&"horizon_color"], dark))
	_day.ambient_light_color = _day_ambient.lerp(DARK_AMBIENT, dark)
	_sun.light_color = _day_sun.lerp(DARK_SUN, dark)
	_sun.light_energy = lerpf(1.0, 0.5, dark)


func _show_ball(time: float) -> void:
	var share: float = clampf((time - LIFT) / (FULL - LIFT), 0.0, 1.0)
	var size: float = lerpf(FOUND_SIZE, 1.0, pow(share, 2.2))
	var lying: Vector3 = FOUND_AT + Vector3.UP * (_chaos_ball.radius - 0.4) * FOUND_SIZE
	# Up first, then away from them as it grows.
	var at: Vector3 = lying.lerp(LOOMS_AT, pow(share, 1.8))
	at.y += 1.1 * sin(PI * sqrt(share))
	# It trembles before it takes off, and breathes once it's there.
	var tremble: float = smoothstep(EYES, LIFT, time) * (1.0 - smoothstep(LIFT, LIFT + 0.3, time))
	at.x += 0.02 * tremble * sin(time * 70.0)
	size *= 1.0 + 0.025 * share * sin((time - FULL) * 5.0)
	_chaos_ball.position = at
	# A glint as they come near, brighter with its eyes open.
	var glint: float = 0.8 + 0.5 * sin(time * 3.0)
	var eyes: float = smoothstep(EYES, EYES + 0.14, time)
	_chaos_ball.show_awake(size, eyes, lerpf(glint, 3.0, eyes))
	var toward: Vector3 = at - Vector3(0.6, 1.0, 4.0)
	_chaos_ball.basis = Basis.looking_at(Vector3(toward.x, toward.y * 0.6, toward.z)).scaled(_chaos_ball.scale)


func _show_character(which: int, time: float) -> void:
	var character: StoryCharacter = characters[which]
	var place: Vector3 = places[which]
	var middle: Vector3 = place + Vector3.UP * character.foot_height
	var away: float = _get_heading(LOOMS_AT, Vector3(place.x, 0.0, place.z))
	var at_ball: float = _get_heading(place, FOUND_AT)
	character.show()
	if time < BEHIND - 0.3 or time < EYES:
		_show_finding(character, which, time, at_ball)
		return
	if time < PULL:
		# A jump of fright, and backward, away from it.
		var since: float = time - EYES - 0.15 - 0.08 * which
		var back: float = 0.75 * smoothstep(0.0, 0.45, since) + 0.35 * smoothstep(LIFT, FULL, time)
		var hop: float = 0.5 * maxf(sin(PI * clampf(since / 0.45, 0.0, 1.0)), 0.0)
		var from_ball: Vector3 = (place - FOUND_AT).normalized()
		character.show_loose(middle + from_ball * back + Vector3.UP * hop, Basis(Vector3.UP, at_ball) * Basis(Vector3.RIGHT, 0.2 * smoothstep(LIFT, FULL, time)))
		character.play(BallCharacter.ANIM_AIR if hop > 0.0 else (BallCharacter.ANIM_PANIC if since > 0.0 else BallCharacter.ANIM_IDLE))
		return
	# They run for it, but it draws them back...
	var gone: float = LIFT_OFF + LATER * which
	var dragged: float = clampf((time - PULL) / (gone - PULL), 0.0, 1.0)
	var toward: Vector3 = ((LOOMS_AT - place) * Vector3(1.0, 0.0, 1.0)).normalized()
	var ground: Vector3 = middle + toward * lerpf(-1.1, 0.9, dragged * dragged)
	ground.x += 0.03 * sin(time * 40.0 + which)
	if time < gone:
		character.show_loose(ground, Basis(Vector3.UP, away) * Basis(Vector3.RIGHT, -0.45 + 0.1 * sin(time * 16.0)))
		character.play(BallCharacter.ANIM_AIR if character.data.floats else BallCharacter.ANIM_RUN, 2.2)
		return
	# ...and off the ground, around and around.
	var share: float = clampf((time - gone) / FLIGHT_TIME, 0.0, 1.0)
	var turn: float = PI * 0.5 + 9.0 * share * share
	var circle: Vector3 = (toward.cross(Vector3.UP) * cos(turn) + Vector3.UP * sin(turn)) * 1.9 * sin(PI * pow(share, 0.8))
	character.show_loose(ground.lerp(LOOMS_AT, pow(share, 2.6)) + circle,
		(Basis(Vector3.UP, away) * Basis(Vector3(1.0, 0.3, 0.6 - which).normalized(), -0.45 + 11.0 * share * share)).scaled(Vector3.ONE * lerpf(1.0, 0.35, smoothstep(0.75, 1.0, share))))
	character.play(BallCharacter.ANIM_PANIC, 1.4)
	character.visible = share < 1.0


## Across the grass, with a hop now and then, and a closer look at what lies there.
func _show_finding(character: StoryCharacter, which: int, time: float, at_ball: float) -> void:
	var place: Vector3 = places[which]
	var start: Vector3 = START + Vector3(1.3, 0.0, -0.9) * which
	var share: float = clampf((time - 0.12 * which) / ARRIVE, 0.0, 1.0)
	# At an even pace, but for the last steps.
	var gone: float = share * 1.12 if share < 0.8 else 1.0 - 0.104 * pow((1.0 - share) / 0.2, 2.15)
	var hop: float = 0.0
	for moment: float in [0.7 + 0.45 * which, 2.0 + 0.4 * which]:
		hop += 0.55 * maxf(sin(PI * clampf((time - moment) / 0.5, 0.0, 1.0)), 0.0)
	var there: float = smoothstep(ARRIVE - 0.15, ARRIVE + 0.25, time - 0.12 * which)
	var yaw: float = lerp_angle(_get_heading(start, place), at_ball, there)
	# Closer, step by step, and a tilt of the head.
	var lean: float = smoothstep(FACES + 0.3, FACES + 0.8, time - 0.25 * which)
	var tilt: float = 0.16 * sin((time - FACES) * 2.6 + which * 2.0) * lean
	var step: Vector3 = (FOUND_AT - place).normalized() * 0.3 * lean
	step.y = 0.0
	character.show_loose(start.lerp(place, gone) + step + Vector3.UP * (character.foot_height + hop + 0.07 * absf(sin(lean * TAU))),
		Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.34 * lean) * Basis(Vector3.BACK, tilt))
	if hop > 0.0:
		character.play(BallCharacter.ANIM_AIR)
	elif share < 0.97:
		character.play(BallCharacter.ANIM_FLOAT if character.data.floats else BallCharacter.ANIM_RUN, 1.3)
	else:
		character.play(BallCharacter.ANIM_IDLE)


func _show_view(time: float) -> void:
	if time < FACES:
		# Along with them, from the front.
		var middle: Vector3 = (characters[0].position + characters[-1].position) * 0.5 * Vector3(1.0, 0.0, 1.0)
		var near: float = smoothstep(ARRIVE - 1.0, FACES, time)
		_look(middle + Vector3(-1.7, 0.6, 2.7).lerp(Vector3(-0.6, 0.95, 3.0), near), middle + Vector3(0.35, 0.65, 0.0).lerp(Vector3(0.0, 0.35, -0.7), near), 0.0)
	elif time < BEHIND:
		# From behind the ball, up to their faces.
		var share: float = (time - FACES) / (BEHIND - FACES)
		_look(FOUND_AT + Vector3(0.2, 1.3, -1.8).lerp(Vector3(0.0, 1.25, -1.5), share), Vector3(0.05, 0.45, -0.1).lerp(Vector3(0.05, 0.0, -0.35), smoothstep(0.35, 0.8, share)), 0.0)
	elif time < PULL:
		# Over their shoulders: up it goes.
		var up: float = smoothstep(LIFT + 0.1, FULL - 0.2, time)
		var near: float = smoothstep(BEHIND, LIFT, time)
		var from: Vector3 = Vector3(0.35, 1.25, 3.0).lerp(Vector3(0.25, 1.1, 2.6), near).lerp(Vector3(0.9, 0.95, 4.6), up)
		_look(from, (FOUND_AT + Vector3.UP * 0.3).lerp(Vector3(-4.5, 4.1, -14.0), up), 0.15 * smoothstep(EYES, LIFT, time) + 0.5 * up)
	else:
		# From where they would run to; then after them, into the ball.
		var dive: float = pow(smoothstep(DIVE, TUNNEL + 0.1, time), 2.0)
		var from: Vector3 = Vector3(0.9, 0.65, 3.9).lerp(LOOMS_AT, 0.85 * dive)
		var up: float = smoothstep(LIFT_OFF, LIFT_OFF + 1.0, time)
		_look(from, Vector3(-2.3, 2.3, -5.0).lerp(LOOMS_AT, 0.8 * up), 0.45 + 0.3 * up)


# ---- Into the ball

func _show_tunnel(time: float) -> void:
	_tunnel_material.set_shader_parameter(&"time", time)
	var snap: float = SNAP - TUNNEL
	var fall: float = maxf(time - snap - 0.35, 0.0)
	for i: int in characters.size():
		var side: float = 1.0 if i % 2 == 1 else -1.0
		var character: StoryCharacter = characters[i]
		var turn: float = 0.9 * time + 0.8 * i
		var at := Vector3(side * 1.25 * cos(turn * 0.5), 0.45 * side * sin(turn * 1.7), -4.6 - 0.5 * i - 45.0 * fall * fall)
		var closed: float = time - snap - 0.1 * i
		character.show()
		if closed < 0.0:
			character.show_loose(at, Basis(Vector3.UP, PI + 1.4 * side * time) * Basis(Vector3.RIGHT, 5.0 * time + i))
			character.play(BallCharacter.ANIM_PANIC)
		else:
			# Shut, with a little bounce.
			character.show_in_ball(at, 4.0 * closed, 5.0 * snap + i + 2.0 * closed, PI + 1.4 * side * snap)
			character.set_shell_size(1.0 + 0.9 * exp(-9.0 * closed) * cos(16.0 * closed))
			character.play(BallCharacter.ANIM_AIR)
	_look(Vector3(0.0, 0.0, 0.2 * time), Vector3(0.0, 0.0, -10.0), 0.35 + 0.8 * exp(-8.0 * absf(time - snap)))


# ---- Sounds

func _play_sounds(time: float) -> void:
	_sound_at(0.02, time, SOUND_WIND, 0.8, -16.0)
	for i: int in characters.size():
		_sound_at(0.7 + 0.45 * i, time, SOUND_HOP, 1.5, -12.0)
		_sound_at(2.0 + 0.4 * i, time, SOUND_HOP, 1.5, -12.0)
	_sound_at(ARRIVE - 0.1, time, SOUND_GLINT, 0.7, -8.0)
	_sound_at(EYES - 0.02, time, SOUND_CHARGE, 0.6, -2.0)
	_sound_at(LIFT, time, SOUND_RUMBLE, 0.7, -4.0)
	_sound_at(LIFT + 0.6, time, SOUND_ROAR, 0.6, -2.0)
	_sound_at(LIFT + 1.0, time, SOUND_DRAFT, 0.7, -4.0)
	_sound_at(PULL + 0.4, time, SOUND_WIND, 0.7, 0.0)
	_sound_at(LIFT_OFF, time, SOUND_DRAFT, 1.0, -4.0)
	_sound_at(DIVE, time, SOUND_RUSH, 0.7, -2.0)
	_sound_at(TUNNEL + 0.1, time, SOUND_DRAFT, 1.4, -4.0)
	_sound_at(SNAP + 0.35, time, SOUND_RUSH, 1.2, -2.0)
	for i: int in characters.size():
		_sound_at(SNAP + 0.1 * i, time, SOUND_SNAP, 1.4 - 0.15 * i, -4.0)
	for i: int in characters.size():
		var voice: CharacterData = characters[i].data
		_say_at(0.75 + 0.45 * i, time, i, voice.checkpoint_sound)
		_say_at(EYES + 0.2 + 0.25 * i, time, i, voice.hit_sounds[0] if not voice.hit_sounds.is_empty() else null)
		_say_at(LIFT_OFF + LATER * i, time, i, voice.fall_sound)


func _say_at(moment: float, time: float, which: int, sound: AudioStream) -> void:
	if _is_passing(moment, time):
		characters[which].say(sound)
