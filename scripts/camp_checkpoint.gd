extends RefCounted

const CampSimulation = preload("res://scripts/camp_simulation.gd")
const CheckpointFile = preload("res://scripts/checkpoint_file.gd")
const SAVE_PATH: String = "user://valley-checkpoint.save"
const SAVE_VERSION: int = 1

const CAMP_FIELDS: Array[String] = [
	"food", "berries", "far_patch_berries", "berry_regrowth_enabled", "elapsed_seconds",
	"food_sharing_decision", "neighbor_request_pending", "food_decision_spell",
	"food_shared_at", "home_hungry_after_sharing", "neighbor_aid_decision",
	"neighbor_aid_spell", "neighbor_aid_volunteer", "neighbor_aid_reciprocated",
	"neighbor_aid_reserve", "neighbor_aid_sent_at", "_neighbor_donated_food",
	"scenario_summary", "scenario_recap_pending", "_rain_calls", "dry_spell_number",
	"next_dry_spell_start", "dry_spell_ends_at", "dry_spell_intervention",
	"dry_spell_near_deliveries", "dry_spell_far_deliveries", "rain_witnesses",
	"garden_planter", "garden_planting_reason", "garden_first_harvester",
	"garden_last_harvester", "garden_last_harvest_at", "garden_growth_seconds",
	"garden_food_harvested", "_regrow_time", "_far_patch_regrow_time", "_early_checkers",
]
const HOME_VILLAGER_FIELDS: Array[String] = [
	"position", "previous_position", "hunger", "fatigue", "activity", "work_time",
	"carrying_food", "carrying_from_far_patch", "last_storyteller", "last_warning_from",
	"warnings_heard", "story_time", "last_seen_camp_food", "patch_confidence",
	"fruitful_checks", "empty_checks", "dry_spell_hungry_seconds",
	"dry_spell_far_route_seconds", "remembers_neighbor_gift",
]
const NEIGHBOR_FIELDS: Array[String] = ["food", "berries", "gifted_food", "_regrow_time"]
const NEIGHBOR_RESIDENT_FIELDS: Array[String] = [
	"position", "previous_position", "hunger", "activity", "gather_time",
	"carrying_food", "remembers_home_gift", "dry_spell_hungry_seconds",
]

static func exists() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

static func save(sim: CampSimulation, clock: Dictionary, camera: Dictionary) -> Error:
	var snapshot := _capture(sim)
	snapshot["version"] = SAVE_VERSION
	snapshot["clock"] = clock
	snapshot["camera"] = camera

	return CheckpointFile.write(SAVE_PATH, snapshot)

static func load_saved() -> Dictionary:
	var snapshot := CheckpointFile.read(SAVE_PATH, SAVE_VERSION)
	if snapshot.has("error"):
		return snapshot

	var sim := _restore(snapshot)
	var clock: Dictionary = snapshot["clock"]
	var camera: Dictionary = snapshot["camera"]
	if sim == null:
		return {"error": "The checkpoint is incomplete or damaged."}
	if not is_equal_approx(sim.elapsed_seconds, clock["tick"] * SimulationClock.TICK_SECONDS):
		return {"error": "The checkpoint clock and world do not match."}
	return {"simulation": sim, "clock": clock, "camera": camera}

static func _capture(sim: CampSimulation) -> Dictionary:
	var miracle_ids := {}
	var miracles: Array[Dictionary] = []
	for miracle in sim.miracle_history:
		miracle_ids[miracle] = miracles.size()
		miracles.append({"tick": miracle.tick, "berries": miracle.berries_restored, "witnesses": miracle.witnesses})

	var chronicle: Array[Dictionary] = []
	for entry in sim.chronicle:
		chronicle.append({"at": entry.at_seconds, "title": entry.title, "detail": entry.detail})

	var villagers := {}
	for villager in sim.villagers:
		var values := CheckpointFile.read_fields(villager, HOME_VILLAGER_FIELDS)
		var witnessed := PackedInt32Array()
		for miracle in villager.witnessed_miracles:
			witnessed.append(miracle_ids[miracle])
		var heard := {}
		for miracle in villager.heard_miracles:
			heard[miracle_ids[miracle]] = villager.heard_miracles[miracle]
		values["witnessed"] = witnessed
		values["heard"] = heard
		values["heard_empty_checks"] = villager.heard_empty_checks.duplicate()
		villagers[villager.display_name] = values

	var residents := {}
	for resident in sim.neighbor.residents:
		residents[resident.display_name] = CheckpointFile.read_fields(resident, NEIGHBOR_RESIDENT_FIELDS)
	return {
		"camp": CheckpointFile.read_fields(sim, CAMP_FIELDS),
		"neighbor": CheckpointFile.read_fields(sim.neighbor, NEIGHBOR_FIELDS),
		"miracles": miracles,
		"chronicle": chronicle,
		"villagers": villagers,
		"residents": residents,
	}

static func _restore(snapshot: Dictionary) -> CampSimulation:
	var sim := CampSimulation.new()
	if not CheckpointFile.write_fields(sim, CAMP_FIELDS, snapshot.get("camp")):
		return null
	if not CheckpointFile.write_fields(sim.neighbor, NEIGHBOR_FIELDS, snapshot.get("neighbor")):
		return null

	var miracles: Variant = snapshot.get("miracles")
	var chronicle: Variant = snapshot.get("chronicle")
	if not miracles is Array or not chronicle is Array:
		return null
	for event in miracles:
		if not event is Dictionary or not event.get("tick") is int or not event.get("berries") is int or not event.get("witnesses") is PackedStringArray:
			return null
		sim.miracle_history.append(CampSimulation.BerryMiracle.new(event["tick"], event["berries"], event["witnesses"]))
	sim.chronicle.clear()
	for entry in chronicle:
		if not entry is Dictionary or not entry.get("at") is float or not entry.get("title") is String or not entry.get("detail") is String:
			return null
		sim.chronicle.append(CampSimulation.ChronicleEntry.new(entry["at"], entry["title"], entry["detail"]))

	var villagers: Variant = snapshot.get("villagers")
	var residents: Variant = snapshot.get("residents")
	if not villagers is Dictionary or not residents is Dictionary:
		return null
	for villager in sim.villagers:
		if not _restore_villager(sim, villager, villagers.get(villager.display_name)):
			return null
	for resident in sim.neighbor.residents:
		if not CheckpointFile.write_fields(resident, NEIGHBOR_RESIDENT_FIELDS, residents.get(resident.display_name)):
			return null
	return sim

static func _restore_villager(sim: CampSimulation, villager: Object, values: Variant) -> bool:
	if not CheckpointFile.write_fields(villager, HOME_VILLAGER_FIELDS, values):
		return false
	var witnessed: Variant = values.get("witnessed")
	var heard: Variant = values.get("heard")
	var failed_checks: Variant = values.get("heard_empty_checks")
	if not witnessed is PackedInt32Array or not heard is Dictionary or not failed_checks is Dictionary:
		return false
	for index in witnessed:
		if index < 0 or index >= sim.miracle_history.size():
			return false
		villager.witnessed_miracles.append(sim.miracle_history[index])
	for index in heard:
		if not index is int or index < 0 or index >= sim.miracle_history.size() or not heard[index] is String:
			return false
		villager.heard_miracles[sim.miracle_history[index]] = heard[index]
	for storyteller in failed_checks:
		if not storyteller is String or not failed_checks[storyteller] is int:
			return false
		villager.heard_empty_checks[storyteller] = failed_checks[storyteller]
	return true
