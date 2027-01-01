class_name SelectLineup
extends Node3D
## Everybody who can be chosen in the character select, on one stage. Whoever is selected
## steps forward and cheers, the others wait behind in the shade. In the end their balls
## close around them and they roll off, past the camera. y = 0 is the floor.

## The balls start to roll.
signal rolling

const TOWARD_CAMERA: float = PI
## The others follow the one in front that much later.
const LATER: float = 0.2
## From the ball's appearance until it rolls.
const CLOSING: float = 0.22

@export_group("Places")
@export var front := Vector3(-0.38, 0.0, 0.35)
## The first place behind; the next ones are on the other side and further out in turn.
@export var behind := Vector3(-1.3, 0.0, -0.75)
@export var further := Vector3(0.75, 0.0, -0.4)

@export_group("Changing places")
@export_range(0.05, 3.0, 0.05, "suffix:s") var step_duration: float = 0.45
## How far they step aside for each other on the way.
@export_range(0.0, 3.0, 0.05, "suffix:m") var detour: float = 0.45
## One cheer on arriving.
@export_range(0.0, 5.0, 0.05, "suffix:s") var cheer_duration: float = 0.8
@export var shade := Color(0.05, 0.04, 0.2, 0.5)

@export_group("Rolling off")
## They cheer that long before their balls close.
@export_range(0.0, 3.0, 0.05, "suffix:s") var leave_cheer: float = 0.45
@export_range(0.05, 3.0, 0.05, "suffix:s") var leave_duration: float = 1.1
## How far they roll in that time.
@export var leave_way := Vector3(-1.9, 0.0, 6.5)

@export_group("Sounds")
@export var hop_sound: AudioStream = preload("res://assets/audio/mushroom_bounce.wav")
@export var close_sound: AudioStream = preload("res://assets/audio/impact_clank.wav")
@export var roll_sound: AudioStream = preload("res://assets/audio/power_wind.wav")

var _members: Array[Member] = []
var _front: Member
var _is_leaving: bool = false


class Member:
	var character: StoryCharacter
	var overlay := StandardMaterial3D.new()
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var aside := Vector3.ZERO
	var age: float = 100.0
	var cheer: float = 0.0
	var shade: float = 0.0
	var leave_age: float = 0.0


func setup(characters: Array[CharacterData]) -> void:
	for data: CharacterData in characters:
		if data.model == null:
			continue
		var member := Member.new()
		member.character = StoryCharacter.new()
		add_child(member.character)
		member.character.setup(data)
		member.overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		member.overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for part: MeshInstance3D in member.character.get_model_parts():
			part.material_overlay = member.overlay
		_members.append(member)


## `is_instant`: everybody is there already, e.g. when the screen opens.
func bring_forward(data: CharacterData, is_instant: bool = false) -> void:
	if _is_leaving:
		return
	_front = null
	var waiting: int = 0
	for member: Member in _members:
		var is_chosen: bool = member.character.data == data
		member.character.stop_speaking()
		member.cheer = 0.0
		if is_chosen:
			_front = member
			member.cheer = cheer_duration
		_send(member, front if is_chosen else _get_place_behind(waiting), is_chosen, is_instant)
		waiting += int(not is_chosen)
	if not is_instant and _front != null:
		_sound(hop_sound, 1.5, -14.0)


func get_front() -> StoryCharacter:
	return _front.character if _front != null else null


## Above the head of whoever is in front.
func get_speech_place() -> Vector3:
	return _front.character.global_position + Vector3(0.3, 0.42, 0.0) if _front != null else global_position


func is_settled() -> bool:
	return _members.all(func(member: Member) -> bool: return member.age >= step_duration)


## Returns when they are gone.
func leave() -> void:
	_is_leaving = true
	for member: Member in _members:
		member.leave_age = 0.0 if member == _front else -LATER
	_sound_later(leave_cheer, close_sound, 1.4, -6.0)
	_sound_later(leave_cheer + 0.3, roll_sound, 1.1, -6.0)
	await get_tree().create_timer(leave_cheer + CLOSING).timeout
	rolling.emit()
	await get_tree().create_timer(leave_duration - CLOSING).timeout


func _process(delta: float) -> void:
	for member: Member in _members:
		member.age += delta
		var is_front: bool = member == _front
		member.shade = move_toward(member.shade, 0.0 if is_front or _is_leaving else 1.0, delta / step_duration)
		member.overlay.albedo_color = Color(shade, shade.a * member.shade)
		if _is_leaving:
			member.leave_age += delta
			_show_leaving(member)
		else:
			_show_standing(member, delta)


func _show_standing(member: Member, delta: float) -> void:
	var character: StoryCharacter = member.character
	var share: float = clampf(member.age / step_duration, 0.0, 1.0)
	var at: Vector3 = _get_step(member, share)
	var yaw: float = _get_rest_yaw(member)
	if share < 1.0:
		var way: Vector3 = _get_step(member, minf(share + 0.05, 1.0)) - _get_step(member, maxf(share - 0.05, 0.0))
		# Turned toward where they go, but never with their back to us.
		yaw = lerp_angle(yaw, atan2(-way.x, -way.z), 0.6 * sin(PI * share))
		character.play(BallCharacter.ANIM_FLOAT if character.data.floats else BallCharacter.ANIM_RUN, 1.3)
	elif member.cheer > 0.0:
		member.cheer -= delta
		character.play(BallCharacter.ANIM_CELEBRATE)
	else:
		character.play(BallCharacter.ANIM_IDLE)
	character.show_loose(at + Vector3.UP * character.foot_height, Basis(Vector3.UP, yaw))


func _show_leaving(member: Member) -> void:
	var character: StoryCharacter = member.character
	var at: Vector3 = _get_step(member, clampf(member.age / step_duration, 0.0, 1.0))
	var closed: float = member.leave_age - leave_cheer
	var yaw: float = _get_rest_yaw(member)
	if closed < 0.0:
		character.play(BallCharacter.ANIM_CELEBRATE)
		character.show_loose(at + Vector3.UP * character.foot_height, Basis(Vector3.UP, yaw))
		return
	# The ball pops up around them, and starts to roll.
	var lift: float = lerpf(character.foot_height, StoryCharacter.RADIUS, smoothstep(0.0, 0.18, closed))
	var gone: float = pow(maxf(closed - CLOSING, 0.0) / (leave_duration - CLOSING), 2.0)
	character.play(BallCharacter.ANIM_RUN if gone > 0.0 and not character.data.floats else (BallCharacter.ANIM_FLOAT if gone > 0.0 else BallCharacter.ANIM_AIR), 2.0)
	character.show_in_ball(at + leave_way * gone + Vector3.UP * lift, leave_way.length() * gone / StoryCharacter.RADIUS, 0.0, TOWARD_CAMERA - 0.25 * minf(gone * 4.0, 1.0))
	character.set_shell_size(minf(closed / 0.08, 1.0) * (1.0 + 0.35 * exp(-11.0 * closed) * cos(22.0 * closed)))


func _send(member: Member, place: Vector3, is_coming: bool, is_instant: bool) -> void:
	if member.to == place and member.age >= step_duration and not is_instant:
		return
	member.from = _get_step(member, clampf(member.age / step_duration, 0.0, 1.0))
	member.to = place
	member.age = step_duration if is_instant else 0.0
	member.shade = float(not is_coming) if is_instant else member.shade
	var way: Vector3 = member.to - member.from
	member.aside = Vector3(way.z, 0.0, -way.x).normalized() * detour


func _get_step(member: Member, share: float) -> Vector3:
	return member.from.lerp(member.to, smoothstep(0.0, 1.0, share)) + member.aside * sin(PI * share)


func _get_place_behind(index: int) -> Vector3:
	var side: float = -1.0 if index % 2 == 1 else 1.0
	return front + (behind - front + further * Vector3(-1.0, 1.0, 1.0) * floorf(index / 2.0)) * Vector3(side, 1.0, 1.0)


## Toward us; the one in front a little toward the panel, the others toward the one in front.
func _get_rest_yaw(member: Member) -> float:
	return TOWARD_CAMERA + (0.16 if member == _front else 0.3 * signf(front.x - member.to.x))


func _sound_later(time: float, sound: AudioStream, pitch: float, volume_db: float) -> void:
	get_tree().create_timer(time).timeout.connect(_sound.bind(sound, pitch, volume_db))


func _sound(sound: AudioStream, pitch: float, volume_db: float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = sound
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.bus = &"Sounds"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
