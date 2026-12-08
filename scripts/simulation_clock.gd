extends Node
class_name SimulationClock

signal time_changed(day: int, hour: float)
signal speed_changed(speed: float)
signal tick_advanced(tick: int, step_seconds: float)

const SECONDS_PER_GAME_DAY: float = 240.0
const TICK_SECONDS: float = 0.25
const SPEEDS: Array[float] = [0.0, 1.0, 2.0, 4.0]

@export_range(0.0, 24.0, 0.25) var starting_hour: float = 6.0
@export_range(10.0, 1200.0, 10.0) var seconds_per_game_day: float = SECONDS_PER_GAME_DAY

var _tick: int = 0
var _pending_seconds: float = 0.0
var _resume_speed_index: int = 1
var speed_index: int = 1
var speed: float = 1.0

var elapsed_game_seconds: float:
	get:
		return _tick * TICK_SECONDS + _pending_seconds

var tick_fraction: float:
	get:
		return clampf(_pending_seconds / TICK_SECONDS, 0.0, 1.0)

var _calendar_hours: float:
	get:
		return starting_hour + elapsed_game_seconds * 24.0 / seconds_per_game_day

var day: int:
	get:
		return floori(_calendar_hours / 24.0) + 1

var hour: float:
	get:
		return fposmod(_calendar_hours, 24.0)

func _process(delta: float) -> void:
	if speed <= 0.0:
		return
	_pending_seconds += delta * speed
	while _pending_seconds >= TICK_SECONDS and not is_paused():
		_pending_seconds -= TICK_SECONDS
		_tick += 1
		tick_advanced.emit(_tick, TICK_SECONDS)
	time_changed.emit(day, hour)

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE:
			toggle_pause()
		KEY_1:
			set_speed_index(1)
		KEY_2:
			set_speed_index(2)
		KEY_3:
			set_speed_index(3)
		_:
			return
	get_viewport().set_input_as_handled()

func toggle_pause() -> void:
	set_speed_index(_resume_speed_index if is_paused() else 0)

func checkpoint_state() -> Dictionary:
	return {
		"tick": _tick,
		"pending_seconds": _pending_seconds,
		"speed_index": speed_index,
		"resume_speed_index": _resume_speed_index,
		"starting_hour": starting_hour,
		"day_length": seconds_per_game_day,
	}

func restore_checkpoint(state: Dictionary) -> void:
	_tick = state["tick"]
	_pending_seconds = state["pending_seconds"]
	_resume_speed_index = state["resume_speed_index"]
	starting_hour = state["starting_hour"]
	seconds_per_game_day = state["day_length"]
	set_speed_index(state["speed_index"])

func set_speed_index(index: int) -> void:
	speed_index = clampi(index, 0, SPEEDS.size() - 1)
	if speed_index > 0:
		_resume_speed_index = speed_index
	speed = SPEEDS[speed_index]
	speed_changed.emit(speed)
	time_changed.emit(day, hour)

func get_clock_text() -> String:
	var clock_hour: int = floori(hour)
	var minute: int = floori((hour - clock_hour) * 60.0)
	return "Day %d  ·  %02d:%02d" % [day, clock_hour, minute]

func get_speed_text() -> String:
	return "Paused" if is_paused() else "%d×" % int(speed)

func is_paused() -> bool:
	return speed <= 0.0
