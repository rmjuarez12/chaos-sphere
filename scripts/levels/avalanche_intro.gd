class_name AvalancheIntro
extends StartSequence
## Opening scene of a stage that starts with an avalanche: a quiet moment at the
## top with a message, then the snow behind the ball breaks loose. Play starts
## with the avalanche already on its way.
## Accept skips it, except for the message, which it moves on.

@export_group("References")
@export var avalanche: Avalanche
## Shown in the quiet moment, but not in Time Attack. Optional.
@export var dialogue: DialogueBox
## Out of the way until play begins. Optional.
@export var hud: CanvasLayer

@export_group("Shots")
## The quiet moment before the snow moves.
@export_range(0.0, 10.0, 0.05, "suffix:s") var quiet_duration: float = 0.9
## The snow comes down the mountain.
@export_range(0.1, 10.0, 0.05, "suffix:s") var slide_duration: float = 1.9
## The ball with the avalanche looming behind it.
@export_range(0.1, 10.0, 0.05, "suffix:s") var looming_duration: float = 0.8
## Round to the usual view behind the ball.
@export_range(0.1, 10.0, 0.05, "suffix:s") var turn_duration: float = 0.9
## How far the rumble shakes the camera.
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake: float = 0.09

@export_group("Text")
@export var run_text_duration: float = 1.1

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
	_view = _get_front_view(0.0)
	_apply_view()


## The ball rests at the spawn point all along: nobody steers it yet.
func play(ball: Ball, camera_rig: CameraRig, spawn: Transform3D) -> void:
	_is_skipped = false
	prepare(ball, camera_rig, spawn)
	set_process(true)
	var level: Level = Level.find_around(self)
	if dialogue != null and not (level != null and level.is_time_attack()):
		await _wait(quiet_duration)
		dialogue.open()
		await dialogue.closed
	is_playing = true
	await _shoot(quiet_duration, func(progress: float) -> void: _view = _get_front_view(progress))
	if not _is_skipped:
		avalanche.set_off()
		_shake = shake
	await _shoot(slide_duration, _show_slide)
	await _shoot(looming_duration, func(progress: float) -> void: _view = _get_front_view(1.0 + progress))
	if not _is_skipped:
		_show_run_text()
	await _shoot(turn_duration, _show_turn)
	set_process(false)
	if hud != null:
		hud.show()
	camera_rig.snap_to_target(spawn.basis.get_euler().y)
	is_playing = false


func _process(_delta: float) -> void:
	_apply_view()


## Runs one shot, unless the scene was skipped.
func _shoot(duration: float, show_at: Callable) -> void:
	if _is_skipped:
		return
	_tween = create_tween()
	_tween.tween_method(show_at, 0.0, 1.0, duration)
	_tween.finished.connect(_step_ended.emit)
	await _step_ended


func _wait(duration: float) -> void:
	await get_tree().create_timer(duration, false).timeout


func _apply_view() -> void:
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _shake
	_camera_rig.show_scripted_transform(_view.translated_local(offset))


## From in front of the ball, with the mountain behind it. Creeps closer.
func _get_front_view(progress: float) -> Transform3D:
	return _look(Vector3(3.6 - 0.5 * progress, 0.2, -8.5 + 0.7 * progress), Vector3(0.0, 3.4, 5.0))


## Up at the snow that comes down.
func _show_slide(progress: float) -> void:
	var snow: Vector3 = _spawn.affine_inverse() * avalanche.way.sample_baked(avalanche.front)
	_view = _look(Vector3(7.5, 7.0 - 1.5 * progress, 9.0), snow + Vector3.UP * 2.0)


func _show_turn(progress: float) -> void:
	var from: Vector3 = Vector3(2.6, 0.2, -7.1)
	var to := Vector3(0.0, _camera_rig.follow_height, _camera_rig.follow_distance)
	var turn: float = smoothstep(0.0, 1.0, progress)
	# Round the ball instead of through it.
	var angle: float = lerpf(atan2(from.x, from.z), atan2(to.x, to.z), turn)
	var distance: float = lerpf(Vector2(from.x, from.z).length(), to.z, turn)
	_view = _look(Vector3(sin(angle) * distance, lerpf(from.y, to.y, turn), cos(angle) * distance),
		Vector3(0.0, _camera_rig.look_height, 0.0).lerp(Vector3(0.0, 3.4, 5.0), 1.0 - smoothstep(0.0, 0.5, progress)))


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
