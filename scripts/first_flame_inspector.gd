extends PanelContainer

const Sim = preload("res://scripts/first_flame_simulation.gd")
const View = preload("res://scripts/first_flame_view.gd")
const Kind = View.TargetKind
const Camp = Sim.FoodNames.Camp
const Topic = Sim.FoodNames.Topic

var view: View
var target: View.Target
var _title := Label.new()
var _details := Label.new()
var _strike := Button.new()
var _fire_hint := Button.new()
var _destination := OptionButton.new()
var _scout := Button.new()
var _renew := Button.new()
var _inspect_scraper := Button.new()
var _name_recipient := OptionButton.new()
var _name_subject := OptionButton.new()
var _name_edit := LineEdit.new()
var _suggest := Button.new()
var _notice := Label.new()

func _ready() -> void:
	var margin := MarginContainer.new()
	for edge: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 16)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_force_pass_scroll_events = false
	margin.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 9)
	scroll.add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_font_size_override("font_size", 22)
	header.add_child(_title)
	var close := Button.new()
	close.text = "×"
	close.tooltip_text = "Close inspection"
	close.pressed.connect(clear)
	header.add_child(close)
	for control: Control in [_details, _strike, _fire_hint, _destination, _scout, _renew, _inspect_scraper, _name_subject, _name_recipient, _name_edit, _suggest, _notice]:
		stack.add_child(control)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_strike.text = "Strike with lightning"
	_strike.pressed.connect(func() -> void: view.call_lightning())
	_fire_hint.pressed.connect(func() -> void: view.whisper(target.index))
	for site: String in Sim.SCOUT_NAMES:
		_destination.add_item(site)
	_scout.text = "Whisper where to scout"
	_scout.pressed.connect(_whisper_scout)
	_renew.text = "Renew forage"
	_renew.pressed.connect(func() -> void: view.renew_food(target.index))
	_inspect_scraper.text = "Inspect handled scraper"
	_inspect_scraper.pressed.connect(func() -> void: inspect(view.scraper_target(target.index, target.kind == Kind.BIRCH_PERSON)))
	_name_edit.placeholder_text = "Suggest a translation"
	_name_edit.max_length = Sim.FoodNames.MAX_NAME_LENGTH
	_name_edit.text_changed.connect(_update_suggestion)
	_name_edit.text_submitted.connect(func(_word: String) -> void: _suggest_name())
	_name_subject.item_selected.connect(_on_subject_selected)
	_suggest.text = "Whisper translation"
	_suggest.pressed.connect(_suggest_name)
	hide()

func clear() -> void:
	target = null
	hide()

func inspect(selection: View.Target) -> void:
	if selection == null:
		clear()
		return
	target = selection
	_notice.text = ""
	_name_edit.clear()
	var kind: View.TargetKind = target.kind
	_strike.visible = kind == Kind.LOG
	_fire_hint.visible = kind == Kind.PERSON
	_destination.visible = kind == Kind.PERSON
	_scout.visible = kind == Kind.PERSON
	_renew.visible = kind == Kind.FORAGE
	_inspect_scraper.hide()
	var topics := _topics()
	_name_subject.clear()
	for topic: int in topics:
		_name_subject.add_item(view.simulation.topic_label(topic), topic)
	if not topics.is_empty():
		_name_subject.select(0)
	_name_subject.visible = topics.size() > 1
	var naming: bool = not topics.is_empty()
	for control: Control in [_name_edit, _name_recipient, _suggest]:
		control.visible = naming
	if naming:
		_fill_name_recipients()
	show()
	refresh()

func refresh() -> void:
	if target == null:
		return
	var sim := view.simulation
	var index: int = target.index
	match target.kind:
		Kind.PERSON:
			var person := sim.residents[index]
			_title.text = person.display_name
			var status: String = sim.resident_status(index)
			_details.text = sim.camp_name(sim.resident_camp(index)) + "\n" + status.substr(status.find(" · ") + 3)
			var at_home: bool = person.task not in [Sim.Task.RIDGE_SETTLER, Sim.Task.VISITING_RIDGE]
			_fire_hint.visible = at_home
			_destination.visible = at_home
			_scout.visible = at_home
			_fire_hint.text = "Whisper: look for a spark" if sim.fire == Sim.Fire.COLD and sim.times_fire_went_cold > 0 else "Whisper: try a stick"
			_fire_hint.disabled = not sim.can_whisper(index)
			_scout.disabled = person.suggested_scout_site >= 0 or person.guided_scout_trip
			_inspect_scraper.visible = sim.resident_has_proven_scraper(index)
			if not person.scouting_whisper_status.is_empty():
				_details.text += "\n" + person.scouting_whisper_status
		Kind.BIRCH_PERSON:
			var person := sim.neighbor.residents[index]
			var activity: String = sim.neighbor.activity_text(person)
			var visit := sim.active_visit
			if visit != null and visit.from_birch and visit.traveler_index == index and visit.purpose == Sim.VisitPurpose.TUBER_TRADE:
				activity = sim.visit_status()
			_inspect_scraper.visible = person.knows_scraper
			if sim.birch_kindling_work != null and sim.birch_kindling_work.worker_index == index:
				activity = "Working with birch kindling"
			elif sim.ridge.storage_visit != null and sim.ridge.storage_visit.origin == Sim.RidgeSettlement.GuideOrigin.BIRCH and sim.ridge.storage_visit.guide_index == index:
				activity = "Visiting Ridge to show dry storage"
			_household_person_details(person.display_name, Camp.BIRCH, activity, person.hunger)
			if person.knows_dry_storage:
				_details.text += "\nKnows dry storage"
			if person.knows_birch_kindling:
				_details.text += "\nCan start a fire with birch kindling"
			if person.knows_scraper:
				_details.text += "\nCan peel tubers with a handled scraper"
				if person.knows_whole_tuber_storage:
					_details.text += "\nKeeps tubers whole until mealtime"
			elif not person.scraper_teacher.is_empty():
				_details.text += "\nSaw %s use a scraper" % person.scraper_teacher
		Kind.COAST_PERSON:
			var person := sim.coastal_camp.residents[index]
			var activity: String = ["At camp", "Gathering berries", "Checking the tide pools", "Returning to camp", "Trading"][person.activity]
			if sim.coastal_camp.drying_batch != null and sim.coastal_camp.drying_batch.worker_index == index:
				activity = "Working on drying shore greens"
			_household_person_details(person.display_name, Camp.TIDEPOOL, activity, person.hunger)
			if person.knows_tide:
				_details.text += "\nCan time a shore-green harvest"
			if person.knows_drying:
				_details.text += "\nKnows how to dry shore greens"
		Kind.CAMP:
			var spoken: String = sim.camp_spoken_name(index)
			_title.text = "Unnamed camp" if spoken.is_empty() else sim.camp_name(index)
			var food: int = [sim.stored_food, sim.neighbor.food, sim.coastal_camp.food, sim.ridge.food][index]
			if index == Camp.HOME:
				for camp: int in [Camp.BIRCH, Camp.TIDEPOOL]:
					if sim.settlement_phase(camp) == Sim.SettlementPhase.CLEARING:
						food += sim.household_rations(camp)
			_details.text = "%d people · %d portions stored" % [_residents_at(index).size(), food]
			if not spoken.is_empty():
				_details.text += "\nSpoken here · “%s”" % spoken
			for resident: String in _residents_at(index):
				_details.text += "\n" + resident
		Kind.LOG:
			_title.text = "Fallen log"
			_details.text = ["Cold wood", "Live embers", "Burning"][sim.fire]
			_strike.disabled = sim.fire == Sim.Fire.BURNING
		Kind.FORAGE:
			var source := sim.food_sources[index]
			_details.text = "%d of %d portions available" % [source.portions, source.capacity]
			_renew.disabled = not sim.can_renew_food(index)
		Kind.BIRCH_BERRIES, Kind.COAST_BERRIES, Kind.RIDGE_BERRIES:
			_title.text = "Berry patch"
			var portions: int = {Kind.BIRCH_BERRIES: sim.neighbor.berries, Kind.COAST_BERRIES: sim.coastal_camp.berries, Kind.RIDGE_BERRIES: sim.ridge.berries}[target.kind]
			_details.text = "%d portions available" % portions
		Kind.TIDE_POOL:
			_title.text = "Tide pools"
			_details.text = "%d portions of shore greens exposed" % sim.coastal_camp.greens if sim.coastal_camp.exposed(sim.elapsed) else "Covered by the tide"
		Kind.DRYING_ROCK:
			_title.text = "Drying rock"
			_details.text = "Shore greens are being tested here." if sim.coastal_camp.drying_batch != null else "Empty"
		Kind.ROOTS:
			_title.text = "Tough roots"
			_details.text = "%d roots available" % (sim.ridge.roots if index == 1 else int(sim.elapsed >= sim.next_home_root))
		Kind.STONES:
			_title.text = ["Loose stones", "Shell work spot", "Ridge stones"][index]
			_details.text = "%d unopened coconuts" % sim.unopened_coconuts if index == 1 else "Stones of different shapes and sizes."
		Kind.WOOD:
			_title.text = ["Dry sticks", "Damp sticks", "Fallen forest sticks", "Fibrous stems", "Fallen branches"][index]
			_details.text = ["%d sticks available" % sim.dry_sticks, "%d sticks available" % sim.damp_sticks,
				"%d sticks available" % sim.forest_sticks, "The stems contain long fibers.", "Some pieces are straight enough to use as handles."][index]
		Kind.PANTRY:
			_title.text = "Food pile" if index == 0 else "Overhang"
			_details.text = "%d usable portions" % sim.usable_food_at(index)
			if index == 0 and sim.home_birch_tuber_left > 0.0:
				_details.text += "\nOne whole tuber from Birch, waiting to be peeled."
		Kind.CAMP_OBJECT:
			_title.text = sim.topic_label(index)
			if target.owner_index >= 0:
				var owner: String = sim.neighbor.residents[target.owner_index].display_name if target.camp == Camp.BIRCH else sim.residents[target.owner_index].display_name
				_details.text = "Carried by %s · %s\nUsed to peel tough roots." % [owner, sim.camp_name(_topic_camp())]
			else:
				_details.text = sim.camp_name(target.camp)
				if index == Topic.OPEN_PILE and target.camp == Camp.BIRCH:
					var storage: String = sim.neighbor.tuber_storage_status()
					if not storage.is_empty():
						_details.text += "\n" + storage
				if index == Topic.WOODLAND_TUBER:
					_details.text += "\nA tuber is ready to gather." if sim.neighbor.tuber_regrow_left <= 0.0 else "\nGrowing back."
	var topic: int = _name_subject.get_selected_id()
	var camp: int = _topic_camp()
	if topic >= 0:
		_show_local_names(sim, camp, topic)

func _show_local_names(sim: Sim, camp: int, topic: int) -> void:
	var name_: String = sim.topic_translation(camp, topic)
	_title.text = "Unnamed" if name_.is_empty() else name_
	_details.text = sim.topic_label(topic) + "\n" + _details.text
	if not name_.is_empty():
		_details.text += "\nSpoken here · “%s”" % sim.food_names.common_name(camp, topic)
	var elsewhere := PackedStringArray()
	for other: int in Camp.size():
		if other == camp or not sim.camp_present(other):
			continue
		var local_name: String = sim.topic_translation(other, topic)
		if not local_name.is_empty():
			elsewhere.append("%s · %s (“%s”)" % [sim.camp_name(other), local_name, sim.food_names.common_name(other, topic)])
	if not elsewhere.is_empty():
		_details.text += "\n\nOther camps\n" + "\n".join(elsewhere)

func _person_details(person: String, camp: int, activity: String, hunger: float) -> void:
	_title.text = person
	_details.text = "%s\n%s · Hunger %d%%" % [view.simulation.camp_name(camp), activity, roundi(hunger * 100.0)]

func _household_person_details(person: String, camp: int, activity: String, hunger: float) -> void:
	match view.simulation.settlement_phase(camp):
		Sim.SettlementPhase.CLEARING:
			_person_details(person, Camp.HOME, activity, hunger)
		Sim.SettlementPhase.MIGRATING:
			_title.text = person
			_details.text = "Walking to settle near %s\nHunger %d%%" % [view.simulation.camp_name(camp).to_lower(), roundi(hunger * 100.0)]
		Sim.SettlementPhase.SETTLED:
			_person_details(person, camp, activity, hunger)

func _residents_at(camp: int) -> PackedStringArray:
	var sim := view.simulation
	var names := PackedStringArray()
	match camp:
		Camp.BIRCH:
			for person in sim.neighbor.residents:
				names.append(person.display_name)
		Camp.TIDEPOOL:
			for person in sim.coastal_camp.residents:
				names.append(person.display_name)
		_:
			for index: int in sim.residents.size():
				if sim.resident_camp(index) == camp:
					names.append(sim.residents[index].display_name)
			if camp == Camp.HOME:
				for destination: int in [Camp.BIRCH, Camp.TIDEPOOL]:
					if sim.settlement_phase(destination) == Sim.SettlementPhase.CLEARING:
						for person in sim.household(destination):
							names.append(person.display_name)
	return names

func _topics() -> Array[int]:
	match target.kind:
		Kind.FORAGE: return [view.simulation.food_name_key(target.index)]
		Kind.BIRCH_BERRIES, Kind.COAST_BERRIES, Kind.RIDGE_BERRIES: return [Sim.RED_BERRY_SOURCE_INDEX]
		Kind.ROOTS: return [view.simulation.ridge_root_source_index]
		Kind.TIDE_POOL: return [Topic.TIDE_POOL, view.simulation.shore_greens_source_index]
		Kind.LOG: return [Topic.LOG, Topic.FIRE]
		Kind.DRYING_ROCK: return [Topic.DRYING_ROCK]
		Kind.STONES: return [Topic.SHELL_WORK if target.index == 1 else Topic.STONES]
		Kind.WOOD:
			var wood_topics: Array[int] = [Topic.DRY_STICKS, Topic.DAMP_STICKS, Topic.BRANCHES, Topic.FIBERS, Topic.BRANCHES]
			return [wood_topics[target.index]]
		Kind.PANTRY: return [Topic.OPEN_PILE if target.index == 0 else Topic.ROCK_SHELTER]
		Kind.CAMP_OBJECT: return [target.index]
	return []

func _topic_camp() -> int:
	match target.kind:
		Kind.BIRCH_BERRIES: return Camp.BIRCH
		Kind.COAST_BERRIES, Kind.TIDE_POOL, Kind.DRYING_ROCK: return Camp.TIDEPOOL
		Kind.RIDGE_BERRIES: return Camp.RIDGE
		Kind.ROOTS: return Camp.RIDGE if target.index == 1 else Camp.HOME
		Kind.STONES: return Camp.RIDGE if target.index == 2 else Camp.HOME
		Kind.WOOD: return Camp.RIDGE if target.index >= 3 else Camp.HOME
		Kind.CAMP_OBJECT: return view.simulation.resident_camp(target.owner_index) if target.owner_index >= 0 and target.camp != Camp.BIRCH else target.camp
	return Camp.HOME

func _on_subject_selected(_index: int) -> void:
	_notice.text = ""
	refresh()

func _fill_name_recipients() -> void:
	_name_recipient.clear()
	if view.simulation.camp_present(_topic_camp()):
		for person: String in _residents_at(_topic_camp()):
			_name_recipient.add_item(person)
	_name_recipient.disabled = _name_recipient.item_count == 0
	_update_suggestion(_name_edit.text)

func _update_suggestion(word: String) -> void:
	_suggest.disabled = _name_recipient.item_count == 0 or word.strip_edges().is_empty()

func _suggest_name() -> void:
	if _suggest.disabled:
		return
	var person: String = _name_recipient.get_item_text(_name_recipient.selected)
	if not _residents_at(_topic_camp()).has(person):
		_fill_name_recipients()
		_notice.text = "Choose a current resident."
		return
	if view.simulation.suggest_translation(_topic_camp(), _name_subject.get_selected_id(), person, _name_edit.text):
		_notice.text = "%s will consider the translation once they know what it refers to." % person
		_name_edit.clear()
	else:
		_notice.text = "Try a different translation or wait for %s to consider the current suggestion." % person

func _whisper_scout() -> void:
	if view.simulation.suggest_scout_destination(target.index, _destination.selected):
		refresh()
