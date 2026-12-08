extends PanelContainer

const CampView = preload("res://scripts/camp_view.gd")
const CampSimulation = preload("res://scripts/camp_simulation.gd")

@onready var clock_label: Label = $Margin/Stack/ClockLabel
@onready var speed_label: Label = $Margin/Stack/SpeedLabel
@onready var weather_label: Label = $Margin/Stack/WeatherLabel
@onready var garden_label: Label = $Margin/Stack/GardenLabel
@onready var camp_summary: Label = $Margin/Stack/CampSummary
@onready var camp_label: Label = $Margin/Stack/VillagerScroll/CampLabel
@onready var replenish_button: Button = $Margin/Stack/ReplenishButton
@onready var rain_button: Button = $Margin/Stack/RainButton
@onready var pause_regrowth: CheckBox = $Margin/Stack/PauseRegrowth
@onready var miracle_label: Label = $Margin/Stack/MiracleLabel
@onready var simulation_clock: SimulationClock = %SimulationClock
@onready var camp: CampView = %Camp

func _ready() -> void:
	simulation_clock.time_changed.connect(_on_time_changed)
	simulation_clock.speed_changed.connect(_on_speed_changed)
	camp.updated.connect(_refresh_camp)
	camp.checkpoint_loaded.connect(_on_checkpoint_loaded)
	replenish_button.pressed.connect(camp.replenish_berries)
	rain_button.pressed.connect(camp.bring_rain)
	pause_regrowth.toggled.connect(_on_pause_regrowth_toggled)
	_on_time_changed(simulation_clock.day, simulation_clock.hour)
	_on_speed_changed(simulation_clock.speed)
	_refresh_camp()

func _on_checkpoint_loaded() -> void:
	pause_regrowth.set_pressed_no_signal(not camp.simulation.berry_regrowth_enabled)
	miracle_label.text = "No miracles yet"

func _on_pause_regrowth_toggled(paused: bool) -> void:
	camp.simulation.berry_regrowth_enabled = not paused

func _on_time_changed(day: int, hour: float) -> void:
	clock_label.text = "Day %d  ·  %02d:%02d" % [day, floori(hour), floori((hour - floori(hour)) * 60.0)]

func _on_speed_changed(_speed: float) -> void:
	speed_label.text = "Simulation: " + simulation_clock.get_speed_text()

func _refresh_camp() -> void:
	var sim: CampSimulation = camp.simulation
	camp_summary.text = "\n".join(PackedStringArray([
		"Food stored at camp: %d" % sim.food,
		"Gather below %d  ·  Early checks below %d" % [CampSimulation.PANTRY_TARGET, CampSimulation.EARLY_CHECK_PANTRY_TARGET],
		"Near berries: %d/%d  ·  Far berries: %d/%d" % [
			sim.berries, CampSimulation.MAX_BERRIES, sim.far_patch_berries, CampSimulation.FAR_PATCH_CAPACITY,
		],
	]))
	var lines := PackedStringArray()
	for villager: CampSimulation.Villager in sim.villagers:
		if not lines.is_empty():
			lines.append("")
		lines.append("%s  ·  %s\nHunger %d%%  ·  Fatigue %d%%\nMiracles seen: %d  ·  Camp food last seen: %d" % [
			villager.display_name,
			sim.activity_text(villager),
			roundi(villager.hunger * 100.0),
			roundi(villager.fatigue * 100.0),
			villager.witnessed_miracles.size(),
			villager.last_seen_camp_food,
		])
		var heard_text: String = "Miracle stories heard: %d" % villager.heard_miracles.size()
		if not villager.last_storyteller.is_empty():
			heard_text += "  ·  Last told by %s" % villager.last_storyteller
		lines.append(heard_text)
		var warning_text: String = "Empty trip stories heard: %d" % villager.warnings_heard
		if not villager.last_warning_from.is_empty():
			warning_text += "  ·  Last from %s" % villager.last_warning_from
		lines.append(warning_text)
		lines.append("Early checks: %s  ·  Patch confidence: %d" % [
			"On" if villager.checks_patch_early() else "Off",
			villager.patch_confidence,
		])
		lines.append("Early trips: Found %d / Empty %d" % [
			villager.fruitful_checks,
			villager.empty_checks,
		])
	camp_label.text = "\n".join(lines)
	replenish_button.disabled = not sim.can_replenish_berries()
	rain_button.disabled = not sim.can_bring_rain()
	_refresh_weather(sim)
	_refresh_garden(sim)
	if not sim.miracle_history.is_empty():
		var latest := sim.miracle_history[sim.miracle_history.size() - 1]
		var witnesses: String = ", ".join(latest.witnesses) if not latest.witnesses.is_empty() else "No one nearby"
		miracle_label.text = "Last miracle: +%d berries\nWitnesses: %s" % [latest.berries_restored, witnesses]

func _refresh_weather(sim: CampSimulation) -> void:
	var wait_seconds: int = ceili(sim.next_dry_spell_start - sim.elapsed_seconds)
	if sim.dry_spell_number == 0:
		weather_label.text = "First dry spell in %ds" % wait_seconds
		return

	var status: String = "Dry spell %d ended · next in %ds" % [sim.dry_spell_number, wait_seconds]
	if sim.dry_spell_active:
		status = "Dry spell %d · %ds left" % [sim.dry_spell_number, ceili(sim.dry_spell_ends_at - sim.elapsed_seconds)]

	var choice: String
	match sim.dry_spell_intervention:
		CampSimulation.DrySpellIntervention.NEAR_REFILL:
			choice = "Intervention: nearby refill"
		CampSimulation.DrySpellIntervention.FAR_RAIN:
			var witnesses: String = ", ".join(sim.rain_witnesses) if not sim.rain_witnesses.is_empty() else "no one yet"
			choice = "Far patch rain seen by: %s" % witnesses
		_:
			choice = "One intervention available" if sim.dry_spell_active else "No intervention used"

	weather_label.text = "%s\n%s\nFood delivered: Near %d · Far %d" % [
		status, choice, sim.dry_spell_near_deliveries, sim.dry_spell_far_deliveries,
	]

func _refresh_garden(sim: CampSimulation) -> void:
	if not sim.garden_planted:
		garden_label.text = "Cultivation: no experiment yet"
		var interested := PackedStringArray()
		for villager: CampSimulation.Villager in sim.villagers:
			if not villager.planting_reason().is_empty():
				interested.append(villager.display_name)
		if not interested.is_empty():
			garden_label.text = "Considering planting: %s" % ", ".join(interested)
			if sim.dry_spell_active:
				garden_label.text += "\nWaiting for the dry spell to end."
			elif sim.food < CampSimulation.GARDEN_MIN_FOOD_TO_PLANT:
				garden_label.text += "\nNeeds at least %d stored food." % CampSimulation.GARDEN_MIN_FOOD_TO_PLANT
		return

	var status: String = "Garden: ready to tend"
	if not sim.garden_ready:
		status = "Garden: growing (%ds)" % ceili(CampSimulation.GARDEN_GROW_SECONDS - sim.garden_growth_seconds)
	var planting: String = "%s planted a berry because they %s." % [sim.garden_planter, sim.garden_planting_reason]
	if sim.garden_first_harvester.is_empty():
		garden_label.text = "%s\n%s" % [status, planting]
		return
	garden_label.text = "Cultivation discovered · %s first harvested\n%s\n%s · %d total food\nLast harvest: %s (+%d food to camp)" % [
		sim.garden_first_harvester, planting, status, sim.garden_food_harvested,
		sim.garden_last_harvester, CampSimulation.GARDEN_YIELD,
	]
