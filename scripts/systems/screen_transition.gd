class_name ScreenTransition
extends CanvasLayer
## Covers the screen, changes to another scene behind it and uncovers it again:
## with a closing and opening circle, or with slanted panels that sweep across.
## Registered as the Transition autoload.
##
## Scenes call the static go_to(). Everything holds still while the screen is
## being covered, the new scene only starts running once it is being uncovered,
## and input is ignored throughout.

signal finished

enum Style { CIRCLE, PANELS }

@export_group("Timing")
@export_range(0.05, 3.0, 0.05, "suffix:s") var cover_duration: float = 0.35
## The screen stays covered this long once the next scene is ready and its music
## has started.
@export_range(0.0, 3.0, 0.05, "suffix:s") var reveal_delay: float = 0.4
## Longest wait for the music.
@export_range(0.0, 5.0, 0.1, "suffix:s") var music_timeout: float = 2.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var uncover_duration: float = 0.4

@export_group("Sound")
## Played as the screen is being covered. Swap for any AudioStream, or clear it for none.
@export var sweep_sound: AudioStream = preload("res://assets/audio/transition.wav")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var sweep_volume_db: float = -10.0

var is_playing: bool = false

@onready var _panels: TransitionPanels = $Panels
@onready var _circle: TransitionCircle = $Circle
@onready var _player: AudioStreamPlayer = $Player


## Changes to the scene at `path` while the screen is covered (or at once, if the autoload
## is missing). Ignored while another change is under way.
static func go_to(from: Node, path: String, style: Style = Style.CIRCLE) -> void:
	var tree: SceneTree = from.get_tree()
	var transition := tree.root.get_node_or_null(^"Transition") as ScreenTransition
	if transition == null:
		tree.change_scene_to_file(path)
	elif not transition.is_playing:
		transition._play(path, style)


func _ready() -> void:
	hide()


## Autoloads are asked after the scene, but still before buttons and _unhandled_input.
func _input(_event: InputEvent) -> void:
	if is_playing:
		get_viewport().set_input_as_handled()


func _play(path: String, style: Style) -> void:
	is_playing = true
	var tree: SceneTree = get_tree()
	tree.paused = true
	ResourceLoader.load_threaded_request(path)
	if sweep_sound != null:
		_player.stream = sweep_sound
		_player.volume_db = sweep_volume_db
		_player.play()

	_panels.visible = style == Style.PANELS
	_circle.visible = style == Style.CIRCLE
	var show_cover: Callable = _panels.show_cover if style == Style.PANELS else _circle.show_cover
	var show_uncover: Callable = _panels.show_uncover if style == Style.PANELS else _circle.show_uncover
	show()
	await _sweep(show_cover, cover_duration)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	if scene != null:
		tree.change_scene_to_packed(scene)
		await tree.scene_changed
		# Its first frames are the slow ones: let them pass unseen.
		for _i: int in 2:
			await tree.process_frame
		await _wait_for_music()
		await tree.create_timer(reveal_delay).timeout
	else:
		push_error("ScreenTransition: can't load %s." % path)

	tree.paused = false
	await _sweep(show_uncover, uncover_duration)
	hide()
	is_playing = false
	finished.emit()


## The scene has asked for its track by now; the old one may still be fading out.
func _wait_for_music() -> void:
	var time_left: float = music_timeout
	while GameMusic.is_switching(self) and time_left > 0.0:
		await get_tree().process_frame
		time_left -= get_process_delta_time()


func _sweep(show_progress: Callable, duration: float) -> void:
	show_progress.call(0.0)
	var tween: Tween = create_tween()
	tween.tween_method(show_progress, 0.0, 1.0, duration)
	await tween.finished
