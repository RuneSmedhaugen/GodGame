extends RefCounted

const FirstFlame = preload("res://scripts/first_flame_simulation.gd")
const CheckpointFile = preload("res://scripts/checkpoint_file.gd")
const SAVE_PATH: String = "user://first-flame-checkpoint.save"
const SAVE_VERSION: int = 1

const WORLD_FIELDS: Array[String] = [
	"elapsed", "fire", "fuel", "ember_seconds", "dry_sticks", "damp_sticks", "forest_sticks",
	"coast_reported", "unopened_coconuts", "damp_ground_seconds", "food_lost_to_spoilage",
	"divine_strikes", "lightning_strikes", "stone_sparks", "times_fire_went_cold",
	"journal", "recap", "recap_pending", "_natural_spark_offered", "_second_spark_offered",
	"_shower_result", "_near_stick_time", "_forest_stick_time", "_next_scout_at", "_next_coconut_trip",
]
const RESIDENT_FIELDS: Array[String] = [
	"position", "previous_position", "watch_seconds", "cold_seconds", "task",
	"noticed_fire", "saw_dry_tending", "tried_damp", "knows_tending", "knows_ember_recovery",
	"whisper_pending", "has_heard_whisper", "noticed_cold_branch", "ignition_hint", "tried_dull_stones",
	"made_stone_spark", "saw_ignition", "knows_ignition", "fire_experiment_time",
	"scout_target", "scout_departure_time", "scout_departure_hunger", "next_coast_review",
	"last_decline_context", "carried_coconuts", "visited_coast", "knows_coast",
	"tried_shell_by_hand", "saw_shell_pounding", "knows_shell_pounding", "has_pounding_stone",
	"shell_work_time", "uses_forest_sticks", "hunger", "food_target", "sample_until", "sick_until",
	"next_food_experiment", "practice_after", "noticed_spoiled_food", "noticed_damp_spoilage",
	"food_destination", "knows_dry_storage", "next_storage_trial",
]
const MEMORY_FIELDS: Array[String] = [
	"trips", "last_seconds", "last_finds", "average_seconds", "average_finds", "average_hunger_gain",
]
const SOURCE_FIELDS: Array[String] = ["portions", "regrow_time"]
const STORAGE_LESSON_FIELDS: Array[String] = [
	"storage_teacher", "saw_dry_storage_lesson", "storage_lesson_until", "storage_lesson_progress", "storage_lesson_at_cover",
]
const SCOUT_GUIDANCE_FIELDS: Array[String] = [
	"suggested_scout_site", "scouting_whisper_until", "guided_scout_trip", "guidance_trust",
	"waits_for_guidance", "next_independent_scout", "scouting_whisper_status",
]
const PORTION_FIELDS: Array[String] = ["source_index", "storage", "age_seconds", "freshness_left", "damp_exposure"]
const CONTACT_FIELDS: Array[String] = ["neighbor_host", "heard_about_neighbor", "neighbor_visit_until"]
const NEIGHBOR_FIELDS: Array[String] = ["food", "berries", "_regrow_time"]
const HOST_FIELDS: Array[String] = ["position", "previous_position", "hunger", "activity", "gather_time", "carrying_food"]
const BIRCH_SCRAPER_FIELDS: Array[String] = ["scraper_teacher", "knows_scraper", "tuber_freshness"]
const BIRCH_TUBER_RESIDENT_FIELDS: Array[String] = ["tuber_intent", "knows_whole_tuber_storage"]
const BIRCH_TUBER_TRIAL_FIELDS: Array[String] = ["worker_index", "whole_left", "peeled_left"]
const HOST_STORAGE_FIELDS: Array[String] = ["dry_storage_teacher", "knows_dry_storage"]
const BIRCH_STORAGE_FIELDS: Array[String] = ["covered_food_freshness"]
const BIRCH_TRIAL_FIELDS: Array[String] = ["learner_index", "stage", "sampled_at"]
const BIRCH_LESSON_FIELDS: Array[String] = ["guide_index", "learner_index", "at_cover", "talk_seconds"]
const SOCIAL_FIELDS: Array[String] = ["next_visit_at", "birch_visits_next", "home_trusts_birch", "birch_trusts_home"]
const VISIT_FIELDS: Array[String] = ["from_birch", "traveler_index", "purpose", "returning", "wait_seconds", "cargo_freshness"]
const FIRE_LESSON_FIELDS: Array[String] = ["fire_lesson_host", "fire_lesson_until"]
const VISITOR_STORAGE_LESSON_FIELDS: Array[String] = ["storage_guide", "storage_at_cover", "storage_talk_seconds"]
const BIRCH_FIRE_FIELDS: Array[String] = ["birch_practice_flame_until"]
const BIRCH_KINDLING_FIELDS: Array[String] = ["birch_kindling_stock", "birch_kindling_regrow", "next_birch_kindling_search"]
const KINDLING_WORK_FIELDS: Array[String] = ["worker_index", "stage", "seconds_at_site"]
const KINDLING_TRADE_FIELDS: Array[String] = ["home_kindling", "home_unpacked_kindling", "completed_kindling_trades"]
const HOME_KINDLING_FIELDS: Array[String] = ["kindling_guide", "knows_birch_kindling", "carrying_ignition_kindling"]
const COAST_FIELDS: Array[String] = [
	"berries", "stored_berries", "berry_regrow", "greens", "greens_regrow", "wood",
	"driftwood_time", "hearth_fuel", "trade_resident", "trade_returning", "trade_greens",
	"trade_wood", "trade_forest_pickup", "next_trade", "trade_wait", "completed_trades",
]
const COAST_RESIDENT_FIELDS: Array[String] = [
	"position", "previous_position", "hunger", "activity", "gather_seconds", "carrying_berries",
	"carried_greens", "tasted_greens", "saw_high_tide", "last_low_cycle", "knows_tide", "next_pool_check",
]
const COAST_DRYING_FIELDS: Array[String] = [
	"kindling", "noticed_preservation_problem", "trade_kindling", "trade_dried", "trade_to_birch",
	"trade_via_home", "knows_birch_route", "birch_trade_next", "completed_dried_trades", "completed_birch_trades",
]
const DRYING_BATCH_FIELDS: Array[String] = ["worker_index", "trial", "stage", "fresh_left", "dry_left", "exposure"]
const TIDE_FORAGE_FIELDS: Array[String] = [
	"coastal_tide_teacher", "knows_coastal_tide", "coastal_forage_seconds", "carried_shore_greens",
]
const RIDGE_FIELDS: Array[String] = [
	"berries", "regrow_time", "next_visit", "visit_wait", "visit_confidence",
]
const RIDGE_MEMBER_FIELDS: Array[String] = ["resident_index", "phase", "carried_food"]
const RIDGE_OPINION_FIELDS: Array[String] = ["ridge_reports", "next_ridge_review"]
const RIDGE_STORAGE_FIELDS: Array[String] = [
	"guide_index", "learner_index", "stage", "talk_seconds", "open_left", "covered_left", "retry_after",
]
const RIDGE_VISIT_STATE_FIELDS: Array[String] = ["next_storage_visit", "birch_heard_storage_need"]
const RIDGE_VISIT_FIELDS: Array[String] = ["guide_index", "origin", "phase", "wait_seconds"]
const RIDGE_ROOT_FIELDS: Array[String] = ["roots", "root_regrow", "home_root_left"]
const ROOT_WORK_FIELDS: Array[String] = ["root_left", "root_work_seconds"]
const FIBER_WORK_FIELDS: Array[String] = ["fiber_work_seconds", "has_fiber_bundle", "knows_fiber_carrying", "extra_berries_left"]
const SCRAPER_FIELDS: Array[String] = ["scraper_fit_failed", "has_scraper", "knows_scraper"]
const ROOT_KNOWLEDGE_FIELDS: Array[String] = ["knows_ridge_cutting", "ridge_cutting_teacher", "ridge_cutting_seconds"]
const HOME_SCRAPER_FIELDS: Array[String] = ["home_scraper_teacher", "knows_home_scraper", "home_root_fresh_until"]
const HOME_TUBER_FIELDS: Array[String] = ["birch_tuber_teacher", "knows_birch_tuber_preparation"]
const TUBER_TRADE_FIELDS: Array[String] = ["whole_tuber_left", "tuber_payment_wood"]
const TRADE_FIELDS: Array[String] = [
	"birch_sticks", "birch_fuel", "birch_wood_time", "trade_score",
	"regular_trade_route", "completed_trades", "last_trade_success",
]

static func exists() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

static func save(sim: FirstFlame, clock: Dictionary, camera: Dictionary) -> Error:
	var sources: Array[Dictionary] = []
	for source in sim.food_sources:
		sources.append(CheckpointFile.read_fields(source, SOURCE_FIELDS))
	var portions: Array[Dictionary] = []
	for portion in sim.food_pile:
		portions.append(CheckpointFile.read_fields(portion, PORTION_FIELDS))

	var residents := {}
	for resident in sim.residents:
		var saved := CheckpointFile.read_fields(resident, RESIDENT_FIELDS)
		saved["storage_lesson"] = CheckpointFile.read_fields(resident, STORAGE_LESSON_FIELDS)
		saved["scout_guidance"] = CheckpointFile.read_fields(resident, SCOUT_GUIDANCE_FIELDS)
		saved["neighbor_contact"] = CheckpointFile.read_fields(resident, CONTACT_FIELDS)
		saved["birch_fire_teacher"] = resident.birch_fire_teacher
		saved["birch_kindling"] = CheckpointFile.read_fields(resident, HOME_KINDLING_FIELDS)
		saved["tide_forage"] = CheckpointFile.read_fields(resident, TIDE_FORAGE_FIELDS)
		saved["ridge_opinion"] = CheckpointFile.read_fields(resident, RIDGE_OPINION_FIELDS)
		saved["ridge_cutting"] = CheckpointFile.read_fields(resident, ROOT_KNOWLEDGE_FIELDS)
		saved["home_scraper"] = CheckpointFile.read_fields(resident, HOME_SCRAPER_FIELDS)
		saved["home_tuber"] = CheckpointFile.read_fields(resident, HOME_TUBER_FIELDS)
		saved["food_knowledge"] = resident.food_knowledge.duplicate()
		saved["sampled_food"] = PackedInt32Array(resident.sampled_food)
		saved["unfamiliar_leaves"] = PackedInt32Array(resident.unfamiliar_leaves)
		saved["field_lessons"] = resident.field_lessons.duplicate()
		saved["practiced_lessons"] = PackedInt32Array(resident.practiced_lessons)
		saved["open_spoilage_ages"] = resident.open_spoilage_ages.duplicate()
		var trips := {}
		for site: int in resident.scout_memories:
			trips[site] = CheckpointFile.read_fields(resident.scout_memories[site], MEMORY_FIELDS)
		saved["scout_memories"] = trips
		residents[resident.display_name] = saved

	return CheckpointFile.write(SAVE_PATH, {
		"version": SAVE_VERSION, "clock": clock, "camera": camera,
		"world": CheckpointFile.read_fields(sim, WORLD_FIELDS),
		"next_home_root": sim.next_home_root,
		"home_birch_tuber_left": sim.home_birch_tuber_left,
		"settlement_phases": [sim.birch_settlement, sim.coast_settlement],
		"sources": sources, "food_pile": portions, "residents": residents,
		"sites_explored": PackedInt32Array(sim.sites_explored),
		"route_seed": sim._route_choices.seed, "route_state": sim._route_choices.state,
		"scout": -1 if sim._scout == null else sim.residents.find(sim._scout),
		"shell_worker": -1 if sim._shell_worker == null else sim.residents.find(sim._shell_worker),
		"lesson": _save_lesson(sim), "storage_trial": _save_trial(sim),
		"birch_camp": _save_neighbor(sim),
		"social": CheckpointFile.read_fields(sim, SOCIAL_FIELDS),
		"active_visit": {} if sim.active_visit == null else CheckpointFile.read_fields(sim.active_visit, VISIT_FIELDS),
		"visit_tuber_trade": {} if sim.active_visit == null or sim.active_visit.purpose != FirstFlame.VisitPurpose.TUBER_TRADE else CheckpointFile.read_fields(sim.active_visit, TUBER_TRADE_FIELDS),
		"trade": CheckpointFile.read_fields(sim, TRADE_FIELDS),
		"visit_trade_stick": sim.active_visit != null and sim.active_visit.carries_trade_stick,
		"visit_trade_kindling": sim.active_visit != null and sim.active_visit.carries_kindling,
		"visit_kindling_payment_wood": sim.active_visit != null and sim.active_visit.kindling_payment_wood,
		"visit_fire_lesson": {} if sim.active_visit == null else CheckpointFile.read_fields(sim.active_visit, FIRE_LESSON_FIELDS),
		"visitor_storage_lesson": {} if sim.active_visit == null else CheckpointFile.read_fields(sim.active_visit, VISITOR_STORAGE_LESSON_FIELDS),
		"birch_storage_trial": {} if sim.birch_storage_trial == null else CheckpointFile.read_fields(sim.birch_storage_trial, BIRCH_TRIAL_FIELDS),
		"birch_storage_lesson": {} if sim.birch_storage_lesson == null else CheckpointFile.read_fields(sim.birch_storage_lesson, BIRCH_LESSON_FIELDS),
		"birch_fire": CheckpointFile.read_fields(sim, BIRCH_FIRE_FIELDS),
		"birch_kindling": CheckpointFile.read_fields(sim, BIRCH_KINDLING_FIELDS),
		"birch_kindling_work": {} if sim.birch_kindling_work == null else CheckpointFile.read_fields(sim.birch_kindling_work, KINDLING_WORK_FIELDS),
		"kindling_trade": CheckpointFile.read_fields(sim, KINDLING_TRADE_FIELDS),
		"coastal_camp": _save_coast(sim.coastal_camp),
		"food_names": sim.food_names.snapshot(),
		"ridge": _save_ridge(sim.ridge),
	})

static func _save_coast(camp: FirstFlame.CoastalCamp) -> Dictionary:
	var residents := {}
	for resident in camp.residents:
		residents[resident.display_name] = CheckpointFile.read_fields(resident, COAST_RESIDENT_FIELDS)
		residents[resident.display_name]["knows_drying"] = resident.knows_drying
	return {
		"state": CheckpointFile.read_fields(camp, COAST_FIELDS),
		"stored_greens": PackedFloat64Array(camp.stored_greens),
		"residents": residents,
		"drying": {
			"state": CheckpointFile.read_fields(camp, COAST_DRYING_FIELDS),
			"stock": PackedFloat64Array(camp.stored_dried_greens),
			"batch": {} if camp.drying_batch == null else CheckpointFile.read_fields(camp.drying_batch, DRYING_BATCH_FIELDS),
		},
	}

static func _restore_coast(camp: FirstFlame.CoastalCamp, saved: Variant) -> bool:
	if not saved is Dictionary or not saved.get("residents") is Dictionary or not saved.get("stored_greens") is PackedFloat64Array:
		return false
	if not CheckpointFile.write_fields(camp, COAST_FIELDS, saved.get("state")):
		return false
	if saved.has("drying") and not _restore_coastal_drying(camp, saved["drying"]):
		return false
	if not _optional_index(camp.trade_resident, camp.residents.size()) or camp.completed_trades < 0:
		return false
	if camp.berries not in [0, 1] or camp.stored_berries < 0 or camp.wood < 0 or camp.hearth_fuel < 0.0:
		return false
	if camp.greens < 0 or camp.greens > FirstFlame.CoastalCamp.GREENS_CAPACITY:
		return false
	var shelf_life: float = FirstFlame.CoastalCamp.DRIED_GREENS_FRESH_SECONDS if camp.trade_dried else FirstFlame.CoastalCamp.GREENS_FRESH_SECONDS
	if camp.trade_greens < 0.0 or camp.trade_greens > shelf_life:
		return false
	if camp.trade_resident == -1 and (camp.trade_wood or camp.trade_forest_pickup or camp.trade_returning or camp.trade_greens > 0.0 or camp.trade_dried):
		return false
	if (camp.trade_wood or camp.trade_forest_pickup) and (not camp.trade_returning or camp.trade_greens > 0.0):
		return false
	if camp.trade_wood and camp.trade_forest_pickup:
		return false
	for freshness: float in saved["stored_greens"]:
		if not is_finite(freshness) or freshness <= 0.0 or freshness > FirstFlame.CoastalCamp.GREENS_FRESH_SECONDS:
			return false
		camp.stored_greens.append(freshness)
	for index: int in range(camp.residents.size()):
		var resident: FirstFlame.CoastalCamp.Resident = camp.residents[index]
		var saved_resident: Variant = saved["residents"].get(resident.display_name)
		if not CheckpointFile.write_fields(resident, COAST_RESIDENT_FIELDS, saved_resident):
			return false
		var knows_drying: Variant = saved_resident.get("knows_drying", false)
		if not knows_drying is bool:
			return false
		resident.knows_drying = knows_drying
		if not _index_in(resident.activity, FirstFlame.CoastalCamp.Activity.size()):
			return false
		if (resident.activity == FirstFlame.CoastalCamp.Activity.TRADING) != (index == camp.trade_resident):
			return false
		if camp._busy_drying(index) and resident.activity != FirstFlame.CoastalCamp.Activity.AT_CAMP:
			return false
	return true

static func _restore_coastal_drying(camp: FirstFlame.CoastalCamp, saved: Variant) -> bool:
	if not saved is Dictionary or not saved.get("stock") is PackedFloat64Array or not saved.get("batch") is Dictionary:
		return false
	if not CheckpointFile.write_fields(camp, COAST_DRYING_FIELDS, saved.get("state")):
		return false
	if camp.kindling < 0 or camp.completed_birch_trades < 0 or camp.completed_dried_trades < camp.completed_birch_trades or camp.completed_dried_trades > camp.completed_trades:
		return false
	if camp.trade_to_birch and (not camp.trade_dried or camp.trade_forest_pickup):
		return false
	if camp.trade_via_home and not camp.trade_to_birch:
		return false
	if camp.trade_kindling and (not camp.trade_to_birch or not camp.trade_returning or camp.trade_wood or camp.trade_greens > 0.0):
		return false
	for freshness: float in saved["stock"]:
		if not is_finite(freshness) or freshness <= 0.0 or freshness > FirstFlame.CoastalCamp.DRIED_GREENS_FRESH_SECONDS:
			return false
		camp.stored_dried_greens.append(freshness)
	if saved["batch"].is_empty():
		return true
	var batch := FirstFlame.CoastalCamp.DryingBatch.new(-1, false)
	if not CheckpointFile.write_fields(batch, DRYING_BATCH_FIELDS, saved["batch"]):
		return false
	if not _index_in(batch.worker_index, camp.residents.size()) or not _index_in(batch.stage, FirstFlame.CoastalCamp.DryingBatch.Stage.size()):
		return false
	if batch.fresh_left < 0.0 or batch.dry_left < 0.0 or batch.exposure < 0.0 or batch.exposure > FirstFlame.CoastalCamp.DRYING_SECONDS:
		return false
	camp.drying_batch = batch
	return true

static func _save_neighbor(sim: FirstFlame) -> Dictionary:
	var hosts := {}
	for host in sim.neighbor.residents:
		hosts[host.display_name] = CheckpointFile.read_fields(host, HOST_FIELDS)
		hosts[host.display_name]["dry_storage"] = CheckpointFile.read_fields(host, HOST_STORAGE_FIELDS)
		hosts[host.display_name]["knows_birch_kindling"] = host.knows_birch_kindling
		hosts[host.display_name]["scraper"] = CheckpointFile.read_fields(host, BIRCH_SCRAPER_FIELDS)
		hosts[host.display_name]["scraper_guide"] = host.scraper_guide
		hosts[host.display_name]["tuber_storage"] = CheckpointFile.read_fields(host, BIRCH_TUBER_RESIDENT_FIELDS)
	return {
		"state": CheckpointFile.read_fields(sim.neighbor, NEIGHBOR_FIELDS),
		"reported": sim.neighbor_contact_reported,
		"hosts": hosts,
		"dry_storage": CheckpointFile.read_fields(sim.neighbor, BIRCH_STORAGE_FIELDS),
		"dried_greens_freshness": sim.neighbor.dried_greens_freshness,
		"tuber_regrow_left": sim.neighbor.tuber_regrow_left,
		"whole_tuber_left": sim.neighbor.whole_tuber_left,
		"tuber_comparison": {} if sim.neighbor.tuber_comparison == null else CheckpointFile.read_fields(sim.neighbor.tuber_comparison, BIRCH_TUBER_TRIAL_FIELDS),
	}

static func _restore_neighbor(sim: FirstFlame, value: Variant) -> bool:
	if not value is Dictionary or not value.get("reported") is bool or not value.get("hosts") is Dictionary:
		return false
	if not CheckpointFile.write_fields(sim.neighbor, NEIGHBOR_FIELDS, value.get("state")):
		return false
	if sim.neighbor.food < 0 or sim.neighbor.berries < 0 or sim.neighbor.berries > FirstFlame.NeighborCamp.BERRY_CAPACITY:
		return false
	if value.has("dry_storage"):
		if not CheckpointFile.write_fields(sim.neighbor, BIRCH_STORAGE_FIELDS, value["dry_storage"]):
			return false
		if sim.neighbor.covered_food_freshness > 0.0 and sim.neighbor.food == 0:
			return false
	var dried: Variant = value.get("dried_greens_freshness", 0.0)
	if not _finite_number(dried) or dried < 0.0 or dried > FirstFlame.CoastalCamp.DRIED_GREENS_FRESH_SECONDS:
		return false
	if dried > 0.0 and sim.neighbor.food <= int(sim.neighbor.covered_food_freshness > 0.0):
		return false
	sim.neighbor.dried_greens_freshness = dried
	var tuber_regrow: Variant = value.get("tuber_regrow_left", 0.0)
	if not _finite_number(tuber_regrow) or tuber_regrow < 0.0 or tuber_regrow > FirstFlame.NeighborCamp.TUBER_REGROW_SECONDS:
		return false
	sim.neighbor.tuber_regrow_left = tuber_regrow
	for host in sim.neighbor.residents:
		var saved: Variant = value["hosts"].get(host.display_name)
		if not CheckpointFile.write_fields(host, HOST_FIELDS, saved):
			return false
		if not _index_in(host.activity, FirstFlame.NeighborCamp.Activity.size()):
			return false
		if saved.has("dry_storage") and not CheckpointFile.write_fields(host, HOST_STORAGE_FIELDS, saved["dry_storage"]):
			return false
		var knows_birch_kindling: Variant = saved.get("knows_birch_kindling", false)
		if not knows_birch_kindling is bool:
			return false
		host.knows_birch_kindling = knows_birch_kindling
		if saved.has("scraper") and not CheckpointFile.write_fields(host, BIRCH_SCRAPER_FIELDS, saved["scraper"]):
			return false
		var scraper_guide: Variant = saved.get("scraper_guide", -1)
		if not _optional_index(scraper_guide, sim.neighbor.residents.size()):
			return false
		host.scraper_guide = scraper_guide
		if saved.has("tuber_storage") and not CheckpointFile.write_fields(host, BIRCH_TUBER_RESIDENT_FIELDS, saved["tuber_storage"]):
			return false
		var activity := FirstFlame.NeighborCamp.Activity
		var holds_tuber: bool = host.activity in [activity.FETCHING_SCRAPER_MATERIALS, activity.PREPARING_TUBER]
		if holds_tuber != (host.tuber_freshness > 0.0) or host.tuber_freshness < 0.0 or host.tuber_freshness > FirstFlame.NeighborCamp.TUBER_FRESH_SECONDS:
			return false
		var working: bool = host.activity >= activity.GATHERING_TUBER and host.activity <= activity.PREPARING_TUBER
		if (host.knows_scraper or working) and host.scraper_teacher.is_empty():
			return false
		if (host.scraper_guide >= 0) != (host.activity == activity.WATCHING_SCRAPER):
			return false
		if not _index_in(host.tuber_intent, FirstFlame.NeighborCamp.TuberIntent.size()):
			return false
		if host.tuber_intent != FirstFlame.NeighborCamp.TuberIntent.MEAL and (not host.knows_scraper or host.activity not in [activity.GATHERING_TUBER, activity.PREPARING_TUBER]):
			return false
		if (host.knows_whole_tuber_storage or host.activity in [activity.CHECKING_TUBER_SAMPLES, activity.TAKING_STORED_TUBER]) and not host.knows_scraper:
			return false
	for host: FirstFlame.NeighborCamp.Resident in sim.neighbor.residents:
		if host.scraper_guide < 0:
			continue
		var guide := sim.neighbor.residents[host.scraper_guide]
		if guide == host or not guide.knows_scraper or guide.activity != FirstFlame.NeighborCamp.Activity.PREPARING_TUBER or not host.scraper_teacher.is_empty():
			return false
	sim.neighbor_contact_reported = value["reported"]
	return _restore_birch_tuber_storage(sim.neighbor, value)

static func _restore_birch_tuber_storage(camp: FirstFlame.NeighborCamp, value: Dictionary) -> bool:
	var stored: Variant = value.get("whole_tuber_left", 0.0)
	if not _finite_number(stored) or stored < 0.0 or stored > FirstFlame.NeighborCamp.TUBER_FRESH_SECONDS:
		return false
	camp.whole_tuber_left = stored
	var saved: Variant = value.get("tuber_comparison", {})
	if not saved is Dictionary:
		return false
	var checker: int = -1
	if not saved.is_empty():
		var comparison := FirstFlame.NeighborCamp.TuberComparison.new(-1, 0.0)
		if not CheckpointFile.write_fields(comparison, BIRCH_TUBER_TRIAL_FIELDS, saved) or not _index_in(comparison.worker_index, camp.residents.size()):
			return false
		if comparison.whole_left <= 0.0 or comparison.whole_left > FirstFlame.NeighborCamp.TUBER_FRESH_SECONDS:
			return false
		if comparison.peeled_left < 0.0 or comparison.peeled_left > minf(comparison.whole_left, FirstFlame.NeighborCamp.PEELED_TUBER_FRESH_SECONDS):
			return false
		if not camp.residents[comparison.worker_index].knows_scraper:
			return false
		camp.tuber_comparison = comparison
		if comparison.peeled_left == 0.0:
			checker = comparison.worker_index
	for index: int in camp.residents.size():
		if camp.residents[index].activity == FirstFlame.NeighborCamp.Activity.CHECKING_TUBER_SAMPLES and index != checker:
			return false
	return true

static func _save_lesson(sim: FirstFlame) -> Dictionary:
	if sim._lesson == null:
		return {}
	return {
		"guide": sim.residents.find(sim._lesson.guide), "learner": sim.residents.find(sim._lesson.learner),
		"source": sim._lesson.source_index, "deadline": sim._lesson.expires_at,
	}

static func _save_trial(sim: FirstFlame) -> Dictionary:
	if sim._storage_trial == null:
		return {}
	return {
		"observer": sim.residents.find(sim._storage_trial.observer),
		"comparison_age": sim._storage_trial.comparison_age,
		"portion": -1 if sim._storage_trial.portion == null else sim.food_pile.find(sim._storage_trial.portion),
	}

static func load_saved() -> Dictionary:
	var snapshot := CheckpointFile.read(SAVE_PATH, SAVE_VERSION)
	if snapshot.has("error"):
		return snapshot
	var sim := _restore(snapshot)
	if sim == null:
		return {"error": "The First Flame checkpoint is incomplete or damaged."}
	var clock: Dictionary = snapshot["clock"]
	if not is_equal_approx(sim.elapsed, clock["tick"] * SimulationClock.TICK_SECONDS):
		return {"error": "The checkpoint clock and world do not match."}
	return {"simulation": sim, "clock": clock, "camera": snapshot["camera"]}

static func _restore(snapshot: Dictionary) -> FirstFlame:
	var sim := FirstFlame.new()
	if not CheckpointFile.write_fields(sim, WORLD_FIELDS, snapshot.get("world")):
		return null
	var next_home_root: Variant = snapshot.get("next_home_root", 0.0)
	if not _finite_number(next_home_root) or next_home_root < 0.0:
		return null
	sim.next_home_root = next_home_root
	var home_tuber: Variant = snapshot.get("home_birch_tuber_left", 0.0)
	if not _finite_number(home_tuber) or home_tuber < 0.0 or home_tuber > FirstFlame.NeighborCamp.TUBER_FRESH_SECONDS:
		return null
	sim.home_birch_tuber_left = home_tuber
	if not _index_in(sim.fire, FirstFlame.Fire.size()):
		return null
	var sources: Variant = snapshot.get("sources")
	var residents: Variant = snapshot.get("residents")
	var portions: Variant = snapshot.get("food_pile")
	# Each update appends food sources so older saved indices keep their meaning.
	var source_count: int = sim.shore_greens_source_index
	var saved_coast: Variant = snapshot.get("coastal_camp")
	if saved_coast is Dictionary:
		source_count = sim.ridge_root_source_index if saved_coast.has("drying") else sim.dried_greens_source_index
	var saved_ridge: Variant = snapshot.get("ridge")
	if saved_ridge is Dictionary and saved_ridge.has("root_state"):
		source_count = sim.food_sources.size()
	if not sources is Array or sources.size() != source_count or not residents is Dictionary or not portions is Array:
		return null
	if snapshot.has("coastal_camp"):
		if not _restore_coast(sim.coastal_camp, snapshot["coastal_camp"]):
			return null
		if sim.coastal_camp.trade_resident >= 0 and not sim.coast_reported:
			return null

	for index: int in range(source_count):
		var source := sim.food_sources[index]
		if not CheckpointFile.write_fields(source, SOURCE_FIELDS, sources[index]) or source.portions < 0 or source.portions > source.capacity:
			return null
	for saved in portions:
		if not saved is Dictionary or not _index_in(saved.get("source_index"), source_count):
			return null
		var portion := FirstFlame.StoredPortion.new(saved["source_index"], 0.0, FirstFlame.FoodStorage.OPEN_GROUND)
		if not CheckpointFile.write_fields(portion, PORTION_FIELDS, saved) or not _index_in(portion.storage, FirstFlame.FoodStorage.size()):
			return null
		sim.food_pile.append(portion)

	for resident in sim.residents:
		if not _restore_resident(sim, resident, residents.get(resident.display_name)):
			return null
	if not _copy_indices(sim.sites_explored, snapshot.get("sites_explored"), FirstFlame.SCOUT_SITES.size()):
		return null
	if not snapshot.get("route_seed") is int or not snapshot.get("route_state") is int:
		return null
	sim._route_choices.seed = snapshot["route_seed"]
	sim._route_choices.state = snapshot["route_state"]
	if snapshot.has("birch_camp") and not _restore_neighbor(sim, snapshot["birch_camp"]):
		return null
	if not _restore_settlement_phases(sim, snapshot.get("settlement_phases")):
		return null
	if snapshot.has("trade") and not CheckpointFile.write_fields(sim, TRADE_FIELDS, snapshot["trade"]):
		return null
	if snapshot.has("kindling_trade") and not CheckpointFile.write_fields(sim, KINDLING_TRADE_FIELDS, snapshot["kindling_trade"]):
		return null
	if snapshot.has("birch_fire") and not CheckpointFile.write_fields(sim, BIRCH_FIRE_FIELDS, snapshot["birch_fire"]):
		return null
	if snapshot.has("social"):
		if not CheckpointFile.write_fields(sim, SOCIAL_FIELDS, snapshot["social"]):
			return null
		var saved_visit: Variant = snapshot.get("active_visit")
		if not saved_visit is Dictionary:
			return null
		if not saved_visit.is_empty():
			var visit := FirstFlame.CampVisit.new()
			if not CheckpointFile.write_fields(visit, VISIT_FIELDS, saved_visit):
				return null
			var count: int = sim.neighbor.residents.size() if visit.from_birch else sim.residents.size()
			if not _index_in(visit.traveler_index, count) or not _index_in(visit.purpose, FirstFlame.VisitPurpose.size()):
				return null
			visit.carries_trade_stick = snapshot.get("visit_trade_stick", false)
			var carries_kindling: Variant = snapshot.get("visit_trade_kindling", false)
			if not carries_kindling is bool or (carries_kindling and visit.purpose != FirstFlame.VisitPurpose.KINDLING_TRADE):
				return null
			var wood_payment: Variant = snapshot.get("visit_kindling_payment_wood", false)
			if not wood_payment is bool:
				return null
			if wood_payment and (visit.purpose != FirstFlame.VisitPurpose.KINDLING_TRADE or carries_kindling or visit.cargo_freshness > 0.0):
				return null
			if visit.purpose == FirstFlame.VisitPurpose.KINDLING_TRADE and not visit.from_birch:
				return null
			if visit.purpose == FirstFlame.VisitPurpose.TUBER_TRADE:
				if not CheckpointFile.write_fields(visit, TUBER_TRADE_FIELDS, snapshot.get("visit_tuber_trade")) or not visit.from_birch:
					return null
				if visit.whole_tuber_left < 0.0 or visit.whole_tuber_left > FirstFlame.NeighborCamp.TUBER_FRESH_SECONDS:
					return null
				if (visit.tuber_payment_wood and (not visit.returning or visit.whole_tuber_left > 0.0)) or (not visit.returning and visit.whole_tuber_left <= 0.0):
					return null
			visit.carries_kindling = carries_kindling
			visit.kindling_payment_wood = wood_payment
			if snapshot.has("visit_fire_lesson"):
				if not CheckpointFile.write_fields(visit, FIRE_LESSON_FIELDS, snapshot["visit_fire_lesson"]):
					return null
				if not visit.fire_lesson_host.is_empty() and (visit.from_birch or visit.returning):
					return null
			if snapshot.has("visitor_storage_lesson"):
				if not CheckpointFile.write_fields(visit, VISITOR_STORAGE_LESSON_FIELDS, snapshot["visitor_storage_lesson"]):
					return null
				if not _optional_index(visit.storage_guide, sim.residents.size()):
					return null
				if visit.storage_guide >= 0 and (not visit.from_birch or visit.returning):
					return null
			if visit.kindling_payment_wood and not visit.returning and visit.storage_guide < 0:
				return null
			sim.active_visit = visit
	var saved_trial: Variant = snapshot.get("birch_storage_trial", {})
	if not saved_trial is Dictionary:
		return null
	if not saved_trial.is_empty():
		var trial := FirstFlame.BirchStorageTrial.new(-1)
		if not CheckpointFile.write_fields(trial, BIRCH_TRIAL_FIELDS, saved_trial):
			return null
		if not _index_in(trial.learner_index, sim.neighbor.residents.size()) or not _index_in(trial.stage, FirstFlame.BirchStorageTrial.Stage.size()):
			return null
		sim.birch_storage_trial = trial
	if not _restore_birch_lesson(sim, snapshot.get("birch_storage_lesson", {})):
		return null
	if not _restore_birch_kindling(sim, snapshot):
		return null
	if not _valid_kindling_trade(sim):
		return null
	if not _restore_links(sim, snapshot):
		return null
	if not _restore_ridge(sim, snapshot.get("ridge")):
		return null
	if snapshot.has("food_names"):
		if not sim.food_names.restore(snapshot["food_names"], source_count, sim.elapsed):
			return null
	else:
		sim.food_names.languages.start_tracking_at(sim.elapsed)
		sim.restore_existing_food_names()
	var expected_camps: int = FirstFlame.FoodNames.Camp.size() if sim.ridge.founded() else FirstFlame.FoodNames.Camp.RIDGE
	if sim.food_names.vocabularies.size() != expected_camps:
		return null
	sim.restore_scraper_names()
	return sim

static func _restore_settlement_phases(sim: FirstFlame, saved: Variant) -> bool:
	if saved == null:
		# Existing checkpoints may already have populated camps from the earlier scout-activation system.
		var birch_active: bool = sim.neighbor_contact_reported or sim.sites_explored.has(FirstFlame.NEIGHBOR_SCOUT_INDEX)
		var coast_active: bool = sim.coast_reported or sim.sites_explored.has(FirstFlame.COAST_SCOUT_INDEX)
		sim.birch_settlement = FirstFlame.SettlementPhase.SETTLED if birch_active else FirstFlame.SettlementPhase.CLEARING
		sim.coast_settlement = FirstFlame.SettlementPhase.SETTLED if coast_active else FirstFlame.SettlementPhase.CLEARING
		for camp: int in [FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.FoodNames.Camp.TIDEPOOL]:
			if sim.settlement_phase(camp) == FirstFlame.SettlementPhase.CLEARING:
				sim._place_household_at_clearing(camp)
		return true
	if not saved is Array or saved.size() != 2:
		return false
	for phase: Variant in saved:
		if not _index_in(phase, FirstFlame.SettlementPhase.size()):
			return false
	sim.birch_settlement = saved[0]
	sim.coast_settlement = saved[1]
	if sim.neighbor_contact_reported and not sim.camp_present(FirstFlame.FoodNames.Camp.BIRCH):
		return false
	return sim.coastal_camp.trade_resident < 0 or sim.camp_present(FirstFlame.FoodNames.Camp.TIDEPOOL)

static func _save_ridge(ridge: FirstFlame.RidgeSettlement) -> Dictionary:
	var saved := CheckpointFile.read_fields(ridge, RIDGE_FIELDS)
	saved["founder"] = CheckpointFile.read_fields(ridge.founder, RIDGE_MEMBER_FIELDS)
	saved["newcomer"] = CheckpointFile.read_fields(ridge.newcomer, RIDGE_MEMBER_FIELDS)
	saved["founder"]["storage_teacher_name"] = ridge.founder.storage_teacher_name
	saved["newcomer"]["storage_teacher_name"] = ridge.newcomer.storage_teacher_name
	saved["open_food"] = PackedFloat64Array(ridge.open_food)
	saved["covered_food"] = PackedFloat64Array(ridge.covered_food)
	saved["storage_instruction"] = {} if ridge.storage_instruction == null else CheckpointFile.read_fields(ridge.storage_instruction, RIDGE_STORAGE_FIELDS)
	if ridge.storage_instruction != null:
		saved["storage_instruction"]["guide_origin"] = ridge.storage_instruction.guide_origin
	saved["visit_state"] = CheckpointFile.read_fields(ridge, RIDGE_VISIT_STATE_FIELDS)
	saved["storage_visit"] = {} if ridge.storage_visit == null else CheckpointFile.read_fields(ridge.storage_visit, RIDGE_VISIT_FIELDS)
	saved["root_state"] = CheckpointFile.read_fields(ridge, RIDGE_ROOT_FIELDS)
	saved["founder"]["root_work"] = CheckpointFile.read_fields(ridge.founder, ROOT_WORK_FIELDS)
	saved["newcomer"]["root_work"] = CheckpointFile.read_fields(ridge.newcomer, ROOT_WORK_FIELDS)
	saved["founder"]["fiber_work"] = CheckpointFile.read_fields(ridge.founder, FIBER_WORK_FIELDS)
	saved["newcomer"]["fiber_work"] = CheckpointFile.read_fields(ridge.newcomer, FIBER_WORK_FIELDS)
	saved["founder"]["scraper"] = CheckpointFile.read_fields(ridge.founder, SCRAPER_FIELDS)
	saved["newcomer"]["scraper"] = CheckpointFile.read_fields(ridge.newcomer, SCRAPER_FIELDS)
	saved["founder"]["scraper_teacher_name"] = ridge.founder.scraper_teacher_name
	saved["newcomer"]["scraper_teacher_name"] = ridge.newcomer.scraper_teacher_name
	return saved

static func _restore_ridge(sim: FirstFlame, saved: Variant) -> bool:
	var ridge := sim.ridge
	if saved != null and not CheckpointFile.write_fields(ridge, RIDGE_FIELDS, saved):
		return false
	var shelf_life: float = sim.food_sources[FirstFlame.RED_BERRY_SOURCE_INDEX].shelf_life
	if saved != null:
		if saved.has("root_state") and not CheckpointFile.write_fields(ridge, RIDGE_ROOT_FIELDS, saved["root_state"]):
			return false
		if ridge.roots < 0 or ridge.roots > FirstFlame.RidgeSettlement.ROOT_CAPACITY or ridge.home_root_left < 0.0 or ridge.home_root_left > FirstFlame.RidgeSettlement.ROOT_FRESH_SECONDS:
			return false
		if saved.has("founder"):
			if not CheckpointFile.write_fields(ridge.founder, RIDGE_MEMBER_FIELDS, saved.get("founder")):
				return false
			if not CheckpointFile.write_fields(ridge.newcomer, RIDGE_MEMBER_FIELDS, saved.get("newcomer")):
				return false
			var founder_teacher: Variant = saved["founder"].get("storage_teacher_name", "")
			var newcomer_teacher: Variant = saved["newcomer"].get("storage_teacher_name", "")
			if not founder_teacher is String or not newcomer_teacher is String:
				return false
			ridge.founder.storage_teacher_name = founder_teacher
			ridge.newcomer.storage_teacher_name = newcomer_teacher
			if saved["founder"].has("root_work") and not CheckpointFile.write_fields(ridge.founder, ROOT_WORK_FIELDS, saved["founder"]["root_work"]):
				return false
			if saved["newcomer"].has("root_work") and not CheckpointFile.write_fields(ridge.newcomer, ROOT_WORK_FIELDS, saved["newcomer"]["root_work"]):
				return false
			if saved["founder"].has("fiber_work") and not CheckpointFile.write_fields(ridge.founder, FIBER_WORK_FIELDS, saved["founder"]["fiber_work"]):
				return false
			if saved["newcomer"].has("fiber_work") and not CheckpointFile.write_fields(ridge.newcomer, FIBER_WORK_FIELDS, saved["newcomer"]["fiber_work"]):
				return false
			if saved["founder"].has("scraper") and not CheckpointFile.write_fields(ridge.founder, SCRAPER_FIELDS, saved["founder"]["scraper"]):
				return false
			if saved["newcomer"].has("scraper") and not CheckpointFile.write_fields(ridge.newcomer, SCRAPER_FIELDS, saved["newcomer"]["scraper"]):
				return false
			var founder_scraper_teacher: Variant = saved["founder"].get("scraper_teacher_name", "")
			var newcomer_scraper_teacher: Variant = saved["newcomer"].get("scraper_teacher_name", "")
			if not founder_scraper_teacher is String or not newcomer_scraper_teacher is String:
				return false
			ridge.founder.scraper_teacher_name = founder_scraper_teacher
			ridge.newcomer.scraper_teacher_name = newcomer_scraper_teacher
			if not _restore_ridge_food(ridge.open_food, saved.get("open_food"), shelf_life):
				return false
			if not _restore_ridge_food(ridge.covered_food, saved.get("covered_food"), shelf_life):
				return false
		else:
			# The first Ridge Camp checkpoints stored the founder and pantry directly.
			var legacy := {"resident_index": saved.get("founder_index"), "phase": saved.get("phase"), "carried_food": saved.get("carried_food")}
			var legacy_food: Variant = saved.get("food")
			if not CheckpointFile.write_fields(ridge.founder, RIDGE_MEMBER_FIELDS, legacy) or not legacy_food is int or legacy_food < 0 or legacy_food > 3:
				return false
			for portion: int in range(legacy_food):
				ridge.open_food.append(shelf_life)
	if ridge.berries < 0 or ridge.berries > FirstFlame.RidgeSettlement.BERRY_CAPACITY or ridge.covered_food.size() > 2:
		return false
	for member: FirstFlame.RidgeSettlement.Member in [ridge.founder, ridge.newcomer]:
		if not _index_in(member.phase, FirstFlame.RidgeSettlement.Phase.size()) or not _optional_index(member.resident_index, sim.residents.size()):
			return false
		if (member.phase == FirstFlame.RidgeSettlement.Phase.INACTIVE) != (member.resident_index == -1) or member.carried_food < 0.0 or member.carried_food > shelf_life:
			return false
		if member.root_left < 0.0 or member.root_left > FirstFlame.RidgeSettlement.ROOT_FRESH_SECONDS or member.root_work_seconds < 0.0:
			return false
		if member.fiber_work_seconds < 0.0 or member.extra_berries_left < 0.0 or member.extra_berries_left > shelf_life:
			return false
		if member.knows_fiber_carrying and not member.has_fiber_bundle:
			return false
		if member.knows_scraper and not member.has_scraper:
			return false
		if member.extra_berries_left > 0.0 and (not member.has_fiber_bundle or member.phase != FirstFlame.RidgeSettlement.Phase.BRINGING_FOOD):
			return false
	if ridge.newcomer.resident_index >= 0 and (not ridge.founded() or ridge.newcomer.resident_index == ridge.founder.resident_index):
		return false
	if ridge.founder.phase == FirstFlame.RidgeSettlement.Phase.VISITING_HOME and ridge.newcomer.phase == FirstFlame.RidgeSettlement.Phase.VISITING_HOME:
		return false
	for index: int in range(sim.residents.size()):
		var resident: FirstFlame.Resident = sim.residents[index]
		if (resident.task == FirstFlame.Task.RIDGE_SETTLER) != (index in [ridge.founder.resident_index, ridge.newcomer.resident_index]):
			return false
		if resident.task == FirstFlame.Task.RIDGE_SETTLER and sim._scout == resident:
			return false
	if saved != null:
		if not _restore_ridge_visit(sim, saved) or not _restore_ridge_storage(sim, saved.get("storage_instruction", {}), shelf_life):
			return false
	var visit := ridge.storage_visit
	var home_guide: int = visit.guide_index if visit != null and visit.origin == FirstFlame.RidgeSettlement.GuideOrigin.HOME else -1
	for index: int in range(sim.residents.size()):
		if (sim.residents[index].task == FirstFlame.Task.VISITING_RIDGE) != (index == home_guide):
			return false
	if visit != null and visit.phase == FirstFlame.RidgeSettlement.StorageVisit.Phase.TEACHING:
		var lesson := ridge.storage_instruction
		if lesson == null or lesson.guide_origin != visit.origin or lesson.guide_index != visit.guide_index:
			return false
		if lesson.stage > FirstFlame.RidgeSettlement.StorageInstruction.Stage.SHOW_COVER:
			return false
	return true

static func _restore_ridge_visit(sim: FirstFlame, saved: Dictionary) -> bool:
	var ridge := sim.ridge
	if saved.has("visit_state") and not CheckpointFile.write_fields(ridge, RIDGE_VISIT_STATE_FIELDS, saved["visit_state"]):
		return false
	var saved_visit: Variant = saved.get("storage_visit", {})
	if not saved_visit is Dictionary:
		return false
	if saved_visit.is_empty():
		return true
	if not ridge.newcomer.arrived():
		return false
	var visit := FirstFlame.RidgeSettlement.StorageVisit.new(-1, FirstFlame.RidgeSettlement.GuideOrigin.HOME)
	if not CheckpointFile.write_fields(visit, RIDGE_VISIT_FIELDS, saved_visit):
		return false
	if not _index_in(visit.phase, FirstFlame.RidgeSettlement.StorageVisit.Phase.size()) or visit.wait_seconds < 0.0:
		return false
	if visit.origin not in [FirstFlame.RidgeSettlement.GuideOrigin.HOME, FirstFlame.RidgeSettlement.GuideOrigin.BIRCH]:
		return false
	if visit.origin == FirstFlame.RidgeSettlement.GuideOrigin.BIRCH:
		if not _index_in(visit.guide_index, sim.neighbor.residents.size()):
			return false
		if sim.active_visit != null and sim.active_visit.from_birch and sim.active_visit.traveler_index == visit.guide_index:
			return false
	else:
		if not _index_in(visit.guide_index, sim.residents.size()):
			return false
	if not sim._ridge_storage_guide(visit.origin, visit.guide_index).knows_dry_storage:
		return false
	ridge.storage_visit = visit
	return true

static func _restore_ridge_storage(sim: FirstFlame, saved: Variant, shelf_life: float) -> bool:
	if not saved is Dictionary:
		return false
	if saved.is_empty():
		return true
	var ridge := sim.ridge
	if not ridge.founded() or not ridge.newcomer.arrived():
		return false
	var lesson := FirstFlame.RidgeSettlement.StorageInstruction.new(-1, -1)
	if not CheckpointFile.write_fields(lesson, RIDGE_STORAGE_FIELDS, saved):
		return false
	var origin: Variant = saved.get("guide_origin", FirstFlame.RidgeSettlement.GuideOrigin.RIDGE)
	if not _index_in(origin, FirstFlame.RidgeSettlement.GuideOrigin.size()):
		return false
	lesson.guide_origin = origin
	var members: Array[int] = [ridge.founder.resident_index, ridge.newcomer.resident_index]
	if lesson.learner_index not in members:
		return false
	if not _index_in(lesson.stage, FirstFlame.RidgeSettlement.StorageInstruction.Stage.size()):
		return false
	if lesson.open_left < 0.0 or lesson.open_left > shelf_life or lesson.covered_left < 0.0 or lesson.covered_left > shelf_life:
		return false
	var learner: FirstFlame.Resident = sim.residents[lesson.learner_index]
	if learner.knows_dry_storage:
		return false
	var guide_count: int = sim.neighbor.residents.size() if origin == FirstFlame.RidgeSettlement.GuideOrigin.BIRCH else sim.residents.size()
	if not _index_in(lesson.guide_index, guide_count):
		return false
	if origin != FirstFlame.RidgeSettlement.GuideOrigin.BIRCH and lesson.guide_index == lesson.learner_index:
		return false
	if origin == FirstFlame.RidgeSettlement.GuideOrigin.RIDGE and lesson.guide_index not in members:
		return false
	if origin == FirstFlame.RidgeSettlement.GuideOrigin.HOME and lesson.guide_index in members:
		return false
	var guide := sim._ridge_storage_guide(lesson.guide_origin, lesson.guide_index)
	if not guide.knows_dry_storage:
		return false
	if lesson.stage <= FirstFlame.RidgeSettlement.StorageInstruction.Stage.SHOW_COVER:
		if origin != FirstFlame.RidgeSettlement.GuideOrigin.RIDGE:
			var visit := ridge.storage_visit
			if visit == null or visit.phase != FirstFlame.RidgeSettlement.StorageVisit.Phase.TEACHING:
				return false
	else:
		var member := sim._ridge_member(lesson.learner_index)
		if member.storage_teacher_name.is_empty():
			if origin != FirstFlame.RidgeSettlement.GuideOrigin.RIDGE or learner.storage_teacher != lesson.guide_index:
				return false
			member.storage_teacher_name = guide.display_name
	for member: FirstFlame.RidgeSettlement.Member in [ridge.founder, ridge.newcomer]:
		if lesson.busy(member.resident_index) and member.phase != FirstFlame.RidgeSettlement.Phase.CAMP:
			return false
	ridge.storage_instruction = lesson
	return true

static func _restore_ridge_food(pantry: Array[float], saved: Variant, shelf_life: float) -> bool:
	if not saved is PackedFloat64Array:
		return false
	for remaining: float in saved:
		if not is_finite(remaining) or remaining <= 0.0 or remaining > shelf_life:
			return false
		pantry.append(remaining)
	return true

static func _valid_kindling_trade(sim: FirstFlame) -> bool:
	if sim.home_kindling < 0 or sim.home_unpacked_kindling < 0 or sim.completed_kindling_trades < 0 or sim.completed_kindling_trades > sim.completed_trades:
		return false
	if sim.active_visit != null and sim.active_visit.carries_kindling and sim.birch_kindling_stock >= FirstFlame.BIRCH_KINDLING_CAPACITY:
		return false
	return sim.home_kindling_total() <= FirstFlame.HOME_KINDLING_CAPACITY

static func _restore_birch_kindling(sim: FirstFlame, snapshot: Dictionary) -> bool:
	if snapshot.has("birch_kindling"):
		if not CheckpointFile.write_fields(sim, BIRCH_KINDLING_FIELDS, snapshot["birch_kindling"]):
			return false
		if sim.birch_kindling_stock < 0 or sim.birch_kindling_stock > FirstFlame.BIRCH_KINDLING_CAPACITY:
			return false
	var saved: Variant = snapshot.get("birch_kindling_work", {})
	if not saved is Dictionary:
		return false
	if saved.is_empty():
		return true
	var work := FirstFlame.BirchKindlingWork.new(-1)
	if not CheckpointFile.write_fields(work, KINDLING_WORK_FIELDS, saved):
		return false
	if not _index_in(work.worker_index, sim.neighbor.residents.size()) or not _index_in(work.stage, FirstFlame.BirchKindlingWork.Stage.size()):
		return false
	var visit := sim.active_visit
	if visit != null and visit.from_birch and visit.traveler_index == work.worker_index:
		return false
	if sim.birch_storage_lesson != null or (sim.birch_storage_trial != null and sim.birch_storage_trial.learner_index == work.worker_index):
		return false
	if work.stage == FirstFlame.BirchKindlingWork.Stage.SEARCHING and sim.birch_kindling_stock == 0:
		return false
	sim.birch_kindling_work = work
	return true

static func _restore_birch_lesson(sim: FirstFlame, saved: Variant) -> bool:
	if not saved is Dictionary:
		return false
	if saved.is_empty():
		return true
	var lesson := FirstFlame.BirchStorageLesson.new(-1, -1)
	if not CheckpointFile.write_fields(lesson, BIRCH_LESSON_FIELDS, saved):
		return false
	var camp_size: int = sim.neighbor.residents.size()
	if not _index_in(lesson.guide_index, camp_size) or not _index_in(lesson.learner_index, camp_size):
		return false
	if lesson.guide_index == lesson.learner_index or sim.birch_storage_trial != null:
		return false
	var visit := sim.active_visit
	if visit != null and visit.from_birch and visit.traveler_index in [lesson.guide_index, lesson.learner_index]:
		return false
	if not sim.neighbor.residents[lesson.guide_index].knows_dry_storage:
		return false
	if not sim.neighbor.residents[lesson.learner_index].dry_storage_teacher.is_empty():
		return false
	sim.birch_storage_lesson = lesson
	return true

static func _restore_resident(sim: FirstFlame, resident: FirstFlame.Resident, saved: Variant) -> bool:
	if not CheckpointFile.write_fields(resident, RESIDENT_FIELDS, saved):
		return false
	# Version one checkpoints made before storage lessons have no lesson fields.
	if saved.has("storage_lesson") and not CheckpointFile.write_fields(resident, STORAGE_LESSON_FIELDS, saved["storage_lesson"]):
		return false
	if saved.has("scout_guidance") and not CheckpointFile.write_fields(resident, SCOUT_GUIDANCE_FIELDS, saved["scout_guidance"]):
		return false
	if saved.has("neighbor_contact") and not CheckpointFile.write_fields(resident, CONTACT_FIELDS, saved["neighbor_contact"]):
		return false
	var birch_fire_teacher: Variant = saved.get("birch_fire_teacher", "")
	if not birch_fire_teacher is String:
		return false
	resident.birch_fire_teacher = birch_fire_teacher
	if saved.has("birch_kindling") and not CheckpointFile.write_fields(resident, HOME_KINDLING_FIELDS, saved["birch_kindling"]):
		return false
	if saved.has("tide_forage") and not CheckpointFile.write_fields(resident, TIDE_FORAGE_FIELDS, saved["tide_forage"]):
		return false
	if saved.has("ridge_opinion") and not CheckpointFile.write_fields(resident, RIDGE_OPINION_FIELDS, saved["ridge_opinion"]):
		return false
	if saved.has("ridge_cutting") and not CheckpointFile.write_fields(resident, ROOT_KNOWLEDGE_FIELDS, saved["ridge_cutting"]):
		return false
	if saved.has("home_scraper") and not CheckpointFile.write_fields(resident, HOME_SCRAPER_FIELDS, saved["home_scraper"]):
		return false
	if saved.has("home_tuber") and not CheckpointFile.write_fields(resident, HOME_TUBER_FIELDS, saved["home_tuber"]):
		return false
	if resident.knows_home_scraper and (resident.home_scraper_teacher.is_empty() or not resident.knows_ridge_cutting):
		return false
	if resident.task in [FirstFlame.Task.GATHERING_HOME_ROOT, FirstFlame.Task.PREPARING_HOME_ROOT] and not resident.knows_ridge_cutting:
		return false
	if (resident.home_root_fresh_until > 0.0) != (resident.task == FirstFlame.Task.PREPARING_HOME_ROOT) or resident.home_root_fresh_until < 0.0:
		return false
	if resident.ridge_reports < 0 or resident.next_ridge_review < 0.0:
		return false
	if resident.carried_shore_greens < 0.0 or resident.carried_shore_greens > FirstFlame.CoastalCamp.GREENS_FRESH_SECONDS:
		return false
	if resident.carried_shore_greens > 0.0 and resident.task != FirstFlame.Task.RETURNING_FROM_TIDE_POOL:
		return false
	if resident.task in [FirstFlame.Task.FETCHING_SHORE_GREENS, FirstFlame.Task.RETURNING_FROM_TIDE_POOL] and resident.scout_target != FirstFlame.COAST_SCOUT_INDEX:
		return false
	var kindling_task: bool = resident.task in [FirstFlame.Task.BRINGING_FIRE_MATERIALS, FirstFlame.Task.TRYING_TO_IGNITE, FirstFlame.Task.RETURNING_KINDLING]
	if resident.carrying_ignition_kindling and (not kindling_task or not resident.made_stone_spark):
		return false
	if resident.task == FirstFlame.Task.RETURNING_KINDLING and not resident.carrying_ignition_kindling:
		return false
	if not _optional_index(resident.suggested_scout_site, FirstFlame.SCOUT_SITES.size()):
		return false
	if not _optional_index(resident.storage_teacher, sim.residents.size()):
		return false
	if (resident.task == FirstFlame.Task.JOINING_STORAGE_LESSON or resident.saw_dry_storage_lesson) and resident.storage_teacher == -1:
		return false
	var food_count: int = sim.food_sources.size()
	if not _index_in(resident.task, FirstFlame.Task.size()) or not _index_in(resident.food_destination, FirstFlame.FoodStorage.size()):
		return false
	if not _optional_index(resident.food_target, food_count) or not _optional_index(resident.scout_target, FirstFlame.SCOUT_SITES.size()):
		return false
	if resident.task in [FirstFlame.Task.SCOUTING, FirstFlame.Task.RETURNING_FROM_SCOUT, FirstFlame.Task.FETCHING_COCONUTS] and resident.scout_target == -1:
		return false
	if resident.task == FirstFlame.Task.VISITING_NEIGHBOR_CAMP and resident.scout_target != FirstFlame.NEIGHBOR_SCOUT_INDEX:
		return false
	if resident.task in [FirstFlame.Task.FETCHING_FOOD, FirstFlame.Task.BRINGING_FOOD, FirstFlame.Task.WAITING_FOR_SAMPLE] and resident.food_target == -1:
		return false
	if not _copy_indices(resident.sampled_food, saved.get("sampled_food"), food_count) \
		or not _copy_indices(resident.unfamiliar_leaves, saved.get("unfamiliar_leaves"), food_count) \
		or not _copy_indices(resident.practiced_lessons, saved.get("practiced_lessons"), food_count):
		return false
	if not _copy_indexed_values(resident.food_knowledge, saved.get("food_knowledge"), food_count, TYPE_INT) \
		or not _copy_indexed_values(resident.field_lessons, saved.get("field_lessons"), food_count, TYPE_STRING) \
		or not _copy_indexed_values(resident.open_spoilage_ages, saved.get("open_spoilage_ages"), food_count, TYPE_FLOAT):
		return false
	for knowledge: int in resident.food_knowledge.values():
		if not _index_in(knowledge, FirstFlame.FoodKnowledge.size()):
			return false
	var memories: Variant = saved.get("scout_memories")
	if not memories is Dictionary:
		return false
	for site in memories:
		if not _index_in(site, FirstFlame.SCOUT_SITES.size()):
			return false
		var memory := FirstFlame.ScoutMemory.new()
		if not CheckpointFile.write_fields(memory, MEMORY_FIELDS, memories[site]):
			return false
		resident.scout_memories[site] = memory
	return true

static func _restore_links(sim: FirstFlame, snapshot: Dictionary) -> bool:
	var people: int = sim.residents.size()
	if not _optional_index(snapshot.get("scout"), people) or not _optional_index(snapshot.get("shell_worker"), people):
		return false
	if snapshot["scout"] != -1:
		sim._scout = sim.residents[snapshot["scout"]]
	for resident: FirstFlame.Resident in sim.residents:
		if resident.task in [FirstFlame.Task.FETCHING_SHORE_GREENS, FirstFlame.Task.RETURNING_FROM_TIDE_POOL] and resident != sim._scout:
			return false
	if snapshot["shell_worker"] != -1:
		sim._shell_worker = sim.residents[snapshot["shell_worker"]]

	var lesson: Variant = snapshot.get("lesson")
	var trial: Variant = snapshot.get("storage_trial")
	if not lesson is Dictionary or not trial is Dictionary:
		return false
	if not lesson.is_empty():
		if not _index_in(lesson.get("guide"), people) or not _index_in(lesson.get("learner"), people) \
			or not _index_in(lesson.get("source"), sim.food_sources.size()) or not _finite_number(lesson.get("deadline")):
			return false
		sim._lesson = FirstFlame.ForagingLesson.new(sim.residents[lesson["guide"]], sim.residents[lesson["learner"]], lesson["source"], lesson["deadline"])
	if not trial.is_empty():
		if not _index_in(trial.get("observer"), people) or not _optional_index(trial.get("portion"), sim.food_pile.size()) \
			or not _finite_number(trial.get("comparison_age")):
			return false
		sim._storage_trial = FirstFlame.StorageTrial.new(sim.residents[trial["observer"]], trial["comparison_age"] - 1.0)
		if trial["portion"] != -1:
			sim._storage_trial.portion = sim.food_pile[trial["portion"]]
	return true

static func _copy_indices(target: Array[int], value: Variant, limit: int) -> bool:
	if not value is PackedInt32Array:
		return false
	for index: int in value:
		if not _index_in(index, limit):
			return false
		target.append(index)
	return true

static func _copy_indexed_values(target: Dictionary, value: Variant, limit: int, value_type: int) -> bool:
	if not value is Dictionary:
		return false
	for index in value:
		if not _index_in(index, limit) or typeof(value[index]) != value_type:
			return false
		if value_type == TYPE_FLOAT and not is_finite(value[index]):
			return false
		target[index] = value[index]
	return true

static func _index_in(value: Variant, limit: int) -> bool:
	return value is int and value >= 0 and value < limit

static func _optional_index(value: Variant, limit: int) -> bool:
	return value is int and (value == -1 or _index_in(value, limit))

static func _finite_number(value: Variant) -> bool:
	return value is float and is_finite(value)
