extends Control

const CampView = preload("res://scripts/camp_view.gd")
const CampSimulation = preload("res://scripts/camp_simulation.gd")
const CampCheckpoint = preload("res://scripts/camp_checkpoint.gd")

@export var camp_path: NodePath
@export var clock_path: NodePath
@export var debug_panel_path: NodePath
@export var camera_path: NodePath

@onready var _camp: CampView = get_node(camp_path)
@onready var _clock: SimulationClock = get_node(clock_path)
@onready var _debug_panel: Control = get_node(debug_panel_path)
@onready var _camera: RTSCamera = get_node(camera_path)
@onready var _hud: PanelContainer = $HUD
@onready var _debug_toggle: Button = $SessionControls/DebugToggle
@onready var _save: Button = $SessionControls/Save
@onready var _load: Button = $SessionControls/Load
@onready var _checkpoint_status: Label = $SessionControls/Status
@onready var _progress: Label = $HUD/Margin/Stack/Progress
@onready var _supplies: Label = $HUD/Margin/Stack/Supplies
@onready var _weather: Label = $HUD/Margin/Stack/Weather
@onready var _replenish: Button = $HUD/Margin/Stack/Replenish
@onready var _rain: Button = $HUD/Margin/Stack/Rain
@onready var _pause: Button = $HUD/Margin/Stack/Time/Pause
@onready var _speed_display: Label = $HUD/Margin/Stack/Time/Speed
@onready var _show_recap: Button = $HUD/Margin/Stack/ShowRecap
@onready var _recap: PanelContainer = $Recap
@onready var _findings: Label = $Recap/Margin/Stack/Findings
@onready var _continue: Button = $Recap/Margin/Stack/Continue

var _recap_seen: bool = false

func _ready() -> void:
	_debug_toggle.pressed.connect(_toggle_debug)
	_replenish.pressed.connect(_camp.replenish_berries)
	_rain.pressed.connect(_camp.bring_rain)
	_pause.pressed.connect(_clock.toggle_pause)
	$HUD/Margin/Stack/Time/Normal.pressed.connect(_clock.set_speed_index.bind(1))
	$HUD/Margin/Stack/Time/Fast.pressed.connect(_clock.set_speed_index.bind(2))
	$HUD/Margin/Stack/Time/Faster.pressed.connect(_clock.set_speed_index.bind(3))
	_show_recap.pressed.connect(_open_recap)
	_continue.pressed.connect(_close_recap)
	_save.pressed.connect(_save_checkpoint)
	_load.pressed.connect(_load_checkpoint)
	_load.disabled = not CampCheckpoint.exists()
	_clock.speed_changed.connect(_on_speed_changed)
	_camp.updated.connect(_refresh)
	_camp.checkpoint_loaded.connect(_on_checkpoint_loaded)
	_on_speed_changed(_clock.speed)
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_toggle_debug()
		get_viewport().set_input_as_handled()

func _toggle_debug() -> void:
	_debug_panel.visible = not _debug_panel.visible
	_hud.visible = not _debug_panel.visible
	_debug_toggle.text = "Hide debug (F3)" if _debug_panel.visible else "Debug (F3)"

func _save_checkpoint() -> void:
	var result: Error = CampCheckpoint.save(_camp.simulation, _clock.checkpoint_state(), _camera.checkpoint_state())
	if result == OK:
		_checkpoint_status.text = "Saved · %s" % _clock.get_clock_text()
	else:
		_checkpoint_status.text = "Save failed: %s" % error_string(result)
	_load.disabled = not CampCheckpoint.exists()

func _load_checkpoint() -> void:
	var saved := CampCheckpoint.load_saved()
	if saved.has("error"):
		_checkpoint_status.text = saved["error"]
		_load.disabled = not CampCheckpoint.exists()
		return
	_camera.restore_checkpoint(saved["camera"])
	_camp.restore_checkpoint(saved["simulation"], saved["clock"])
	_checkpoint_status.text = "Loaded · %s" % _clock.get_clock_text()

func _on_checkpoint_loaded() -> void:
	var sim: CampSimulation = _camp.simulation
	_recap_seen = not sim.scenario_summary.is_empty()
	_recap.hide()
	if sim.scenario_recap_pending:
		_open_recap()

func _on_speed_changed(_speed: float) -> void:
	_pause.text = "Resume" if _clock.is_paused() else "Pause"
	_speed_display.text = _clock.get_speed_text()

func _refresh() -> void:
	var sim: CampSimulation = _camp.simulation
	var complete: bool = not sim.scenario_summary.is_empty()
	var finished_spells: int = sim.dry_spell_number - int(sim.dry_spell_active)
	_progress.text = "Scenario complete" if complete else "Guide both camps through three dry spells\n%d of %d dry spells complete" % [
		finished_spells, CampSimulation.SCENARIO_DRY_SPELLS,
	]
	_supplies.text = "Stored food · Home %d · Neighbors %d" % [sim.food, sim.neighbor.food]
	if sim.dry_spell_active:
		_weather.text = "Dry spell %d · %ds left" % [sim.dry_spell_number, ceili(sim.dry_spell_ends_at - sim.elapsed_seconds)]
		_weather.text += "\nOne intervention available" if sim.can_bring_rain() else "\nIntervention used this spell"
	else:
		_weather.text = "Next dry spell in %ds" % ceili(sim.next_dry_spell_start - sim.elapsed_seconds)
	_replenish.disabled = not sim.can_replenish_berries()
	_rain.disabled = not sim.can_bring_rain()
	_show_recap.visible = complete

	if complete and not _recap_seen:
		_recap_seen = true
		_clock.set_speed_index(0)
		_open_recap()

func _open_recap() -> void:
	_findings.text = "\n\n".join(_camp.simulation.scenario_summary)
	_continue.text = "Continue in sandbox" if _camp.simulation.scenario_recap_pending else "Close recap"
	_recap.show()

func _close_recap() -> void:
	_recap.hide()
	if _camp.simulation.scenario_recap_pending:
		_camp.simulation.scenario_recap_pending = false
		if _clock.is_paused():
			_clock.toggle_pause()
