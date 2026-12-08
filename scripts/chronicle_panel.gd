extends Control

const CampView = preload("res://scripts/camp_view.gd")
const MINUTES_PER_DAY: int = 1440

@export var camp_path: NodePath
@export var clock_path: NodePath

@onready var _camp: CampView = get_node(camp_path)
@onready var _clock: SimulationClock = get_node(clock_path)
@onready var _toggle: Button = $Toggle
@onready var _panel: PanelContainer = $Panel
@onready var _close: Button = $Panel/Margin/Stack/Header/Close
@onready var _entries: RichTextLabel = $Panel/Margin/Stack/Entries

var _displayed_count: int = 0

func _ready() -> void:
	_toggle.pressed.connect(_toggle_chronicle)
	_close.pressed.connect(_toggle_chronicle)
	_camp.updated.connect(_refresh)
	_camp.checkpoint_loaded.connect(_on_checkpoint_loaded)

func _on_checkpoint_loaded() -> void:
	_entries.clear()
	_displayed_count = 0
	if _panel.visible:
		_refresh()
		_scroll_to_latest.call_deferred()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed() and event.keycode == KEY_C:
		_toggle_chronicle()
		get_viewport().set_input_as_handled()

func _toggle_chronicle() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		_refresh()
		_scroll_to_latest.call_deferred()

func _refresh() -> void:
	if not _panel.visible:
		return
	var history := _camp.simulation.chronicle
	if history.size() == _displayed_count:
		return

	var scroll := _entries.get_v_scroll_bar()
	var was_at_end: bool = scroll.value + scroll.page >= scroll.max_value - 2.0
	for index: int in range(_displayed_count, history.size()):
		var entry := history[index]
		if index > 0:
			_entries.add_text("\n\n")
		_entries.push_color(Color("#d4b77e"))
		_entries.add_text(_time_text(entry.at_seconds) + "\n")
		_entries.pop()
		_entries.push_bold()
		_entries.add_text(entry.title + "\n")
		_entries.pop()
		_entries.add_text(entry.detail)
	_displayed_count = history.size()
	if was_at_end:
		_scroll_to_latest.call_deferred()

func _scroll_to_latest() -> void:
	var scroll := _entries.get_v_scroll_bar()
	scroll.value = scroll.max_value

func _time_text(elapsed: float) -> String:
	var total_minutes: int = floori(_clock.starting_hour * 60.0 + elapsed * MINUTES_PER_DAY / _clock.seconds_per_game_day)
	var minute_of_day: int = total_minutes % MINUTES_PER_DAY
	return "Day %d · %02d:%02d" % [
		floori(float(total_minutes) / MINUTES_PER_DAY) + 1,
		floori(float(minute_of_day) / 60.0),
		minute_of_day % 60,
	]
