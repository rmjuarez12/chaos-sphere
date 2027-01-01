class_name Hud
extends CanvasLayer
## In-level HUD: clock, health bar, coin counter, Star Shard status
## and big status messages.
## Display only: it listens to the level and timer and never changes game state.

@export_group("References")
@export var level: Level
@export var level_timer: LevelTimer

@export_group("Timer Colours")
@export var normal_color: Color = Color(1.0, 1.0, 1.0)
@export var warning_color: Color = Color(1.0, 0.25, 0.2)
## In the warning state the readout pulses once per second by this scale.
@export_range(1.0, 2.0, 0.01) var warning_pulse_scale: float = 1.2

@export_group("Messages")
@export var goal_text: String = "GOAL!"
@export var fall_out_text: String = "FALL OUT"
## Instead, when what chased the ball got it (see Chase).
@export var caught_text: String = "CAUGHT!"
@export var time_over_text: String = "TIME OVER"
@export var game_over_text: String = "GAME OVER"
@export var goal_color: Color = Color(1.0, 0.85, 0.2)
@export var fail_color: Color = Color(1.0, 0.35, 0.3)
@export var checkpoint_text: String = "CHECKPOINT!"
## Added to the checkpoint text when it gives back health; %d = HP.
@export var checkpoint_healed_text: String = "  +%d HP"
## Picked up a health item; %d = HP.
@export var healed_text: String = "+%d HP"
## Touched a health item without needing it.
@export var health_full_text: String = "HP FULL"
@export var healed_color: Color = Color(0.45, 1.0, 0.5)
@export var checkpoint_color: Color = Color(0.4, 0.8, 1.0)
## How long small notices (checkpoints, health items) stay up below the timer.
@export_range(0.1, 10.0, 0.1, "suffix:s") var notice_duration: float = 2.0
## Shown when the ball reaches a locked goal; %d = coins left.
@export var goal_locked_text: String = "%d COINS LEFT"
@export var goal_locked_text_single: String = "1 COIN LEFT"
## How long the locked-goal message stays up (play carries on meanwhile).
@export_range(0.1, 10.0, 0.1, "suffix:s") var goal_locked_duration: float = 1.5

@export_group("Health")
@export var health_color: Color = Color(1.0, 1.0, 1.0)
## Colour of the number when another fall would be game over.
@export var health_low_color: Color = Color(1.0, 0.35, 0.3)
## Colours the number flashes when HP are lost or recovered.
@export var health_lost_flash_color: Color = Color(1.0, 0.2, 0.15)
@export var health_gained_flash_color: Color = Color(0.45, 1.0, 0.5)

@export_group("Power")
## The power's name while it can't be used.
@export var power_empty_color: Color = Color(0.55, 0.6, 0.7)
## In place of the power's name, while a boss's curse is on it.
@export var power_cursed_text: String = "CURSED"
@export var curse_text: String = "CURSED: ABILITY DISABLED"
@export var curse_broken_text: String = "CURSE BROKEN!"
@export var curse_color: Color = Color(0.85, 0.5, 1.0)

@export_group("Coins")
## Counter text; first %d = collected, second = total.
@export var coin_text: String = "COINS %d/%d"
@export var coin_color: Color = Color(1.0, 0.85, 0.3)
## Colour of the counter once every coin is collected.
@export var coins_complete_color: Color = Color(0.45, 1.0, 0.45)

@export_group("Star Shard")
## Not found yet in this attempt (and never obtained here).
@export var shard_missing_text: String = "STAR SHARD  ?"
@export var shard_missing_color: Color = Color(0.55, 0.6, 0.7)
## Picked up this attempt: clear the stage to keep it.
@export var shard_held_text: String = "STAR SHARD  GOT!"
@export var shard_held_color: Color = Color(0.4, 0.75, 1.0)
## Already secured in an earlier (or this) clear.
@export var shard_obtained_text: String = "STAR SHARD  OBTAINED"
@export var shard_obtained_color: Color = Color(0.75, 0.9, 1.0)

var _power: CharacterPower
var _power_name: String = ""
var _last_whole_second: int = -1
var _message_hide_timer: SceneTreeTimer
var _shown_health: int = -1
var _health_tween: Tween
var _notice_tween: Tween

@onready var _timer_label: Label = %TimerLabel
@onready var _message_label: Label = %MessageLabel
@onready var _notice_label: Label = %NoticeLabel
@onready var _coin_label: Label = %CoinLabel
@onready var _health_display: Control = %Health
@onready var _health_bar: HealthBar = %HealthBar
@onready var _health_label: Label = %HealthLabel
@onready var _power_display: Control = %Power
@onready var _power_bar: HealthBar = %PowerBar
@onready var _power_label: Label = %PowerLabel
@onready var _shard_label: Label = %ShardLabel


func _ready() -> void:
	_message_label.hide()
	_power_display.hide()
	if level_timer != null:
		level_timer.time_changed.connect(_on_time_changed)
		level_timer.state_changed.connect(_on_timer_state_changed)
		_on_time_changed(level_timer.get_shown_time())
		_on_timer_state_changed(level_timer.state)
	else:
		_timer_label.hide()
	if level != null:
		level.level_completed.connect(_show_message.bind(goal_text, goal_color))
		level.ball_fell_out.connect(func() -> void:
			_show_message(caught_text if level.was_caught else fall_out_text, fail_color))
		level.time_over.connect(_show_message.bind(time_over_text, fail_color))
		level.game_over.connect(_show_message.bind(game_over_text, fail_color))
		level.health_changed.connect(_on_health_changed)
		_on_health_changed(level.health if level.health > 0 else level.get_first_health())
		level.respawn_started.connect(_message_label.hide)
		# Those menus say all there is to say; the HUD is back with a restart.
		level.end_menu_shown.connect(hide)
		level.respawn_started.connect(show)
		level.goal_locked.connect(_on_goal_locked)
		level.checkpoint_reached.connect(_on_checkpoint_reached)
		level.health_item_collected.connect(func(healed: int) -> void: _show_notice(healed_text % healed, healed_color))
		level.health_item_refused.connect(_show_notice.bind(health_full_text, healed_color))
		level.coins_changed.connect(_on_coins_changed)
		_on_coins_changed(level.coins_collected, level.get_coins_total())
		level.shard_changed.connect(_on_shard_changed)
		# The level finds its shard after the HUD is ready; until it reports
		# one (shard_changed), the line stays hidden.
		_shard_label.visible = level.has_shard()
		_on_shard_changed(level.shard_held, level.is_shard_obtained())
	else:
		_coin_label.hide()
		_shard_label.hide()
		_health_display.hide()


## The power counts its energy itself; it's only shown here.
func _process(_delta: float) -> void:
	if _power == null:
		_find_power()
		return
	_power_bar.set_to(0.0 if _power.is_cursed else _power.energy)
	_power_label.text = power_cursed_text if _power.is_cursed else _power_name
	if _power.is_cursed:
		_power_label.modulate = curse_color
	else:
		_power_label.modulate = Color.WHITE if _power.is_active or _power.can_use() else power_empty_color


## Not in _ready: the ball may come after the HUD in the stage.
func _find_power() -> void:
	set_process(false)
	_power = CharacterHandling.find_power(level.ball) if level != null else null
	if _power == null:
		return
	_power_name = CharacterCatalog.get_selected(self).power_name.to_upper()
	_power.cursed.connect(_show_notice.bind(curse_text, curse_color))
	_power.curse_broken.connect(_show_notice.bind(curse_broken_text, healed_color))
	_power.refused.connect(_pulse.bind(_power_label, 1.4, 0.3))
	_power_display.show()
	set_process(true)


func _on_time_changed(time: float) -> void:
	_timer_label.text = format_time(time)
	var whole_second: int = ceili(time)
	if whole_second != _last_whole_second:
		_last_whole_second = whole_second
		if level_timer.state == LevelTimer.State.WARNING:
			_pulse(_timer_label, warning_pulse_scale, 0.25)


func _on_timer_state_changed(new_state: LevelTimer.State) -> void:
	var color: Color = normal_color if new_state == LevelTimer.State.NORMAL else warning_color
	_timer_label.add_theme_color_override("font_color", color)


func _on_health_changed(health: int) -> void:
	var ratio: float = float(health) / level.max_health
	var color: Color = health_low_color if health <= level.fall_damage else health_color
	var changed: bool = _shown_health >= 0 and health != _shown_health
	var flash_color: Color = health_lost_flash_color if health < _shown_health else health_gained_flash_color
	_shown_health = health
	_health_label.text = str(health)
	if _health_tween != null:
		_health_tween.kill()
	if not changed:
		_health_bar.set_to(ratio)
		_health_label.add_theme_color_override("font_color", color)
		return
	_health_bar.change_to(ratio)
	_pulse(_health_label, 1.4, 0.35)
	# Settle from the flash colour to the normal (or low health) colour.
	_health_tween = _health_label.create_tween()
	_health_tween.tween_method(func(c: Color) -> void: _health_label.add_theme_color_override("font_color", c),
		flash_color, color, 0.6)


## Levels without coins hide the counter.
func _on_coins_changed(collected: int, total: int) -> void:
	_coin_label.visible = total > 0
	var previous_text: String = _coin_label.text
	_coin_label.text = coin_text % [collected, total]
	var color: Color = coins_complete_color if collected >= total else coin_color
	_coin_label.add_theme_color_override("font_color", color)
	if collected > 0 and _coin_label.text != previous_text:
		_pulse(_coin_label, 1.25, 0.2)


## Only sent by levels that have a shard, so receiving it shows the line.
func _on_shard_changed(held: bool, obtained: bool) -> void:
	_shard_label.visible = level != null and level.has_shard()
	var previous_text: String = _shard_label.text
	var text: String = shard_missing_text
	var color: Color = shard_missing_color
	if obtained:
		text = shard_obtained_text
		color = shard_obtained_color
	elif held:
		text = shard_held_text
		color = shard_held_color
	_shard_label.text = text
	_shard_label.add_theme_color_override("font_color", color)
	if text != previous_text and (held or obtained):
		_pulse(_shard_label, 1.3, 0.3)


func _on_checkpoint_reached(healed: int) -> void:
	var text: String = checkpoint_text
	if healed > 0:
		text += checkpoint_healed_text % healed
	_show_notice(text, checkpoint_color)


func _on_goal_locked(coins_left: int) -> void:
	var text: String = goal_locked_text_single if coins_left == 1 else goal_locked_text % coins_left
	_show_message(text, fail_color)
	# A fresh timer for every message; only the latest one may hide it.
	var timer: SceneTreeTimer = get_tree().create_timer(goal_locked_duration, false)
	_message_hide_timer = timer
	timer.timeout.connect(func() -> void:
		if _message_hide_timer == timer and _message_label.text == text:
			_message_label.hide())


## Small text below the timer, out of the way of the ball.
func _show_notice(text: String, color: Color) -> void:
	_notice_label.text = text
	_notice_label.add_theme_color_override("font_color", color)
	_notice_label.show()
	_pulse(_notice_label, 1.4, 0.3)
	if _notice_tween != null:
		_notice_tween.kill()
	_notice_tween = create_tween()
	_notice_tween.tween_interval(notice_duration)
	_notice_tween.tween_callback(_notice_label.hide)


func _show_message(text: String, color: Color) -> void:
	_message_hide_timer = null
	_message_label.text = text
	_message_label.add_theme_color_override("font_color", color)
	_message_label.show()
	_pulse(_message_label, 1.6, 0.35)


## "SS.hh" (seconds and hundredths), e.g. 59.87.
static func format_time(seconds: float) -> String:
	var hundredths: int = floori(maxf(seconds, 0.0) * 100.0)
	return "%02d.%02d" % [hundredths / 100, hundredths % 100]


## Pops a label up to `from_scale` and eases it back to normal size.
func _pulse(label: Label, from_scale: float, duration: float) -> void:
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ONE * from_scale
	var tween: Tween = label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
