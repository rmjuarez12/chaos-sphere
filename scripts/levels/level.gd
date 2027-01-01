class_name Level
extends Node3D
## Level rules and wiring for one stage:
## - feeds the tilt controller's output to the ball's gravity,
## - starts the ball at the spawn point, after an optional opening shot and
##   intro message,
## - respawns it after it falls out,
## - reports the goal and restarts the stage,
## - runs the countdown and handles time over,
## - keeps the player's health (HP): a stage starts with what was left from the one
##   before plus clear_heal (the first one, and after a game over, with
##   max_health); falling out, time over and bumpers cost some; at 0 it's game over
##   and the stage restarts; each new checkpoint and each HealthItem gives some
##   back, once per stage start,
## - counts coins: the goal stays locked until every coin in the level has been
##   collected (collected coins stay collected through falls and time overs;
##   they only come back when the stage restarts: game over or a clear),
## - opens each SectionGate once its section's coins are collected,
## - respawns the ball at the last Checkpoint reached, until the stage restarts,
## - tracks the stage's Star Shard: optional, one per stage, and secured in
##   GameProgress only by clearing the stage while holding it, in one go: a fall
##   or time over puts it back (so it can't be grabbed, dropped off the edge,
##   and carried to the goal later),
## - in Time Attack, takes out the coins, gates, checkpoints and other
##   collectibles and shows no messages (but time_attack_dialogue as a run
##   begins), so the goal is open from the start; the
##   clock counts up from the time of the stages before and runs on through falls,
##   and only running out of HP ends the run,
## - grades each clear by its time and the HP lost on the way.
## Cross-level concerns (stage order) belong in a later global system.

## A respawn begins: the camera may first travel back (see respawn_sequence).
signal respawn_started
## The ball is back and play (re)starts.
signal ball_respawned
signal ball_fell_out
signal level_completed
## The results or the game over menu come up.
signal end_menu_shown
signal time_over
## Coin count changed (a pickup, or the reset when the stage restarts).
signal coins_changed(collected: int, total: int)
## The ball reached the goal with coins still missing; it rolls on through.
signal goal_locked(coins_left: int)
## The ball reached a checkpoint for the first time since the stage (re)started;
## `healed` = HP it gave back.
signal checkpoint_reached(healed: int)
## Shard status changed: picked up / put back this attempt, or secured.
## `obtained` = this stage's shard is already secured in GameProgress.
signal shard_changed(held: bool, obtained: bool)
## The stage was cleared while holding the shard for the first time.
signal shard_secured
## HP changed: lost, recovered, or set at a fresh start of the stage.
signal health_changed(health: int)
## A HealthItem was picked up (after health_changed); `healed` = HP it gave back.
signal health_item_collected(healed: int)
## A HealthItem was touched at full health and stays there.
signal health_item_refused
## The last HP were lost. The stage restarts after game_over_delay.
signal game_over

enum State { STARTING, INTRO, PLAYING, FALLEN, GOAL_REACHED, TIME_OVER, GAME_OVER }

@export_group("References")
@export var ball: Ball
@export var tilt_controller: TiltController
@export var camera_rig: CameraRig
## Where the ball starts and respawns. Its facing sets the initial camera heading.
@export var spawn_point: Node3D

## Opening shot, played once when the stage is loaded (not on respawns or
## restarts), before the intro message. Optional.
@export var start_sequence: StartSequence
## Camera return and ball drop on every later respawn (falls, time overs and
## restarts). Optional: without it the ball is just back.
@export var respawn_sequence: RespawnSequence
## Plays the goal celebration. If empty, the level restarts right away on goal.
@export var goal_sequence: GoalSequence
## Shown after the celebration: next stage or replay. Optional: without it the
## next stage starts by itself (or this one restarts, if there's none).
@export var results_screen: ResultsScreen
## Shown after a game over: retry or back to title. Optional: without it the
## stage restarts by itself after game_over_delay.
@export var game_over_menu: GameOverMenu
## Countdown for each attempt. Optional: without it the level has no time limit.
@export var level_timer: LevelTimer
## Message shown once when the stage is loaded (not on respawns or restarts).
## Controls and countdown wait until it's closed. Optional.
@export var intro_dialogue: DialogueBox
## Message shown at the first checkpoint reached, once per load of the stage.
## The game is paused until it's closed. Optional.
@export var checkpoint_dialogue: DialogueBox
## Takes the place of intro_dialogue in Time Attack, but not after Restart Run.
## Optional.
@export var time_attack_dialogue: DialogueBox

@export_group("Health")
## Full health: what a new run starts with, and a stage after a game over.
@export_range(1, 1000, 1) var max_health: int = 100
## HP lost by falling out.
@export_range(0, 1000, 1) var fall_damage: int = 25
## HP lost when the time runs out.
@export_range(0, 1000, 1) var time_over_damage: int = 25
## HP a retry from the pause menu costs.
@export_range(0, 1000, 1) var retry_cost: int = 25
## HP lost by every kick from a bumper.
@export_range(0, 1000, 1) var bumper_damage: int = 5
## HP lost by every cut from a scythe.
@export_range(0, 1000, 1) var scythe_damage: int = 10
## HP lost by every burn from a fire jet, or bite from a snapping plant.
@export_range(0, 1000, 1) var fire_damage: int = 10
## HP recovered at each checkpoint reached (once per stage start).
@export_range(0, 1000, 1) var checkpoint_heal: int = 25
## HP recovered for the next stage by clearing this one.
@export_range(0, 1000, 1) var clear_heal: int = 25

@export_group("Game Over")
## How long GAME OVER shows before the menu comes up.
@export_range(0.0, 30.0, 0.1, "suffix:s") var game_over_menu_delay: float = 1.0
## The same without a menu, before the stage restarts.
@export_range(0.0, 30.0, 0.1, "suffix:s") var game_over_delay: float = 3.0
## A retry goes back to the last checkpoint instead of the start, with full health.
## For long stages with a boss. The damage taken still counts for the rank.
@export var retries_from_checkpoint: bool = false

@export_group("Rank")
## Slowest clear (falls and retries included) that gets an S for time.
## 0 = only the HP lost count.
@export_range(0.0, 600.0, 0.5, "suffix:s") var s_rank_time: float = 0.0
## Slowest A and B, as multiples of the S time. Anything slower is a C.
@export_range(1.0, 5.0, 0.05) var a_rank_time_factor: float = 1.4
@export_range(1.0, 5.0, 0.05) var b_rank_time_factor: float = 2.0
## Most HP that can be lost for each grade. Recovering them doesn't undo it.
@export_range(0, 1000, 1) var s_rank_damage: int = 10
@export_range(0, 1000, 1) var a_rank_damage: int = 30
@export_range(0, 1000, 1) var b_rank_damage: int = 60

@export_group("Flow")
## Names this stage in GameProgress (which shards are obtained). Empty = the
## scene's file path; set it to keep progress if the scene file is renamed.
@export var stage_id: String = ""
## Scene loaded after the goal sequence. Leave empty to restart this level.
@export_file("*.tscn") var next_level_path: String = ""
## Button in the results that leads there.
@export var next_button_text: String = "Next Stage"
## Pause after falling out before the ball respawns (lets the fall play out on screen).
@export_range(0.0, 5.0, 0.05, "suffix:s") var fall_respawn_delay: float = 1.0
## Pause on "time over" before the ball respawns.
@export_range(0.0, 10.0, 0.05, "suffix:s") var time_over_delay: float = 2.0

## The last fall was being caught by a Chase, not falling off.
var was_caught: bool = false
var state: State = State.STARTING
var coins_collected: int = 0
var health: int = 0
## HP this run of the stage started with.
var entry_health: int = 0
## HP lost since the stage (re)started.
var damage_taken: int = 0

var _coins: Array[Coin] = []
var _health_items: Array[HealthItem] = []
var _goals: Array[Goal] = []
var shard_held: bool = false
var _shard: StarShard
var _intro_shown: bool = false
var _ball_brought_in: bool = false
var _gates: Array[SectionGate] = []
var _checkpoints: Array[Checkpoint] = []
var _active_checkpoint: Checkpoint
## Time left when the active checkpoint was reached.
var _checkpoint_time: float = 0.0
var _checkpoint_dialogue_shown: bool = false


## The level a node is somewhere inside of, or null.
static func find_around(node: Node) -> Level:
	while node != null and not node is Level:
		node = node.get_parent()
	return node as Level


func _ready() -> void:
	assert(ball != null, "Level: 'ball' is not assigned.")
	assert(tilt_controller != null, "Level: 'tilt_controller' is not assigned.")
	assert(spawn_point != null, "Level: 'spawn_point' is not assigned.")
	tilt_controller.tilt_changed.connect(_on_tilt_changed)
	ball.set_gravity_direction(tilt_controller.get_gravity_direction())

	var world: WorldData = get_world()
	if world != null and _progress() != null:
		_progress().current_world = world.id
	if is_time_attack():
		_strip_for_time_attack()

	# Any Goal / FallZone / Coin placed in the level is picked up automatically.
	for node: Node in find_children("*", "Area3D", true, false):
		if node.is_queued_for_deletion():
			continue
		if node is Goal:
			(node as Goal).goal_reached.connect(_on_goal_reached)
			_goals.append(node as Goal)
		elif node is FallZone:
			(node as FallZone).ball_fell.connect(_on_ball_fell.bind(node is Chase))
		elif node is ScytheBlades:
			(node as ScytheBlades).cut.connect(_on_cut)
		elif node is FireJet:
			(node as FireJet).burned.connect(_on_burned)
		elif node is SnappingPlant:
			(node as SnappingPlant).bitten.connect(_on_burned)
		elif node is Coin:
			(node as Coin).collected.connect(_on_coin_collected)
			_coins.append(node as Coin)
		elif node is HealthItem:
			(node as HealthItem).collected.connect(_on_health_item_collected)
			(node as HealthItem).refused.connect(health_item_refused.emit)
			_health_items.append(node as HealthItem)
		elif node is Checkpoint:
			(node as Checkpoint).reached.connect(_on_checkpoint_reached)
			_checkpoints.append(node as Checkpoint)
		elif node is StarShard:
			if _shard != null:
				push_warning("Level: more than one Star Shard in '%s'; only '%s' counts."
					% [get_stage_id(), _shard.name])
				continue
			_shard = node as StarShard
			_shard.collected.connect(_on_shard_collected)
	for node: Node in find_children("*", "StaticBody3D", true, false):
		if node.is_queued_for_deletion():
			continue
		if node is SectionGate:
			_gates.append(node as SectionGate)
		elif node is Bumper:
			(node as Bumper).bumped.connect(_on_bumped)
		elif node is LavaFall:
			(node as LavaFall).burned.connect(_on_burned)
		elif node is FortressCannon:
			(node as FortressCannon).struck.connect(_on_burned)
		elif node is BladeStatue:
			(node as BladeStatue).struck.connect(_on_burned)
	for node: Node in find_children("*", "AnimatableBody3D", true, false):
		if node is LavaLift and not node.is_queued_for_deletion():
			(node as LavaLift).burned.connect(_on_burned)
		elif node is ChessPiece:
			(node as ChessPiece).struck.connect(_on_burned)
	for node: Node in find_children("*", "BoulderRun", true, false):
		(node as BoulderRun).struck.connect(_on_burned)
	for node: Node in find_children("*", "LavaGolem", true, false):
		(node as LavaGolem).struck.connect(_on_burned)
	for node: Node in find_children("*", "TreeSerpent", true, false):
		(node as TreeSerpent).struck.connect(_on_burned)
	for node: Node in find_children("*", "Warden", true, false):
		(node as Warden).struck.connect(_on_burned)
		(node as Warden).grazed.connect(_on_bumped)
	_reset_coins()
	_reset_shard()
	_set_entry_health(get_first_health())

	if level_timer != null:
		level_timer.expired.connect(_on_time_expired)

	if start_sequence != null:
		start_sequence.prepare(ball, camera_rig, spawn_point.global_transform)
	respawn_ball.call_deferred()


func is_time_attack() -> bool:
	var progress: PlayerProgress = _progress()
	return progress != null and progress.is_time_attack


func _strip_for_time_attack() -> void:
	intro_dialogue = null if _progress().is_run_restarted else time_attack_dialogue
	checkpoint_dialogue = null
	for node: Node in find_children("*", "CollisionObject3D", true, false):
		if node is Collectible or node is StarShard or node is SectionGate or node is Checkpoint:
			node.queue_free()
	if level_timer != null:
		level_timer.count_up_from(_progress().get_run_time())


## Puts the ball back at the last checkpoint (or the spawn point), levels the stage and snaps the camera.
## Collected coins stay collected, but the shard goes back (it has to be
## carried to the goal in a single attempt); restart_stage() is the full reset.
func respawn_ball() -> void:
	state = State.STARTING
	respawn_started.emit()
	_reset_shard()
	tilt_controller.reset_tilt()
	var respawn_at: Transform3D = spawn_point.global_transform
	var respawn_time: float = level_timer.time_limit if level_timer != null else 0.0
	if _active_checkpoint != null:
		respawn_at = _active_checkpoint.get_respawn_transform(ball.ball_radius)
		respawn_time = minf(maxf(_checkpoint_time, _active_checkpoint.min_time), respawn_time)
	if level_timer != null:
		level_timer.reset(respawn_time)
	await _bring_ball_to(respawn_at)
	if intro_dialogue != null and not _intro_shown:
		await _play_intro()
	state = State.PLAYING
	if level_timer != null:
		level_timer.start()
	ball_respawned.emit()


## Puts the ball and camera at the given pose: with the opening shot the first
## time, then with the respawn transition; instantly if the stage has neither.
func _bring_ball_to(respawn_at: Transform3D) -> void:
	var is_first: bool = not _ball_brought_in
	_ball_brought_in = true
	tilt_controller.input_enabled = false
	if not is_first and respawn_sequence != null and camera_rig != null:
		await respawn_sequence.play(ball, camera_rig, respawn_at)
	else:
		ball.reset_to(respawn_at)
		await ball.teleported
		if is_first and start_sequence != null:
			await start_sequence.play(ball, camera_rig, respawn_at)
		elif camera_rig != null:
			camera_rig.snap_to_target(respawn_at.basis.get_euler().y)
	tilt_controller.input_enabled = true


## The ball just sits at the spawn point (its floor should be flat) meanwhile.
func _play_intro() -> void:
	_intro_shown = true
	state = State.INTRO
	tilt_controller.input_enabled = false
	intro_dialogue.open()
	await intro_dialogue.closed
	tilt_controller.input_enabled = true


func _on_checkpoint_reached(checkpoint: Checkpoint) -> void:
	_active_checkpoint = checkpoint
	if level_timer != null:
		_checkpoint_time = level_timer.time_remaining
	print("Level: checkpoint reached")
	checkpoint_reached.emit(_heal(checkpoint_heal))
	if checkpoint_dialogue != null and not _checkpoint_dialogue_shown:
		_play_checkpoint_dialogue.call_deferred()


## Pauses everything, so the ball rolls on exactly as it was afterwards.
func _play_checkpoint_dialogue() -> void:
	_checkpoint_dialogue_shown = true
	checkpoint_dialogue.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	checkpoint_dialogue.open()
	await checkpoint_dialogue.closed
	get_tree().paused = false


func _on_tilt_changed(tilt_basis: Basis) -> void:
	ball.set_gravity_direction(tilt_basis * Vector3.DOWN)


func _on_ball_fell(_fallen_ball: Ball, is_caught: bool = false) -> void:
	if state != State.PLAYING:
		return
	was_caught = is_caught
	_fall_out(fall_damage)


## The ball falls out where that costs everything (a boss fight): game over.
func fall_out_for_good() -> void:
	was_caught = false
	_fall_out(health)


func _fall_out(damage: int) -> void:
	if state != State.PLAYING:
		return
	state = State.FALLEN
	_stop_timer_for_respawn()
	print("Level: ball fell out")
	ball_fell_out.emit()
	_lose_attempt(damage, fall_respawn_delay)


func get_stage_id() -> String:
	return stage_id if not stage_id.is_empty() else scene_file_path


## The world this stage is part of, or null.
func get_world() -> WorldData:
	return WorldCatalog.find_with_stage(get_stage_id())


func has_shard() -> bool:
	return _shard != null


## True once this stage's shard has been secured (in any earlier clear).
func is_shard_obtained() -> bool:
	var progress: PlayerProgress = _progress()
	return progress != null and progress.has_shard(get_stage_id())


func _on_shard_collected(_picked: StarShard) -> void:
	shard_held = true
	shard_changed.emit(shard_held, is_shard_obtained())


## Each attempt puts the shard back in place (as a ghost if obtained).
func _reset_shard() -> void:
	shard_held = false
	if _shard == null:
		return
	_shard.reset()
	_shard.set_ghost(is_shard_obtained())
	shard_changed.emit(shard_held, is_shard_obtained())


func _secure_shard() -> void:
	if not shard_held:
		return
	var progress: PlayerProgress = _progress()
	if progress != null and progress.mark_shard_obtained(get_stage_id()):
		print("Level: Star Shard secured")
		shard_secured.emit()
	shard_changed.emit(shard_held, is_shard_obtained())


## The GameProgress autoload, or null if the project doesn't have it.
func _progress() -> PlayerProgress:
	return get_node_or_null(^"/root/GameProgress") as PlayerProgress


func get_coins_total() -> int:
	return _coins.size()


func get_coins_left() -> int:
	return _coins.size() - coins_collected


func _on_coin_collected(_coin: Collectible) -> void:
	coins_collected += 1
	_update_goal_locks()
	_update_gates()
	coins_changed.emit(coins_collected, _coins.size())


## Each stage start puts every coin back in place.
func _reset_coins() -> void:
	for coin: Coin in _coins:
		coin.reset()
	coins_collected = 0
	_update_goal_locks()
	_update_gates()
	coins_changed.emit(coins_collected, _coins.size())


func _update_goal_locks() -> void:
	var coins_left: int = get_coins_left()
	for goal: Goal in _goals:
		goal.set_locked(coins_left > 0, coins_left)


func _update_gates() -> void:
	for gate: SectionGate in _gates:
		var coins_left: int = 0
		for coin: Coin in _coins:
			if gate.needs(coin) and not coin.is_collected:
				coins_left += 1
		gate.set_coins_left(coins_left)
	# A power can carry the ball past a closed gate. Saving its place there would
	# leave the coins behind for good, so the checkpoints after a closed gate
	# (further down in the scene tree) don't count yet.
	for checkpoint: Checkpoint in _checkpoints:
		checkpoint.is_locked = _gates.any(func(gate: SectionGate) -> bool:
			return not gate.is_open and checkpoint.is_greater_than(gate))


func _on_goal_reached(_scoring_ball: Ball) -> void:
	if state != State.PLAYING:
		return
	if get_coins_left() > 0:
		print("Level: goal locked, %d coin(s) left" % get_coins_left())
		goal_locked.emit(get_coins_left())
		return
	state = State.GOAL_REACHED
	_stop_timer()
	print("Level: goal reached")
	var results: StageResults = _record_clear()
	level_completed.emit()
	if goal_sequence != null:
		await goal_sequence.play(ball, camera_rig, tilt_controller)
	if results_screen != null:
		end_menu_shown.emit()
		match await results_screen.ask(results):
			ResultsScreen.Choice.REPLAY:
				results_screen.close()
				# As if it had just been entered: HP recovered on the way don't add up.
				restart_stage(entry_health)
				return
			ResultsScreen.Choice.BACK_TO_TITLE:
				go_to_title()
				return
	if not next_level_path.is_empty():
		if not _is_last_stage():
			ScreenTransition.go_to(self, next_level_path)
			return
		ScreenTransition.go_to(self, _get_ending_path(), ScreenTransition.Style.PANELS)
		return
	restart_stage(mini(health + clear_heal, max_health))


func _is_last_stage() -> bool:
	return next_level_path == EndingScreen.SCENE_PATH


func _get_ending_path() -> String:
	if is_time_attack():
		return TimeAttackEnding.RUN_SCENE_PATH
	var world: WorldData = get_world()
	return world.story_path if world != null and not world.story_path.is_empty() else next_level_path


## Stores what this clear earned and sums it up.
func _record_clear() -> StageResults:
	var results := StageResults.new()
	var next_health: int = mini(health + clear_heal, max_health)
	results.health = health
	results.health_bonus = next_health - health
	results.replay_health = entry_health
	results.has_next_stage = not next_level_path.is_empty()
	results.next_text = next_button_text
	var had_shard: bool = is_shard_obtained()
	var had_time_attack: bool = _is_time_attack_unlocked()
	_secure_shard()
	results.has_unlocked_time_attack = not had_time_attack and _is_time_attack_unlocked()
	if has_shard():
		if is_shard_obtained():
			results.shard = StageResults.Shard.OBTAINED if had_shard else StageResults.Shard.NEW
		else:
			results.shard = StageResults.Shard.MISSED
	var progress: PlayerProgress = _progress()
	if progress != null:
		progress.carried_health = next_health
	if is_time_attack():
		# Without the coins it's a different game: only the run's own times count.
		results.damage = damage_taken
		results.time = level_timer.elapsed_time if level_timer != null else 0.0
		progress.record_run_time(get_stage_id(), results.time)
		results.run_time = progress.get_run_time()
		if _is_last_stage():
			progress.finish_run()
		return results
	if level_timer != null:
		results.time = level_timer.elapsed_time
		results.best_time = results.time
		if progress != null:
			var earlier_best: float = progress.get_best_time(get_stage_id())
			results.is_new_best = earlier_best >= 0.0 and results.time < earlier_best
			progress.record_time(get_stage_id(), results.time)
			results.best_time = progress.get_best_time(get_stage_id())
	_grade(results)
	return results


func _is_time_attack_unlocked() -> bool:
	var world: WorldData = get_world()
	return world != null and WorldCatalog.is_time_attack_unlocked(world, _progress())


func _grade(results: StageResults) -> void:
	results.damage = damage_taken
	results.damage_grade = StageRank.rate(damage_taken, s_rank_damage, a_rank_damage, b_rank_damage)
	if results.time >= 0.0 and s_rank_time > 0.0:
		results.time_grade = StageRank.rate(results.time, s_rank_time,
			s_rank_time * a_rank_time_factor, s_rank_time * b_rank_time_factor)
	results.rank = StageRank.combine(results.time_grade, results.damage_grade)
	results.best_rank = results.rank
	var progress: PlayerProgress = _progress()
	if progress != null:
		var earlier_best: StageRank.Grade = progress.get_best_rank(get_stage_id())
		results.is_new_best_rank = earlier_best != StageRank.Grade.NONE and results.rank > earlier_best
		progress.record_rank(get_stage_id(), results.rank)
		results.best_rank = progress.get_best_rank(get_stage_id())


func _on_time_expired() -> void:
	if state != State.PLAYING:
		return
	state = State.TIME_OVER
	print("Level: time over")
	tilt_controller.input_enabled = false
	tilt_controller.reset_tilt()
	ball.hold_still()
	time_over.emit()
	_lose_attempt(time_over_damage, time_over_delay)


## True while the player is in control (not during respawns, messages or the goal).
func can_pause() -> bool:
	return state == State.PLAYING and not get_tree().paused


## Retrying costs HP, so it takes some to spare: it never ends the game.
func can_retry() -> bool:
	return health > retry_cost


func has_reached_checkpoint() -> bool:
	return _active_checkpoint != null


## The player goes back to the last checkpoint (or the start) for some HP,
## e.g. for a missed coin. Same as a fall: coins stay, the shard goes back.
func retry_from_checkpoint() -> void:
	if state != State.PLAYING or not can_retry():
		return
	_stop_timer_for_respawn()
	_lose_health(retry_cost)
	respawn_ball()


## The player gives up on this run of the stage: as if it had just been entered,
## with the HP it was entered with, like a replay.
func restart_from_menu() -> void:
	if state != State.PLAYING:
		return
	_stop_timer()
	if is_time_attack():
		restart_run()
		return
	restart_stage(entry_health)


## Time Attack: back to the world's first stage, with full health and the clock at zero.
## Starting just this stage over would be a way to undo lost time.
func restart_run() -> void:
	_progress().start_new_run()
	_progress().is_run_restarted = true
	ScreenTransition.go_to(self, WorldCatalog.find(_progress().current_world).stages[0].scene_path)


## Leaves the stage; the run ends here.
func go_to_title() -> void:
	ScreenTransition.go_to(self, TitleScreen.SCENE_PATH)


## Starts the stage over from scratch with the given HP: coins, health items and
## shard back, gates closed and no checkpoint.
func restart_stage(with_health: int) -> void:
	_active_checkpoint = null
	for checkpoint: Checkpoint in _checkpoints:
		checkpoint.reset()
	_reset_coins()
	for item: HealthItem in _health_items:
		item.reset()
	if level_timer != null:
		level_timer.reset_elapsed()
	_set_entry_health(with_health)
	respawn_ball()  # also puts the shard back


## HP this stage starts with when it loads.
func get_first_health() -> int:
	var progress: PlayerProgress = _progress()
	if progress == null or progress.carried_health <= 0:
		return max_health
	return mini(progress.carried_health, max_health)


func _set_entry_health(amount: int) -> void:
	entry_health = amount
	damage_taken = 0
	_set_health(amount)


func _set_health(amount: int) -> void:
	health = clampi(amount, 0, max_health)
	for item: HealthItem in _health_items:
		item.is_usable = health < max_health
	health_changed.emit(health)


func _lose_health(amount: int) -> void:
	damage_taken += amount
	_set_health(health - amount)


## Returns the HP really recovered: never above max_health.
func _heal(amount: int) -> int:
	var before: int = health
	if amount > 0:
		_set_health(health + amount)
	return health - before


func _on_health_item_collected(item: Collectible) -> void:
	print("Level: health item")
	health_item_collected.emit(_heal((item as HealthItem).heal_amount))


func _on_bumped(_bumped_ball: Ball) -> void:
	_take_hit_damage(bumper_damage)


func _on_cut(_cut_ball: Ball) -> void:
	_take_hit_damage(scythe_damage)


func _on_burned(_burned_ball: Ball) -> void:
	_take_hit_damage(fire_damage)


## HP lost to a hit that lets play go on, unless it takes the last of it.
func _take_hit_damage(damage: int) -> void:
	if state != State.PLAYING or damage <= 0:
		return
	_lose_health(damage)
	if health <= 0:
		_end_game()


## Takes the HP now (so the HUD updates with the fall / time over message), then
## after `delay` either respawns the ball or, with none left, ends the game.
func _lose_attempt(damage: int, delay: float) -> void:
	_lose_health(damage)
	await get_tree().create_timer(delay, false, true).timeout
	if health > 0:
		respawn_ball()
	else:
		_end_game()


func _end_game() -> void:
	state = State.GAME_OVER
	_stop_timer()
	print("Level: game over")
	tilt_controller.input_enabled = false
	tilt_controller.reset_tilt()
	ball.hold_still()
	game_over.emit()
	if game_over_menu == null:
		await get_tree().create_timer(game_over_delay, false, true).timeout
	else:
		await get_tree().create_timer(game_over_menu_delay, false, true).timeout
		end_menu_shown.emit()
		if await game_over_menu.ask(max_health, is_time_attack(), _can_retry_from_checkpoint()) == GameOverMenu.Choice.BACK_TO_TITLE:
			go_to_title()
			return
		if is_time_attack():
			restart_run()
			return
		game_over_menu.close()
	if _can_retry_from_checkpoint():
		_set_health(max_health)
		respawn_ball()
		return
	restart_stage(max_health)


func _can_retry_from_checkpoint() -> bool:
	return retries_from_checkpoint and has_reached_checkpoint()


func _stop_timer() -> void:
	if level_timer != null:
		level_timer.stop()


## In Time Attack the time a respawn takes counts too.
func _stop_timer_for_respawn() -> void:
	if not is_time_attack():
		_stop_timer()
