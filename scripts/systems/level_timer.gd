class_name LevelTimer
extends Node
## Countdown for one attempt at a level, or a clock that counts up and never
## expires (see count_up_from).
##
## Knows nothing about the HUD, music or the level rules. Consumers listen to:
##   time_changed  -> e.g. the HUD readout
##   state_changed -> e.g. timer colour now, music tempo/track later
##   expired       -> the level decides what "time over" means

## The time to show: what is left, or what has passed when counting up.
signal time_changed(time: float)
signal state_changed(new_state: State)
signal expired

enum State {
	NORMAL,   ## Plenty of time left.
	WARNING,  ## At or below warning_threshold seconds.
	EXPIRED,  ## Reached zero.
}

## Seconds available per attempt.
@export_range(1.0, 600.0, 1.0, "suffix:s") var time_limit: float = 60.0
## Remaining time at which the timer enters the WARNING state.
@export_range(0.0, 600.0, 0.5, "suffix:s") var warning_threshold: float = 10.0

var time_remaining: float = 0.0
## Total time the clock has run. Unlike time_remaining, reset() doesn't touch it,
## so it adds up over falls and retries.
var elapsed_time: float = 0.0
var state: State = State.NORMAL
var is_running: bool = false
var counts_up: bool = false

## Where counting up began.
var _start_time: float = 0.0


func _ready() -> void:
	reset()


## Counts up from here on, without a limit: a refill or a respawn no longer
## changes it.
func count_up_from(start_time: float) -> void:
	counts_up = true
	_start_time = start_time
	_set_state(State.NORMAL)
	time_changed.emit(get_shown_time())


func get_shown_time() -> float:
	return _start_time + elapsed_time if counts_up else time_remaining


## Refills the timer (stopped), to time_limit unless another time is given.
func reset(to_time: float = time_limit) -> void:
	if counts_up:
		return
	is_running = false
	time_remaining = to_time
	time_changed.emit(time_remaining)
	_set_state(_state_for(time_remaining))


func reset_elapsed() -> void:
	elapsed_time = 0.0


func start() -> void:
	if state != State.EXPIRED:
		is_running = true


## Pauses the countdown (goal, fall-out, ...). time_remaining is kept.
func stop() -> void:
	is_running = false


func _physics_process(delta: float) -> void:
	if not is_running:
		return
	if counts_up:
		elapsed_time += delta
		time_changed.emit(get_shown_time())
		return
	elapsed_time += minf(delta, time_remaining)
	time_remaining = maxf(time_remaining - delta, 0.0)
	time_changed.emit(time_remaining)
	_set_state(_state_for(time_remaining))
	if state == State.EXPIRED:
		is_running = false
		expired.emit()


func _state_for(remaining: float) -> State:
	if remaining <= 0.0:
		return State.EXPIRED
	if remaining <= warning_threshold:
		return State.WARNING
	return State.NORMAL


func _set_state(new_state: State) -> void:
	if new_state == state:
		return
	state = new_state
	state_changed.emit(state)
