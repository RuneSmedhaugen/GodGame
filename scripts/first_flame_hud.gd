extends CanvasLayer

const FirstFlame = preload("res://scripts/first_flame_simulation.gd")
const FirstFlameView = preload("res://scripts/first_flame_view.gd")
const FirstFlameCheckpoint = preload("res://scripts/first_flame_checkpoint.gd")
const DRY_SPELLS_SCENE := "res://scenes/main.tscn"

@onready var _clearing: FirstFlameView = %Clearing
@onready var _clock: SimulationClock = %SimulationClock
@onready var _camera: RTSCamera = %CameraRig
@onready var _weather: Label = $Guide/Margin/Scroll/Stack/Weather
@onready var _pause: Button = $Guide/Margin/Scroll/Stack/Time/Pause
@onready var _one_speed: Button = $Guide/Margin/Scroll/Stack/Time/Normal
@onready var _four_speed: Button = $Guide/Margin/Scroll/Stack/Time/Faster
@onready var _recap: Label = $Guide/Margin/Scroll/Stack/Recap
@onready var _continue: Button = $Guide/Margin/Scroll/Stack/Continue
@onready var _inspector = $Inspector
@onready var _guide: PanelContainer = $Guide
@onready var _chronicle: PanelContainer = $Chronicle
@onready var _chronicle_tabs: TabContainer = $Chronicle/Margin/Stack/Tabs
@onready var _entries: RichTextLabel = $Chronicle/Margin/Stack/Tabs/Events
@onready var _knowledge: RichTextLabel = $Chronicle/Margin/Stack/Tabs/Knowledge
@onready var _food_names: RichTextLabel = $Chronicle/Margin/Stack/Tabs/Words
@onready var _chronicle_button: Button = $Actions/ChronicleButton
@onready var _save: Button = $Actions/Save
@onready var _load: Button = $Actions/Load
@onready var _checkpoint_status: Label = $Actions/Status

var _entry_count: int = 0
var _opening_complete: bool = false

func _ready() -> void:
	_inspector.view = _clearing
	_pause.pressed.connect(_clock.toggle_pause)
	_one_speed.pressed.connect(_clock.set_speed_index.bind(1))
	_four_speed.pressed.connect(_clock.set_speed_index.bind(3))
	_continue.pressed.connect(_continue_after_recap)
	_chronicle_button.pressed.connect(_toggle_chronicle)
	_chronicle_tabs.tab_changed.connect(_on_chronicle_tab_changed)
	$Actions/Restart.pressed.connect(_restart)
	$Actions/Home.pressed.connect(_center_camp)
	$Actions/Coast.pressed.connect(_center_coast)
	$Actions/Neighbor.pressed.connect(_center_neighbors)
	$Actions/Ridge.pressed.connect(_center_ridge)
	$Actions/DrySpells.pressed.connect(_open_dry_spells)
	_save.pressed.connect(_save_checkpoint)
	_load.pressed.connect(_load_checkpoint)
	_load.disabled = not FirstFlameCheckpoint.exists()
	_clock.speed_changed.connect(_on_speed_changed)
	_clearing.updated.connect(_refresh)
	_clearing.checkpoint_loaded.connect(_on_checkpoint_loaded)
	_on_speed_changed(_clock.speed)
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed() and event.keycode == KEY_C:
		_toggle_chronicle()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_inspect(_clearing.pick_target(_camera.camera, event.position))
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_inspector.clear()

func _center_camp() -> void:
	_camera.global_position = Vector3.ZERO
	_inspect_camp(FirstFlame.FoodNames.Camp.HOME)

func _center_coast() -> void:
	var center: Vector2 = FirstFlame.COAST_SITE.lerp(FirstFlame.CoastalCamp.TIDE_POOL, 0.5)
	_camera.global_position = Vector3(center.x, 0.0, center.y)
	_inspect_camp(FirstFlame.FoodNames.Camp.TIDEPOOL)

func _center_neighbors() -> void:
	_camera.global_position = Vector3(FirstFlame.NEIGHBOR_SITE.x, 0.0, FirstFlame.NEIGHBOR_SITE.y)
	_inspect_camp(FirstFlame.FoodNames.Camp.BIRCH)

func _center_ridge() -> void:
	var site: Vector2 = FirstFlame.RidgeSettlement.SITE
	_camera.global_position = Vector3(site.x, 0.0, site.y)
	_inspect_camp(FirstFlame.FoodNames.Camp.RIDGE)

func _inspect_camp(camp: int) -> void:
	if _clearing.simulation.camp_present(camp):
		_inspect(FirstFlameView.Target.new(FirstFlameView.TargetKind.CAMP, camp, _camera.global_position, 0.0))
	else:
		_inspector.clear()

func _inspect(selection: FirstFlameView.Target) -> void:
	if selection != null and _chronicle.visible:
		_toggle_chronicle()
	_inspector.inspect(selection)

func _save_checkpoint() -> void:
	var result: Error = FirstFlameCheckpoint.save(_clearing.simulation, _clock.checkpoint_state(), _camera.checkpoint_state())
	_checkpoint_status.text = "Saved · %s" % _clock.get_clock_text() if result == OK else "Save failed: %s" % error_string(result)
	_load.disabled = not FirstFlameCheckpoint.exists()

func _load_checkpoint() -> void:
	var saved := FirstFlameCheckpoint.load_saved()
	if saved.has("error"):
		_checkpoint_status.text = saved["error"]
		_load.disabled = not FirstFlameCheckpoint.exists()
		return
	_camera.restore_checkpoint(saved["camera"])
	_clearing.restore_checkpoint(saved["simulation"], saved["clock"])
	_checkpoint_status.text = "Loaded · %s" % _clock.get_clock_text()

func _on_checkpoint_loaded() -> void:
	var sim: FirstFlame = _clearing.simulation
	_entries.clear()
	_entry_count = 0
	_inspector.clear()
	_opening_complete = not sim.recap.is_empty()
	_recap.text = sim.recap
	_recap.visible = sim.recap_pending
	_continue.visible = sim.recap_pending
	_guide.offset_bottom = 300.0 if sim.recap_pending else 140.0

func _on_speed_changed(_speed: float) -> void:
	_pause.text = "Resume" if _clock.is_paused() else "Pause"
	_one_speed.button_pressed = _clock.speed_index == 1
	_four_speed.button_pressed = _clock.speed_index == 3

func _refresh() -> void:
	var sim: FirstFlame = _clearing.simulation
	_weather.text = "Clearing at dusk"
	if sim.raining:
		_weather.text = "A shower is passing"
	elif not sim.recap.is_empty():
		_weather.text = "Clear skies"
	elif sim.elapsed >= FirstFlame.COLD_START:
		_weather.text = "Cold night"
	$Actions/Neighbor.visible = sim.camp_present(FirstFlame.FoodNames.Camp.BIRCH)
	$Actions/Ridge.visible = sim.camp_present(FirstFlame.FoodNames.Camp.RIDGE)
	$Actions/Home.text = sim.camp_name(FirstFlame.FoodNames.Camp.HOME)
	$Actions/Neighbor.text = sim.camp_name(FirstFlame.FoodNames.Camp.BIRCH)
	$Actions/Coast.text = sim.camp_name(FirstFlame.FoodNames.Camp.TIDEPOOL) if sim.camp_present(FirstFlame.FoodNames.Camp.TIDEPOOL) else "View coast"
	$Actions/Ridge.text = sim.camp_name(FirstFlame.FoodNames.Camp.RIDGE)
	_inspector.refresh()
	_refresh_chronicle()

	if not _opening_complete and not sim.recap.is_empty():
		_opening_complete = true
		_recap.text = sim.recap
		_recap.show()
		_guide.offset_bottom = 300.0
		_continue.show()
		_clock.set_speed_index(0)

func _refresh_chronicle() -> void:
	if not _chronicle.visible:
		return
	if _chronicle_tabs.current_tab == 1:
		var text: String = _camp_knowledge_text(_clearing.simulation)
		if text != _knowledge.text:
			_knowledge.text = text
		return
	if _chronicle_tabs.current_tab == 2:
		var text: String = _food_names_text(_clearing.simulation)
		if text != _food_names.text:
			_food_names.text = text
		return
	var journal: PackedStringArray = _clearing.simulation.journal
	if journal.size() == _entry_count:
		return
	var scroll := _entries.get_v_scroll_bar()
	var at_end: bool = scroll.value + scroll.page >= scroll.max_value - 2.0
	for index: int in range(_entry_count, journal.size()):
		if index > 0:
			_entries.add_text("\n\n")
		_entries.add_text(journal[index])
	_entry_count = journal.size()
	if at_end:
		_scroll_to_latest.call_deferred()

func _on_chronicle_tab_changed(_tab: int) -> void:
	_refresh_chronicle()

func _food_names_text(sim: FirstFlame) -> String:
	var lines := PackedStringArray()
	var languages := sim.food_names.languages
	var camps: Array[int] = [FirstFlame.FoodNames.Camp.HOME]
	if sim.camp_present(FirstFlame.FoodNames.Camp.BIRCH):
		camps.append(FirstFlame.FoodNames.Camp.BIRCH)
	if sim.camp_present(FirstFlame.FoodNames.Camp.TIDEPOOL):
		camps.append(FirstFlame.FoodNames.Camp.TIDEPOOL)
	if sim.ridge.founded():
		camps.append(FirstFlame.FoodNames.Camp.RIDGE)
	for camp: int in camps:
		if not lines.is_empty():
			lines.append("")
		var speech: Dictionary = languages.profile(camp)
		lines.append(sim.camp_name(camp))
		if not languages.speaking[camp]:
			lines.append("Shared speech has yet to develop.")
			continue
		lines.append("“%s” · Settlement name" % sim.camp_spoken_name(camp))
		lines.append("“%s” · Hello" % languages.word_for(camp, "hello"))
		lines.append("“%s” · Goodbye" % languages.word_for(camp, "farewell"))
		if camp == FirstFlame.FoodNames.Camp.RIDGE:
			lines.append("%s brought this speech from Home camp." % sim.residents[sim.ridge.founder.resident_index].display_name)
			if sim.ridge.newcomer.arrived():
				lines.append("%s later joined from Home camp and brought the words they used there." % sim.residents[sim.ridge.newcomer.resident_index].display_name)
		lines.append("%s family. %s" % [speech["family"], languages.pronunciation_note(camp)])
		var vocabulary: Dictionary = sim.food_names.vocabularies[camp]
		var has_words: bool = false
		var topics: Array = vocabulary.keys()
		topics.sort()
		for index: int in topics:
			var entry: FirstFlame.FoodNames.Entry = vocabulary.get(index)
			if entry == null or entry.common.is_empty():
				continue
			has_words = true
			lines.append("%s · “%s”" % [sim.topic_translation(camp, index), entry.common])
			lines.append("  Refers to %s" % sim.topic_label(index).to_lower())
			lines.append("  %s" % entry.origins[entry.common])
			_add_food_loan_history(lines, languages, entry, entry.common)
			for person: String in entry.words:
				var word: String = entry.words[person]
				if word != entry.common:
					lines.append("  %s says “%s” (%s)" % [person, word, sim.topic_translation(camp, index, word)])
					_add_food_loan_history(lines, languages, entry, word)
		if not has_words:
			lines.append("No words recorded yet.")
	if camps.size() > 1:
		lines.append("\nContact between camps")
		for index: int in range(camps.size()):
			for other: int in range(index + 1, camps.size()):
				var first_camp: int = camps[index]
				var second_camp: int = camps[other]
				var route := languages.contact_between(first_camp, second_camp)
				var detail: String = "No conversations yet"
				if route != null:
					var familiarity: float = languages.familiarity(first_camp, second_camp)
					var status: String = "Frequent" if familiarity >= 0.55 else ("Occasional" if familiarity >= 0.18 else "Quiet")
					detail = "%s · %d %s" % [status, route.meetings, "meeting" if route.meetings == 1 else "meetings"]
				lines.append("%s and %s · %s" % [
					sim.camp_name(first_camp), sim.camp_name(second_camp), detail,
				])
	return "\n".join(lines)

func _add_food_loan_history(lines: PackedStringArray, languages: FirstFlame.FoodNames.CampLanguages, entry: FirstFlame.FoodNames.Entry, word: String) -> void:
	var loan: Dictionary = entry.borrowings.get(word, {})
	if loan.is_empty():
		return
	var speech: String = languages.profile_name(loan["source_language"])
	var source_word: String = loan["source_word"]
	var original_word: String = loan["original_word"]
	var history: String = "  Formerly “%s” in %s." % [source_word, speech] if loan.get("local_shift", false) else "  Heard as “%s” in %s." % [source_word, speech]
	if source_word != original_word:
		history += " Earlier form: “%s.”" % original_word
	if loan.has("source_gloss") and loan["source_gloss"] != entry.glosses.get(word, ""):
		history += " It was called “%s” there." % loan["source_gloss"]
	lines.append(history)

func _camp_knowledge_text(sim: FirstFlame) -> String:
	var home_fire := PackedStringArray()
	var home_storage := PackedStringArray()
	var home_kindling := PackedStringArray()
	var home_kindling_leads := PackedStringArray()
	var home_shells := PackedStringArray()
	var home_shore := PackedStringArray()
	var home_shore_leads := PackedStringArray()
	var home_roots := PackedStringArray()
	var home_root_leads := PackedStringArray()
	var home_scrapers := PackedStringArray()
	var home_scraper_leads := PackedStringArray()
	var home_tubers := PackedStringArray()
	for resident: FirstFlame.Resident in sim.residents:
		if resident.task == FirstFlame.Task.RIDGE_SETTLER:
			continue
		var name_: String = resident.display_name
		if resident.knows_ignition:
			home_fire.append(name_ if resident.birch_fire_teacher.is_empty() else "%s (shown by %s)" % [name_, resident.birch_fire_teacher])
		if resident.knows_dry_storage:
			home_storage.append(name_)
		if resident.knows_shell_pounding:
			home_shells.append(name_)
		if resident.knows_birch_kindling:
			home_kindling.append(name_)
		elif not resident.kindling_guide.is_empty():
			home_kindling_leads.append("%s (learned of it from %s)" % [name_, resident.kindling_guide])
		if resident.knows_coastal_tide:
			home_shore.append("%s (advice from %s)" % [name_, resident.coastal_tide_teacher])
		elif not resident.coastal_tide_teacher.is_empty():
			home_shore_leads.append("%s (heard from %s)" % [name_, resident.coastal_tide_teacher])
		if resident.knows_ridge_cutting:
			home_roots.append(name_)
		elif not resident.ridge_cutting_teacher.is_empty():
			home_root_leads.append("%s (shown by %s)" % [name_, resident.ridge_cutting_teacher])
		if resident.knows_home_scraper:
			home_scrapers.append("%s (shown by %s)" % [name_, resident.home_scraper_teacher])
		elif not resident.home_scraper_teacher.is_empty():
			home_scraper_leads.append("%s (shown by %s)" % [name_, resident.home_scraper_teacher])
		if resident.knows_birch_tuber_preparation:
			home_tubers.append(name_)

	var lines := PackedStringArray(["[b]%s[/b]" % sim.camp_name(FirstFlame.FoodNames.Camp.HOME)])
	_add_knowledge_row(lines, "Starting fires", home_fire)
	_add_knowledge_row(lines, "Dry food storage", home_storage)
	_add_knowledge_row(lines, "Opening coconuts with a stone", home_shells)
	_add_knowledge_row(lines, "Birch kindling used successfully", home_kindling)
	_add_knowledge_row(lines, "Birch kindling still to try", home_kindling_leads)
	_add_knowledge_row(lines, "Timing a shore-green harvest", home_shore)
	_add_knowledge_row(lines, "Tide-pool advice still to try", home_shore_leads)
	_add_knowledge_row(lines, "Opening Ridge roots with a flake", home_roots)
	_add_knowledge_row(lines, "Ridge root demonstration still to try", home_root_leads)
	_add_knowledge_row(lines, "Preparing local roots with a handled scraper", home_scrapers)
	_add_knowledge_row(lines, "Handled scraper still to try", home_scraper_leads)
	_add_knowledge_row(lines, "Preparing whole tubers from Birch", home_tubers)
	if lines.size() == 1:
		lines.append("No techniques confirmed yet.")
	if sim.camp_present(FirstFlame.FoodNames.Camp.BIRCH):
		_add_birch_knowledge(sim, lines)
	if sim.camp_present(FirstFlame.FoodNames.Camp.TIDEPOOL):
		lines.append("\n[b]%s[/b]" % sim.camp_name(FirstFlame.FoodNames.Camp.TIDEPOOL))
		var foragers := PackedStringArray()
		var dryers := PackedStringArray()
		for resident: FirstFlame.CoastalCamp.Resident in sim.coastal_camp.residents:
			if resident.knows_tide:
				foragers.append(resident.display_name)
			if resident.knows_drying:
				dryers.append(resident.display_name)
		if foragers.is_empty():
			lines.append("Still investigating the tide pools.")
		else:
			_add_knowledge_row(lines, "Timing a shore-green harvest discovered locally", foragers)
		_add_knowledge_row(lines, "Drying shore greens discovered locally", dryers)
	if sim.ridge.founded():
		var ridge_storage := PackedStringArray()
		var ridge_fire := PackedStringArray()
		var ridge_leads := PackedStringArray()
		var ridge_roots := PackedStringArray()
		var ridge_bundles := PackedStringArray()
		var ridge_scrapers := PackedStringArray()
		var ridge_scraper_leads := PackedStringArray()
		for member: FirstFlame.RidgeSettlement.Member in [sim.ridge.founder, sim.ridge.newcomer]:
			if not member.arrived():
				continue
			var resident: FirstFlame.Resident = sim.residents[member.resident_index]
			if resident.knows_ignition:
				ridge_fire.append(resident.display_name)
			if resident.knows_ridge_cutting:
				ridge_roots.append(resident.display_name)
			if member.knows_fiber_carrying:
				ridge_bundles.append(resident.display_name)
			if member.knows_scraper:
				var teacher: String = "" if member.scraper_teacher_name.is_empty() else " (shown by %s)" % member.scraper_teacher_name
				ridge_scrapers.append(resident.display_name + teacher)
			elif not member.scraper_teacher_name.is_empty():
				ridge_scraper_leads.append("%s (shown by %s)" % [resident.display_name, member.scraper_teacher_name])
			if resident.knows_dry_storage:
				var origin: String = "" if member.storage_teacher_name.is_empty() else " (shown by %s)" % member.storage_teacher_name
				ridge_storage.append(resident.display_name + origin)
			elif not member.storage_teacher_name.is_empty():
				ridge_leads.append("%s (shown by %s)" % [resident.display_name, member.storage_teacher_name])
		lines.append("\n[b]%s[/b]" % sim.camp_name(FirstFlame.FoodNames.Camp.RIDGE))
		_add_knowledge_row(lines, "Starting fires", ridge_fire)
		_add_knowledge_row(lines, "Dry food storage", ridge_storage)
		_add_knowledge_row(lines, "Dry storage still to try", ridge_leads)
		_add_knowledge_row(lines, "Opening roots with a flake", ridge_roots)
		_add_knowledge_row(lines, "Carrying berries in a fiber-tied bundle", ridge_bundles)
		_add_knowledge_row(lines, "Preparing roots with a handled scraper", ridge_scrapers)
		_add_knowledge_row(lines, "Handled scraper still to try", ridge_scraper_leads)
		if ridge_fire.is_empty() and ridge_storage.is_empty() and ridge_leads.is_empty() and ridge_roots.is_empty() and ridge_bundles.is_empty() and ridge_scrapers.is_empty() and ridge_scraper_leads.is_empty():
			lines.append("No techniques confirmed yet.")
	return "\n".join(lines)

func _add_birch_knowledge(sim: FirstFlame, lines: PackedStringArray) -> void:
	var birch_fire := PackedStringArray()
	var birch_storage := PackedStringArray()
	var birch_storage_leads := PackedStringArray()
	var birch_kindling := PackedStringArray()
	var birch_scrapers := PackedStringArray()
	var birch_scraper_leads := PackedStringArray()
	var whole_tuber_storage := PackedStringArray()
	for resident: FirstFlame.NeighborCamp.Resident in sim.neighbor.residents:
		var name_: String = resident.display_name
		birch_fire.append(name_)
		if resident.knows_dry_storage:
			birch_storage.append("%s (shown by %s)" % [name_, resident.dry_storage_teacher])
		elif not resident.dry_storage_teacher.is_empty():
			birch_storage_leads.append("%s (shown by %s)" % [name_, resident.dry_storage_teacher])
		if resident.knows_birch_kindling:
			birch_kindling.append(name_)
		if resident.knows_scraper:
			birch_scrapers.append(name_)
			if resident.knows_whole_tuber_storage:
				whole_tuber_storage.append(name_)
		elif not resident.scraper_teacher.is_empty():
			birch_scraper_leads.append("%s (shown by %s)" % [name_, resident.scraper_teacher])
	lines.append("\n[b]%s[/b]" % sim.camp_name(FirstFlame.FoodNames.Camp.BIRCH))
	_add_knowledge_row(lines, "Starting fires", birch_fire)
	_add_knowledge_row(lines, "Birch kindling discovered locally", birch_kindling)
	_add_knowledge_row(lines, "Dry food storage learned from home", birch_storage)
	_add_knowledge_row(lines, "Dry storage still to try", birch_storage_leads)
	_add_knowledge_row(lines, "Peeling woodland tubers with a handled scraper", birch_scrapers)
	_add_knowledge_row(lines, "Handled scraper still to try", birch_scraper_leads)
	_add_knowledge_row(lines, "Keeping tubers whole until mealtime", whole_tuber_storage)

func _add_knowledge_row(lines: PackedStringArray, title: String, names: PackedStringArray) -> void:
	if not names.is_empty():
		lines.append("%s · %s" % [title, ", ".join(names)])

func _scroll_to_latest() -> void:
	var scroll := _entries.get_v_scroll_bar()
	scroll.value = scroll.max_value

func _toggle_chronicle() -> void:
	_chronicle.visible = not _chronicle.visible
	_chronicle_button.text = "Hide chronicle (C)" if _chronicle.visible else "Show chronicle (C)"
	if _chronicle.visible:
		_inspector.clear()
		_refresh_chronicle()
		if _chronicle_tabs.current_tab == 0:
			_scroll_to_latest.call_deferred()

func _continue_after_recap() -> void:
	_clearing.simulation.recap_pending = false
	_recap.hide()
	_guide.offset_bottom = 140.0
	_continue.hide()
	if _clock.is_paused():
		_clock.toggle_pause()

func _restart() -> void:
	get_tree().reload_current_scene()

func _open_dry_spells() -> void:
	get_tree().change_scene_to_file(DRY_SPELLS_SCENE)
