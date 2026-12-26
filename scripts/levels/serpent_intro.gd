class_name SerpentIntro
extends StartSequence
## Opening scene of a stage that starts with a SerpentChase: a quiet moment with a
## message, while what looks like a vine around the tree behind the ball starts to
## move. The serpent comes down the trunk, rears up behind the ball, and the chase
## is on, from its usual start.
## Accept skips it, except for the message, which it moves on.

## Where the camera is as it rears up, seen from the spawn point.
const REAR_VIEW := Vector3(2.2, -0.1, -3.8)

@export_group("References")
@export var chase: SerpentChase
## Shown in the quiet moment, but not in Time Attack. Optional.
@export var dialogue: DialogueBox
## Out of the way until play begins. Optional.
@export var hud: CanvasLayer

@export_group("Shots")
## Where its front is on its way while it still sleeps.
@export_range(0.0, 200.0, 0.5, "suffix:m") var asleep_front: float = 40.0
@export_range(0.0, 10.0, 0.05, "suffix:s") var quiet_duration: float = 1.2
## It comes down around the trunk.
@export_range(0.1, 10.0, 0.05, "suffix:s") var uncoil_duration: float = 3.0
## It rears up behind the ball and hisses.
@export_range(0.1, 10.0, 0.05, "suffix:s") var rear_duration: float = 1.7
## Round to the usual view behind the ball.
@export_range(0.1, 10.0, 0.05, "suffix:s") var turn_duration: float = 0.9
@export_range(0.0, 10.0, 0.1, "suffix:m") var rear_height: float = 5.0
## How much closer it gets there than where the chase starts.
@export_range(0.0, 20.0, 0.1, "suffix:m") var rear_advance: float = 8.0
## How far its hiss shakes the camera.
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.09

@export_group("Text")
@export_range(0.0, 10.0, 0.05, "suffix:s") var run_text_duration: float = 1.1

## Where the shot looks from and at, before the shaking.
var _view: Transform3D
var _shake: float = 0.0

@onready var _run_label: Label = %RunLabel


func _ready() -> void:
	_run_label.hide()
	set_process(false)


func prepare(_ball: Ball, camera_rig: CameraRig, spawn: Transform3D) -> void:
	_camera_rig = camera_rig
	_spawn = spawn
	GameMusic.play(self, GameMusic.Track.NONE)
	if hud != null:
		hud.hide()
	_show_quiet(0.0)
	_apply_view()


## The ball rests at the spawn point all along: nobody steers it yet.
func play(ball: Ball, camera_rig: CameraRig, spawn: Transform3D) -> void:
	_is_skipped = false
	prepare(ball, camera_rig, spawn)
	set_process(true)
	chase.show_at(asleep_front)
	var level: Level = Level.find_around(self)
	if dialogue != null and not (level != null and level.is_time_attack()):
		await get_tree().create_timer(quiet_duration, false).timeout
		dialogue.open()
		await dialogue.closed
	is_playing = true
	if not _is_skipped:
		GameMusic.play(self, GameMusic.Track.DANGER)
	await _shoot(uncoil_duration, _show_uncoiling)
	if not _is_skipped:
		chase.hiss()
		chase.rear_height = rear_height
		chase.gape = 1.0
		_shake = shake
	await _shoot(rear_duration, _show_rearing)
	_shake = 0.0
	chase.rear_height = NAN
	chase.gape = NAN
	if not _is_skipped:
		_show_run_text()
	await _shoot(turn_duration, _show_turn)
	set_process(false)
	chase.show_at(chase.start_front)
	chase.set_off()
	if hud != null:
		hud.show()
	camera_rig.snap_to_target(spawn.basis.get_euler().y)
	is_playing = false


func _process(_delta: float) -> void:
	_apply_view()


## Runs one shot, unless the scene was skipped.
func _shoot(duration: float, show_shot: Callable) -> void:
	if _is_skipped:
		return
	_tween = create_tween()
	_tween.tween_method(show_shot, 0.0, 1.0, duration)
	_tween.finished.connect(_step_ended.emit)
	await _step_ended


func _apply_view() -> void:
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _shake
	_camera_rig.show_scripted_transform(_view.translated_local(offset))


## From in front of the ball, with the tree behind it.
func _show_quiet(_progress: float) -> void:
	_view = _look(Vector3(2.3, 0.4, -5.7), Vector3(0.0, 4.6, 12.0))


## Along with its head as it comes down.
func _show_uncoiling(progress: float) -> void:
	chase.show_at(lerpf(asleep_front, chase.start_front, smoothstep(0.0, 1.0, progress)))
	var turn: float = smoothstep(0.0, 0.35, progress)
	var from: Vector3 = Vector3(2.3, 0.4, -5.7).lerp(Vector3(5.2, 1.0, -5.0), smoothstep(0.0, 1.0, progress))
	_view = _look(from, Vector3(0.0, 4.6, 12.0).lerp(_get_head(), turn))


## From low in front of the ball, up at what towers behind it.
func _show_rearing(progress: float) -> void:
	var eased: float = smoothstep(0.0, 1.0, progress)
	chase.show_at(chase.start_front + rear_advance * smoothstep(0.0, 0.6, progress))
	_view = _look(Vector3(5.2, 1.0, -5.0).lerp(REAR_VIEW, eased), _get_head() + Vector3.DOWN * 1.4 * eased)


func _show_turn(progress: float) -> void:
	var from: Vector3 = REAR_VIEW
	var turn: float = smoothstep(0.0, 1.0, progress)
	# Round the ball instead of through it.
	var angle: float = lerpf(atan2(from.x, from.z), 0.0, turn)
	var distance: float = lerpf(Vector2(from.x, from.z).length(), _camera_rig.follow_distance, turn)
	_view = _look(Vector3(sin(angle) * distance, lerpf(from.y, _camera_rig.follow_height, turn), cos(angle) * distance),
		(_get_head() + Vector3.DOWN * 1.4).lerp(Vector3.UP * _camera_rig.look_height, smoothstep(0.0, 0.5, progress)))


## Seen from the spawn point.
func _get_head() -> Vector3:
	return _spawn.affine_inverse() * chase.get_head_position()


## Both seen from the spawn point.
func _look(from: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, _spawn * from).looking_at(_spawn * at)


## Stays up a little into play.
func _show_run_text() -> void:
	_run_label.pivot_offset = _run_label.size * 0.5
	_run_label.scale = Vector2.ONE * 1.8
	_run_label.show()
	var tween: Tween = _run_label.create_tween()
	tween.tween_property(_run_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(run_text_duration)
	tween.tween_callback(_run_label.hide)
