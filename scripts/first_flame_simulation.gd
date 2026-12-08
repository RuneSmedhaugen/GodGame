extends RefCounted

const NeighborCamp = preload("res://scripts/neighbor_camp.gd")
const CoastalCamp = preload("res://scripts/coastal_camp.gd")
const FoodNames = preload("res://scripts/food_names.gd")
const Topic = FoodNames.Topic
const RidgeSettlement = preload("res://scripts/ridge_settlement.gd")

enum Fire { COLD, EMBERS, BURNING }
enum Task {
	WAITING, WATCHING, FETCHING_DRY, FETCHING_DAMP, BRINGING_DRY, BRINGING_DAMP,
	FETCHING_FOOD, BRINGING_FOOD, EATING, WAITING_FOR_SAMPLE, RECOVERING,
	FOLLOWING_FORAGER, RETURNING_FROM_LESSON, CHECKING_OVERHANG,
	TRYING_STONES, GATHERING_IGNITION_FUEL, BRINGING_FIRE_MATERIALS, TRYING_TO_IGNITE,
	SCOUTING, RETURNING_FROM_SCOUT, FETCHING_COCONUTS, TRYING_SHELL_BY_HAND, FETCHING_POUNDING_STONE, CRACKING_SHELL,
	COLLECTING_STORAGE_SAMPLE, MOVING_FOOD_UNDER_COVER,
	SHOWING_DRY_STORAGE, JOINING_STORAGE_LESSON,
	VISITING_NEIGHBOR_CAMP, SOCIAL_VISIT,
	RETURNING_KINDLING, COLLECTING_TRADE_KINDLING, STORING_KINDLING,
	FETCHING_SHORE_GREENS, RETURNING_FROM_TIDE_POOL,
	RIDGE_SETTLER,
	VISITING_RIDGE,
	TRYING_RIDGE_ROOT,
	GATHERING_HOME_ROOT, PREPARING_HOME_ROOT,
	PREPARING_BIRCH_TUBER,
}
enum FoodKnowledge { UNKNOWN, HEARD_SAFE, SAFE, WARNED, GOT_SICK }
enum LeafShape { NONE, ROUND, FORKED }
enum FoodStorage { OPEN_GROUND, OVERHANG, IN_TRANSIT }
enum VisitPurpose { GREETING, GIFT, REQUEST, TRADE, KINDLING_TRADE, TUBER_TRADE }
enum SettlementPhase { CLEARING, MIGRATING, SETTLED }

const BRANCH := Vector2(0.0, -2.0)
const DRY_STICKS := Vector2(3.0, -4.0)
const DAMP_STICKS := Vector2(-2.7, -1.0)
const FOREST_STICKS := Vector2(-16.0, -17.0)
const FOOD_STORE := Vector2(0.0, 2.8)
const OVERHANG_STORE := Vector2(6.5, 4.6)
const STONE_SITE := Vector2(8.9, -2.9)
const HOME_ROOT_PATCH := Vector2(-9.5, 6.0)
const HOME_ROOT_REGROW_SECONDS: float = 55.0
const SHELL_SITE := Vector2(1.3, 0.4)
const COAST_SITE := Vector2(72.0, 25.0)
const NEIGHBOR_SITE := Vector2(-47.0, 38.0)
const NEIGHBOR_PATCH := Vector2(-53.0, 33.0)
const BIRCH_OPEN_STORE := NEIGHBOR_SITE + Vector2(0.0, 2.8)
const BIRCH_COVERED_STORE := NEIGHBOR_SITE + Vector2(5.5, 0.5)
const BIRCH_DEADFALL := NEIGHBOR_SITE + Vector2(2.0, -7.0)
const BIRCH_TUBER_PATCH := NEIGHBOR_SITE + Vector2(-7.0, 3.0)
const BIRCH_KINDLING_CAPACITY: int = 3
const BIRCH_KINDLING_REGROW_SECONDS: float = 34.0
const HOME_KINDLING_CAPACITY: int = 2
const HOME_KINDLING_STORE := BRANCH + Vector2(1.9, 1.4)
const BIRCH_OPEN_FRESH_SECONDS: float = 24.0
const SCOUT_SITES: Array[Vector2] = [Vector2(-21.0, 10.0), COAST_SITE, Vector2(40.0, -28.0), NEIGHBOR_SITE]
const SCOUT_NAMES: Array[String] = ["West ridge", "Far coast", "North hollow", "South woodland"]
const COAST_SCOUT_INDEX: int = 1
const NEIGHBOR_SCOUT_INDEX: int = 3
const VISIT_INTERVAL: float = 22.0
const VISIT_PATIENCE: float = 8.0
const RED_BERRY_SOURCE_INDEX: int = 0
const GROVE_BERRY_SOURCE_INDEX: int = 4
const SCOUT_RECOVERY_SECONDS: float = 7.0
const COAST_REVIEW_SECONDS: float = 19.0
const SHELL_ATTEMPT_SECONDS: float = 2.5
const OVERHANG_CAPACITY: int = 3
const NEAR_DRY_CAPACITY: int = 6
const FOREST_DRY_CAPACITY: int = 12
const MEAL_HUNGER: float = 0.53
const MEAL_VALUE: float = 0.56
const SAMPLE_DELAY: float = 3.0
const SICK_SECONDS: float = 24.0
const PANTRY_TARGET: int = 3
const DAMP_GROUND_SECONDS: float = 24.0
const DAMP_SPOILAGE_RATE: float = 2.4
const OVERHANG_SPOILAGE_RATE: float = 0.68
const GOING_SOFT_SECONDS: float = 6.0
const PILE_NOTICE_RADIUS: float = 2.25
const RISKY_SAMPLE_HUNGER: float = 0.76
const RED_BERRY_COLOR := Color("#d94f68")
const WALK_SPEED: float = 3.0
const WITNESS_RADIUS: float = 4.2
const COLD_START: float = 12.0
const NATURAL_SPARK: float = 16.0
const RAIN_START: float = 44.0
const RAIN_END: float = 53.0
const SECOND_SPARK: float = 64.0
const OPENING_END: float = 80.0
const MAX_FUEL: float = 16.0
const TENDING_THRESHOLD: float = 8.0
const STONE_ATTEMPT_SECONDS: float = 2.0
const IGNITION_ATTEMPT_SECONDS: float = 2.5

class FoodSource:
	var label: String
	var position: Vector2
	var color: Color
	var mushroom: bool
	var causes_illness: bool
	var leaf_shape: LeafShape
	var hard_shell: bool
	var capacity: int
	var portions: int
	var shelf_life: float
	var regrow_time: float = 0.0

	func _init(name: String, location: Vector2, tint: Color, is_mushroom: bool, is_harmful: bool, stock: int, leaves: LeafShape = LeafShape.NONE, shell: bool = false) -> void:
		label = name
		position = location
		color = tint
		mushroom = is_mushroom
		causes_illness = is_harmful
		leaf_shape = leaves
		hard_shell = shell
		capacity = stock
		portions = stock
		shelf_life = 32.0 if mushroom else 24.0

	func leaf_description() -> String:
		match leaf_shape:
			LeafShape.ROUND: return "round leaves"
			LeafShape.FORKED: return "forked leaves"
		return ""

	func looks_similar_to(other: FoodSource) -> bool:
		return leaf_shape != LeafShape.NONE and other.leaf_shape != LeafShape.NONE and color == other.color

class StoredPortion:
	var source_index: int
	var storage: FoodStorage
	var age_seconds: float = 0.0
	var freshness_left: float
	var damp_exposure: float = 0.0

	func _init(index: int, shelf_life: float, location: FoodStorage) -> void:
		source_index = index
		freshness_left = shelf_life
		storage = location

class ScoutMemory:
	var trips: int = 0
	var last_seconds: float = 0.0
	var last_finds: int = 0
	var average_seconds: float = 0.0
	var average_finds: float = 0.0
	var average_hunger_gain: float = 0.0

	func record_trip(seconds: float, finds: int, hunger_gain: float) -> void:
		var weight: float = 1.0 if trips == 0 else 0.55
		average_seconds = lerpf(average_seconds, seconds, weight)
		average_finds = lerpf(average_finds, float(finds), weight)
		average_hunger_gain = lerpf(average_hunger_gain, hunger_gain, weight)
		last_seconds = seconds
		last_finds = finds
		trips += 1

class Resident:
	var display_name: String
	var start: Vector2
	var watch_spot: Vector2
	var position: Vector2
	var previous_position: Vector2
	var curiosity_delay: float
	var watch_seconds: float = 0.0
	var cold_seconds: float = 0.0
	var task: Task = Task.WAITING
	var noticed_fire: bool = false
	var saw_dry_tending: bool = false
	var tried_damp: bool = false
	var knows_tending: bool = false
	var knows_ember_recovery: bool = false
	var whisper_pending: bool = false
	var has_heard_whisper: bool = false
	var noticed_cold_branch: bool = false
	var ignition_hint: bool = false
	var tried_dull_stones: bool = false
	var made_stone_spark: bool = false
	var saw_ignition: bool = false
	var birch_fire_teacher: String = ""
	var kindling_guide: String = ""
	var knows_birch_kindling: bool = false
	var carrying_ignition_kindling: bool = false
	var knows_ignition: bool = false
	var fire_experiment_time: float = 0.0
	var scout_target: int = -1
	var suggested_scout_site: int = -1
	var scouting_whisper_until: float = 0.0
	var guided_scout_trip: bool = false
	var guidance_trust: float = 0.0
	var waits_for_guidance: float = 0.0
	var next_independent_scout: float = 0.0
	var knows_ridge_cutting: bool = false
	var ridge_cutting_teacher: String = ""
	var ridge_cutting_seconds: float = 0.0
	var home_scraper_teacher: String = ""
	var knows_home_scraper: bool = false
	var birch_tuber_teacher: String = ""
	var knows_birch_tuber_preparation: bool = false
	var home_root_fresh_until: float = 0.0
	var ridge_reports: int = 0
	var next_ridge_review: float = 0.0
	var scouting_whisper_status: String = ""
	var neighbor_host: String = ""
	var heard_about_neighbor: bool = false
	var neighbor_visit_until: float = 0.0
	var scout_departure_time: float = 0.0
	var scout_departure_hunger: float = 0.0
	var scout_memories: Dictionary[int, ScoutMemory] = {}
	var next_coast_review: float = 0.0
	var last_decline_context: int = -1
	var carried_coconuts: int = 0
	var visited_coast: bool = false
	var knows_coast: bool = false
	var coastal_tide_teacher: String = ""
	var knows_coastal_tide: bool = false
	var coastal_forage_seconds: float = 0.0
	var carried_shore_greens: float = 0.0
	var tried_shell_by_hand: bool = false
	var saw_shell_pounding: bool = false
	var knows_shell_pounding: bool = false
	var has_pounding_stone: bool = false
	var shell_work_time: float = 0.0
	var uses_forest_sticks: bool = false
	var hunger: float
	var food_target: int = -1
	var sample_until: float = 0.0
	var sick_until: float = 0.0
	var next_food_experiment: float
	var food_knowledge: Dictionary[int, int] = {}
	var sampled_food: Array[int] = []
	var unfamiliar_leaves: Array[int] = []
	var field_lessons: Dictionary[int, String] = {}
	var practiced_lessons: Array[int] = []
	var practice_after: float = 0.0
	var noticed_spoiled_food: bool = false
	var noticed_damp_spoilage: bool = false
	var open_spoilage_ages: Dictionary[int, float] = {}
	var food_destination: FoodStorage = FoodStorage.OPEN_GROUND
	var knows_dry_storage: bool = false
	var storage_teacher: int = -1
	var saw_dry_storage_lesson: bool = false
	var storage_lesson_until: float = 0.0
	var storage_lesson_progress: float = 0.0
	var storage_lesson_at_cover: bool = false
	var next_storage_trial: float = 0.0

	func _init(person_name: String, start_position: Vector2, fire_position: Vector2, hesitation: float, starting_hunger: float) -> void:
		display_name = person_name
		start = start_position
		watch_spot = fire_position
		position = start
		previous_position = start
		curiosity_delay = hesitation
		hunger = starting_hunger
		next_food_experiment = 42.0 + hesitation * 3.0

	func knows_food(index: int) -> int:
		return food_knowledge.get(index, FoodKnowledge.UNKNOWN)

class StorageTrial:
	var observer: Resident
	var comparison_age: float
	var portion: StoredPortion

	func _init(initiator: Resident, previous_age: float) -> void:
		observer = initiator
		comparison_age = previous_age + 1.0

class CampVisit:
	var from_birch: bool = false
	var traveler_index: int = -1
	var purpose: VisitPurpose = VisitPurpose.GREETING
	var returning: bool = false
	var wait_seconds: float = 0.0
	var cargo_freshness: float = 0.0
	var carries_trade_stick: bool = false
	var carries_kindling: bool = false
	var kindling_payment_wood: bool = false
	var whole_tuber_left: float = 0.0
	var tuber_payment_wood: bool = false
	var fire_lesson_host: String = ""
	var fire_lesson_until: float = 0.0
	var storage_guide: int = -1
	var storage_at_cover: bool = false
	var storage_talk_seconds: float = 0.0

class BirchStorageTrial:
	enum Stage { GATHERING, OPEN_PILE, SHELTER, WAITING, CHECK_OPEN, CHECK_COVER }

	var learner_index: int
	var stage: Stage = Stage.GATHERING
	var sampled_at: float = 0.0

	func _init(index: int) -> void:
		learner_index = index

class BirchStorageLesson:
	var guide_index: int
	var learner_index: int
	var at_cover: bool = false
	var talk_seconds: float = 0.0

	func _init(guide: int, learner: int) -> void:
		guide_index = guide
		learner_index = learner

class BirchKindlingWork:
	enum Stage { SEARCHING, CARRYING, TRYING }

	var worker_index: int
	var stage: Stage = Stage.SEARCHING
	var seconds_at_site: float = 0.0

	func _init(worker: int) -> void:
		worker_index = worker

class ForagingLesson:
	var guide: Resident
	var learner: Resident
	var source_index: int
	var expires_at: float

	func _init(forager: Resident, student: Resident, patch_index: int, deadline: float) -> void:
		guide = forager
		learner = student
		source_index = patch_index
		expires_at = deadline

var residents: Array[Resident] = [
	Resident.new("Ari", Vector2(-5, 2), BRANCH + Vector2(-1.35, 1.15), 1.0, 0.19),
	Resident.new("Bo", Vector2(5, 3), BRANCH + Vector2(1.10, 1.35), 3.0, 0.11),
	Resident.new("Nia", Vector2(0, 5), BRANCH + Vector2(0.15, -1.8), 5.0, 0.07),
]
var food_sources: Array[FoodSource] = [
	FoodSource.new("Red berries", Vector2(9.0, -8.0), RED_BERRY_COLOR, false, false, 6, LeafShape.ROUND),
	FoodSource.new("Pale berries", Vector2(-7.0, -6.5), Color("#d9c1d4"), false, true, 5),
	FoodSource.new("Amber caps", Vector2(18.0, -16.0), Color("#dc9452"), true, false, 5),
	FoodSource.new("Spotted caps", Vector2(-22.0, -10.0), Color("#7899d5"), true, true, 5),
	FoodSource.new("Grove berries", Vector2(17.5, 9.0), RED_BERRY_COLOR, false, false, 5, LeafShape.ROUND),
	FoodSource.new("Bend berries", Vector2(11.5, 6.5), RED_BERRY_COLOR, false, true, 5, LeafShape.FORKED),
]
var coconut_source_index: int = -1
var shore_greens_source_index: int = -1
var dried_greens_source_index: int = -1
var ridge_root_source_index: int = -1
var next_home_root: float = 0.0
var home_birch_tuber_left: float = 0.0
var speech_bubbles: Dictionary[String, Dictionary] = {}
var birch_settlement: SettlementPhase = SettlementPhase.CLEARING
var coast_settlement: SettlementPhase = SettlementPhase.CLEARING
var coastal_camp := CoastalCamp.new()
var food_names := FoodNames.new()
var ridge := RidgeSettlement.new()
var neighbor := NeighborCamp.new(NEIGHBOR_SITE, NEIGHBOR_PATCH)
var neighbor_contact_reported: bool = false
var active_visit: CampVisit
var next_visit_at: float = 0.0
var birch_visits_next: bool = true
var home_trusts_birch: float = 0.0
var birch_trusts_home: float = 0.0
var birch_sticks: int = 2
var birch_fuel: float = 16.0
var birch_wood_time: float = 0.0
var birch_practice_flame_until: float = 0.0
var birch_storage_trial: BirchStorageTrial
var birch_storage_lesson: BirchStorageLesson
var birch_kindling_work: BirchKindlingWork
var birch_kindling_stock: int = BIRCH_KINDLING_CAPACITY
var birch_kindling_regrow: float = 0.0
var next_birch_kindling_search: float = 0.0
var home_kindling: int = 0
var home_unpacked_kindling: int = 0
var trade_score: int = 0
var regular_trade_route: bool = false
var completed_trades: int = 0
var completed_kindling_trades: int = 0
var last_trade_success: float = 0.0
var coast_reported: bool = false
var unopened_coconuts: int = 0
var sites_explored: Array[int] = []
var elapsed: float = 0.0
var fire: Fire = Fire.COLD
var fuel: float = 0.0
var ember_seconds: float = 0.0
var dry_sticks: int = NEAR_DRY_CAPACITY
var damp_sticks: int = 4
var forest_sticks: int = FOREST_DRY_CAPACITY
var food_pile: Array[StoredPortion] = []
var damp_ground_seconds: float = 0.0
var food_lost_to_spoilage: int = 0
var divine_strikes: int = 0
var lightning_strikes: int = 0
var stone_sparks: int = 0
var times_fire_went_cold: int = 0
var journal := PackedStringArray()
var recap: String = ""
var recap_pending: bool = false
var _natural_spark_offered: bool = false
var _second_spark_offered: bool = false
var _shower_result: String = ""
var _near_stick_time: float = 0.0
var _forest_stick_time: float = 0.0
var _lesson: ForagingLesson
var _storage_trial: StorageTrial
var _scout: Resident
var _shell_worker: Resident
var _next_scout_at: float = 34.0
var _next_coconut_trip: float = 0.0
var _route_choices := RandomNumberGenerator.new()

var raining: bool:
	get:
		return elapsed >= RAIN_START and elapsed < RAIN_END

var stored_food: int:
	get:
		var usable: int = 0
		for portion: StoredPortion in food_pile:
			if portion.storage != FoodStorage.IN_TRANSIT and portion.freshness_left > 0.0:
				usable += 1
		return usable

var food_going_soft: int:
	get:
		var soft: int = 0
		for portion: StoredPortion in food_pile:
			if portion.storage != FoodStorage.IN_TRANSIT and portion.freshness_left > 0.0 and portion.freshness_left <= GOING_SOFT_SECONDS:
				soft += 1
		return soft

func storage_position(storage: FoodStorage) -> Vector2:
	return OVERHANG_STORE if storage == FoodStorage.OVERHANG else FOOD_STORE

func usable_food_at(storage: FoodStorage) -> int:
	var count: int = 0
	for portion: StoredPortion in food_pile:
		if portion.storage == storage and portion.freshness_left > 0.0:
			count += 1
	return count

func storage_experiment_status() -> String:
	for resident: Resident in residents:
		if resident.task == Task.SHOWING_DRY_STORAGE:
			return "%s is comparing the two food stores with a learner." % resident.display_name
	if _storage_trial == null:
		for resident: Resident in residents:
			if resident.saw_dry_storage_lesson and not resident.knows_dry_storage:
				return "%s has seen dry storage and can try it." % resident.display_name
		for resident: Resident in residents:
			if resident.knows_dry_storage:
				return "%s learned to use the overhang." % resident.display_name
		for resident: Resident in residents:
			if not resident.open_spoilage_ages.is_empty():
				return "%s is watching for food to try under cover." % resident.display_name
		return ""
	if _storage_trial.observer.task == Task.COLLECTING_STORAGE_SAMPLE:
		return "%s is going to the food pile to try cover." % _storage_trial.observer.display_name
	if _storage_trial.portion == null or _storage_trial.portion.storage == FoodStorage.IN_TRANSIT:
		return "%s is taking food under cover." % _storage_trial.observer.display_name
	var seconds_left: int = ceili(_storage_trial.comparison_age - _storage_trial.portion.age_seconds)
	if seconds_left > 0 and _storage_trial.portion.freshness_left > 0.0:
		return "%s will check under cover in %ds." % [_storage_trial.observer.display_name, seconds_left]
	return "%s can check the food under cover." % _storage_trial.observer.display_name

func _init() -> void:
	_route_choices.randomize()
	neighbor.open_store = BIRCH_OPEN_STORE
	neighbor.covered_store = BIRCH_COVERED_STORE
	neighbor.tuber_patch = BIRCH_TUBER_PATCH
	neighbor.scraper_materials = BIRCH_DEADFALL
	neighbor.scraper_worksite = BIRCH_OPEN_STORE
	neighbor.tuber_gathered.connect(_name_birch_scraper_topic.bind(Topic.WOODLAND_TUBER))
	neighbor.scraper_proven.connect(_name_birch_scraper_topic.bind(Topic.HANDLED_SCRAPER))
	neighbor.scraper_event.connect(_record)
	neighbor.scraper_demonstrated.connect(_share_birch_scraper_words)
	_place_household_at_clearing(FoodNames.Camp.BIRCH)
	_place_household_at_clearing(FoodNames.Camp.TIDEPOOL)
	coconut_source_index = food_sources.size()
	food_sources.append(FoodSource.new("Coconuts", COAST_SITE, Color("#9a6b46"), false, false, 6, LeafShape.NONE, true))
	shore_greens_source_index = food_sources.size()
	var shore_greens := FoodSource.new("Shore greens", CoastalCamp.TIDE_POOL, Color("#588b76"), false, false, 0)
	shore_greens.shelf_life = CoastalCamp.GREENS_FRESH_SECONDS
	food_sources.append(shore_greens)
	dried_greens_source_index = food_sources.size()
	var dried_greens := FoodSource.new("Dried shore greens", CoastalCamp.DRYING_ROCK, Color("#947855"), false, false, 0)
	dried_greens.shelf_life = CoastalCamp.DRIED_GREENS_FRESH_SECONDS
	food_sources.append(dried_greens)
	ridge_root_source_index = food_sources.size()
	food_sources.append(FoodSource.new("Ridge roots", RidgeSettlement.ROOT_PATCH, Color("#bd9568"), false, false, 0))
	_configure_food_naming()
	coastal_camp.observed.connect(_record_coastal_event)
	coastal_camp.food_identified.connect(_name_coastal_food)
	neighbor.berries_gathered.connect(_name_birch_berries)
	food_names.observed.connect(_record_food_name_event)
	food_names.spoken.connect(_say_topic)
	_record("Seven villagers gathered at the forest edge. They had no fire as night approached.")

func _configure_food_naming() -> void:
	var kinds := FoodNames.FolkNames.Kind
	for index: int in food_sources.size():
		var source := food_sources[index]
		if source.mushroom:
			food_names.food_name_kinds[index] = kinds.SICKENING_MUSHROOM if source.causes_illness else kinds.MUSHROOM
		elif source.causes_illness:
			food_names.food_name_kinds[index] = kinds.SOUR_FRUIT
	food_names.food_name_kinds[coconut_source_index] = kinds.SHELLED_FRUIT
	food_names.food_name_kinds[shore_greens_source_index] = kinds.SHORE_GREENS
	food_names.food_name_kinds[dried_greens_source_index] = kinds.DRIED_GREENS
	food_names.food_name_kinds[ridge_root_source_index] = kinds.ROOT

func food_name_key(source_index: int) -> int:
	var source: FoodSource = food_sources[source_index]
	if source.leaf_shape == LeafShape.ROUND and source.looks_similar_to(food_sources[RED_BERRY_SOURCE_INDEX]):
		return RED_BERRY_SOURCE_INDEX
	return source_index

func food_display_name(camp: int, source_index: int) -> String:
	return topic_translation(camp, food_name_key(source_index))

func food_reference(source_index: int) -> String:
	var local_name: String = food_display_name(FoodNames.Camp.HOME, source_index)
	if not local_name.is_empty():
		return "“%s”" % local_name
	var source := food_sources[source_index]
	if source.hard_shell:
		return "a hard-shelled fruit"
	if source.mushroom:
		return "a mushroom"
	if source.leaf_shape != LeafShape.NONE:
		return "some fruit"
	return "an unnamed food"

func camp_present(camp: int) -> bool:
	match camp:
		FoodNames.Camp.BIRCH: return birch_settlement == SettlementPhase.SETTLED
		FoodNames.Camp.TIDEPOOL: return coast_settlement == SettlementPhase.SETTLED
		FoodNames.Camp.RIDGE: return ridge.founded()
	return camp == FoodNames.Camp.HOME

func settlement_phase(camp: int) -> SettlementPhase:
	return birch_settlement if camp == FoodNames.Camp.BIRCH else coast_settlement

func household(camp: int) -> Array:
	return neighbor.residents if camp == FoodNames.Camp.BIRCH else coastal_camp.residents

func _set_settlement_phase(camp: int, phase: SettlementPhase) -> void:
	if camp == FoodNames.Camp.BIRCH:
		birch_settlement = phase
	else:
		coast_settlement = phase

func _clearing_household_seat(camp: int, index: int) -> Vector2:
	var center := Vector2(-3.7, 4.0) if camp == FoodNames.Camp.BIRCH else Vector2(4.3, 1.8)
	return center + Vector2(-0.65 + 1.3 * index, 0.0)

func _place_household_at_clearing(camp: int) -> void:
	var people := household(camp)
	for index: int in people.size():
		var person = people[index]
		person.position = _clearing_household_seat(camp, index)
		person.previous_position = person.position

func household_rations(camp: int) -> int:
	return neighbor.food if camp == FoodNames.Camp.BIRCH else coastal_camp.stored_berries

func _add_household_rations(camp: int, amount: int) -> void:
	if camp == FoodNames.Camp.BIRCH:
		neighbor.food += amount
	else:
		coastal_camp.stored_berries += amount

func _advance_household(camp: int, step: float) -> void:
	var people := household(camp)
	var phase := settlement_phase(camp)
	if phase == SettlementPhase.SETTLED:
		return
	var going: bool = phase == SettlementPhase.MIGRATING
	var arrived: bool = going
	for index: int in people.size():
		var person = people[index]
		person.previous_position = person.position
		person.hunger = minf(1.0, person.hunger + 0.0125 * step)
		if person.hunger >= MEAL_HUNGER and household_rations(camp) > 0:
			_add_household_rations(camp, -1)
			person.hunger = maxf(0.0, person.hunger - MEAL_VALUE)
		if going:
			person.position = person.position.move_toward(person.seat, WALK_SPEED * step)
			arrived = arrived and person.position == person.seat
			continue
		_advance_clearing_forager(camp, index, person, step)
	if arrived:
		_finish_household_migration(camp, people)
	elif not going:
		_consider_household_migration(camp, people)

func _advance_clearing_forager(camp: int, index: int, person: RefCounted, step: float) -> void:
	var seat := _clearing_household_seat(camp, index)
	var woodland: bool = camp == FoodNames.Camp.BIRCH
	var waiting: int = NeighborCamp.Activity.AT_CAMP if woodland else CoastalCamp.Activity.AT_CAMP
	var gathering: int = NeighborCamp.Activity.FORAGING if woodland else CoastalCamp.Activity.BERRIES
	var returning: int = NeighborCamp.Activity.RETURNING if woodland else CoastalCamp.Activity.RETURNING
	var source_index: int = GROVE_BERRY_SOURCE_INDEX if woodland else RED_BERRY_SOURCE_INDEX
	var source := food_sources[source_index]
	if person.activity == waiting and index == 0 and household_rations(camp) < 2 and source.portions > 0:
		person.activity = gathering
	var destination: Vector2 = source.position if person.activity == gathering else seat
	person.position = person.position.move_toward(destination, WALK_SPEED * step)
	if person.position != destination:
		return
	if person.activity == gathering:
		if source.portions > 0:
			source.portions -= 1
			person.activity = returning
			_name_discovery(FoodNames.Camp.HOME, source_index, person.display_name)
		else:
			person.activity = waiting
	elif person.activity == returning:
		_add_household_rations(camp, 1)
		person.activity = waiting

func _consider_household_migration(camp: int, people: Array) -> void:
	var southern: bool = camp == FoodNames.Camp.BIRCH
	var site: int = NEIGHBOR_SCOUT_INDEX if southern else COAST_SCOUT_INDEX
	var first_review: float = 135.0 if southern else 195.0
	if elapsed < first_review or household_rations(camp) < 2:
		return
	if not residents.any(func(scout: Resident) -> bool: return scout.scout_memories.has(site)):
		return
	var waiting: int = NeighborCamp.Activity.AT_CAMP if southern else CoastalCamp.Activity.AT_CAMP
	if people.any(func(person: RefCounted) -> bool: return person.activity != waiting or person.hunger > 0.65):
		return
	_set_settlement_phase(camp, SettlementPhase.MIGRATING)
	var reason: String = "berries and fallen wood in the south woodland" if southern else "coconuts and exposed tide pools along the coast"
	_record("%s and %s packed their berries and left the clearing after hearing about %s." % [people[0].display_name, people[1].display_name, reason])

func _finish_household_migration(camp: int, people: Array) -> void:
	_set_settlement_phase(camp, SettlementPhase.SETTLED)
	food_names.languages.inherit_speech(FoodNames.Camp.HOME, camp)
	for person in people:
		food_names.move_speaker(FoodNames.Camp.HOME, camp, person.display_name)
	if camp == FoodNames.Camp.BIRCH:
		neighbor_contact_reported = true
		next_visit_at = elapsed + VISIT_INTERVAL
		for resident: Resident in residents:
			if resident.task != Task.RIDGE_SETTLER:
				resident.heard_about_neighbor = true
	else:
		coastal_camp.next_trade = elapsed + VISIT_INTERVAL
	_record("%s and %s settled at %s. They brought the words they used in the clearing." % [people[0].display_name, people[1].display_name, camp_name(camp)])

func camp_name(camp: int) -> String:
	var speech := food_names.languages
	if camp < speech.speaking.size() and speech.speaking[camp]:
		return "%s Camp" % food_names.settlement_translation(camp)
	return ["First clearing", "Birch woods", "Tide pools", "West ridge"][camp]

func camp_spoken_name(camp: int) -> String:
	var speech := food_names.languages
	if camp >= speech.speaking.size() or not speech.speaking[camp]:
		return ""
	return speech.word_for(camp, "place:" + str(camp), 0)

func resident_camp(index: int) -> int:
	var settled: bool = (ridge.founder.resident_index == index and ridge.founder.arrived()) or (ridge.newcomer.resident_index == index and ridge.newcomer.arrived())
	return FoodNames.Camp.RIDGE if settled else FoodNames.Camp.HOME

func resident_has_proven_scraper(index: int) -> bool:
	if resident_camp(index) == FoodNames.Camp.RIDGE:
		return _ridge_member(index).knows_scraper
	return residents[index].knows_home_scraper

func restore_scraper_names() -> void:
	for index: int in residents.size():
		if resident_has_proven_scraper(index):
			food_names.remember_existing_name(resident_camp(index), Topic.HANDLED_SCRAPER, residents[index].display_name)
	for host: NeighborCamp.Resident in neighbor.residents:
		if host.knows_scraper:
			food_names.remember_existing_name(FoodNames.Camp.BIRCH, Topic.HANDLED_SCRAPER, host.display_name)

func suggest_food_name(resident_index: int, source_index: int, suggestion: String) -> bool:
	if resident_index < 0 or resident_index >= residents.size() or source_index < 0 or source_index >= food_sources.size():
		return false
	var person: String = residents[resident_index].display_name
	var camp: int = resident_camp(resident_index)
	return suggest_local_food_name(camp, source_index, person, suggestion)

func suggest_local_food_name(camp: int, source_index: int, person: String, suggestion: String) -> bool:
	if source_index < 0 or source_index >= food_sources.size():
		return false
	return suggest_translation(camp, food_name_key(source_index), person, suggestion)

func suggest_translation(camp: int, topic: int, person: String, suggestion: String) -> bool:
	if not camp_present(camp) or not (FoodNames.OBJECT_NAMES.has(topic) or (topic >= 0 and topic < food_sources.size())):
		return false
	if not food_names.whisper(camp, topic, person, suggestion):
		return false
	_record("You suggested “%s” to %s as a translation for %s." % [suggestion.strip_edges(), person, topic_label(topic).to_lower()])
	return true

func _name_birch_berries(person: String) -> void:
	_name_discovery(FoodNames.Camp.BIRCH, RED_BERRY_SOURCE_INDEX, person)

func _name_birch_scraper_topic(person: String, topic: int) -> void:
	food_names.discover(FoodNames.Camp.BIRCH, topic, person)

func _share_birch_scraper_words(teacher: String, learner: String) -> void:
	for topic: int in [Topic.HANDLED_SCRAPER, Topic.WOODLAND_TUBER]:
		food_names.pass_word(FoodNames.Camp.BIRCH, FoodNames.Camp.BIRCH, topic, teacher, learner)

func _name_coastal_food(person: String, food: int) -> void:
	var source_index: int = RED_BERRY_SOURCE_INDEX
	match food:
		CoastalCamp.NamedFood.SHORE_GREENS: source_index = shore_greens_source_index
		CoastalCamp.NamedFood.DRIED_GREENS: source_index = dried_greens_source_index
	_name_discovery(FoodNames.Camp.TIDEPOOL, source_index, person)

func _name_discovery(camp: int, source_index: int, person: String) -> void:
	food_names.discover(camp, food_name_key(source_index), person)

func topic_label(topic: int) -> String:
	if FoodNames.OBJECT_NAMES.has(topic):
		return FoodNames.OBJECT_NAMES[topic]
	var source := food_sources[topic]
	if source.hard_shell:
		return "Hard-shelled fruit"
	if source.mushroom:
		return "Mushroom"
	if source.leaf_shape != LeafShape.NONE:
		return "Fruit · %s" % source.leaf_description()
	return "Forage"

func topic_translation(camp: int, topic: int, word: String = "") -> String:
	if camp >= food_names.languages.speaking.size() or not food_names.languages.speaking[camp]:
		return ""
	return food_names.translation(camp, topic, word)

func _say_topic(camp: int, person: String, word: String, topic: int, accepted_suggestion: bool) -> void:
	_say(camp, person, word, topic_translation(camp, topic, word), accepted_suggestion)

func _say(camp: int, person: String, word: String, translation: String, accepted_suggestion: bool = false) -> void:
	if not food_names.languages.speaking[camp]:
		return
	var current: Dictionary = speech_bubbles.get(person, {})
	if not accepted_suggestion and elapsed < current.get("protected_until", 0.0):
		return
	speech_bubbles[person] = {"text": "“%s”\n%s" % [word, translation], "until": elapsed + 10.0,
		"protected_until": elapsed + 10.0 if accepted_suggestion else 0.0}

func _say_phrase(camp: int, person: String, meaning: String, translation: String) -> void:
	_say(camp, person, food_names.languages.word_for(camp, meaning), translation)

func restore_existing_food_names() -> void:
	for resident: Resident in residents:
		for index: int in resident.sampled_food:
			var key: int = food_name_key(index)
			food_names.remember_existing_name(FoodNames.Camp.HOME, key, resident.display_name)
	for host: CoastalCamp.Resident in coastal_camp.residents:
		if host.tasted_greens:
			food_names.remember_existing_name(FoodNames.Camp.TIDEPOOL, shore_greens_source_index, host.display_name)
		if host.knows_drying:
			food_names.remember_existing_name(FoodNames.Camp.TIDEPOOL, dried_greens_source_index, host.display_name)

func _record_food_name_event(camp: int, detail: String) -> void:
	if not camp_present(camp):
		return
	_record(detail)

func _visible_camp_objects(camp: int) -> Dictionary:
	match camp:
		FoodNames.Camp.HOME:
			var objects := {Topic.LOG: BRANCH, Topic.DRY_STICKS: DRY_STICKS, Topic.DAMP_STICKS: DAMP_STICKS,
				Topic.BRANCHES: FOREST_STICKS, Topic.STONES: STONE_SITE, Topic.OPEN_PILE: FOOD_STORE,
				Topic.ROCK_SHELTER: OVERHANG_STORE}
			if fire != Fire.COLD:
				objects[Topic.FIRE] = BRANCH
			if unopened_coconuts > 0:
				objects[Topic.SHELL_WORK] = SHELL_SITE
			return objects
		FoodNames.Camp.BIRCH:
			var objects := {Topic.OPEN_PILE: BIRCH_OPEN_STORE, Topic.ROCK_SHELTER: BIRCH_COVERED_STORE, Topic.BRANCHES: BIRCH_DEADFALL}
			if birch_fuel > 0.0:
				objects[Topic.FIRE] = NEIGHBOR_SITE
			return objects
		FoodNames.Camp.TIDEPOOL:
			var objects := {Topic.DRYING_ROCK: CoastalCamp.DRYING_ROCK, Topic.TIDE_POOL: CoastalCamp.TIDE_POOL}
			if coastal_camp.hearth_fuel > 0.0:
				objects[Topic.FIRE] = CoastalCamp.SITE
			return objects
	return {Topic.OPEN_PILE: RidgeSettlement.SITE, Topic.ROCK_SHELTER: RidgeSettlement.COVER,
		Topic.FIBERS: RidgeSettlement.FIBER_PATCH, Topic.BRANCHES: RidgeSettlement.HANDLE_SITE,
		Topic.STONES: RidgeSettlement.LOOSE_STONE, Topic.SLEEPING_MAT: RidgeSettlement.SITE + Vector2(1.0, 1.4)}

func _share_food_names(camp: int, people: Array, site: Vector2) -> void:
	var vocabulary: Dictionary = food_names.vocabularies[camp]
	var objects := _visible_camp_objects(camp)
	var nearby := PackedStringArray()
	for person in people:
		if camp == FoodNames.Camp.HOME and person is Resident and person.task == Task.RIDGE_SETTLER:
			continue
		if person.position.distance_to(site) <= 6.0:
			nearby.append(person.display_name)
		for topic: int in objects:
			if person.position.distance_to(objects[topic]) <= 3.0:
				food_names.discover(camp, topic, person.display_name)
	if nearby.size() >= 2 and elapsed >= 30.0 and vocabulary.values().any(func(entry: FoodNames.Entry) -> bool: return not entry.common.is_empty()):
		var new_speech: bool = food_names.languages.start_speaking(camp)
		if new_speech:
			_record("%s and %s began using shared words. Their camp took the name %s." % [nearby[0], nearby[1], camp_name(camp)])
		if new_speech or (floori(elapsed / 5.0) + camp) % 8 == 0:
			var speaker: String = nearby[floori(elapsed / 40.0) % nearby.size()]
			_say_phrase(camp, speaker, "hello", "Hello!")
	for food: int in vocabulary:
		var entry: FoodNames.Entry = vocabulary[food]
		for speaker in people:
			if camp == FoodNames.Camp.HOME and speaker is Resident and speaker.task == Task.RIDGE_SETTLER:
				continue
			if speaker.position.distance_to(site) > 6.0 or not entry.words.has(speaker.display_name):
				continue
			food_names.consider_whisper(camp, food, speaker.display_name)
			for listener in people:
				if camp == FoodNames.Camp.HOME and listener is Resident and listener.task == Task.RIDGE_SETTLER:
					continue
				if speaker != listener and speaker.position.distance_to(listener.position) <= WITNESS_RADIUS:
					food_names.pass_word(camp, camp, food, speaker.display_name, listener.display_name)

func exploration_status() -> String:
	if _scout != null:
		if _scout.task in [Task.FETCHING_SHORE_GREENS, Task.RETURNING_FROM_TIDE_POOL]:
			return "%s is on a trip to try the tide pools." % _scout.display_name
		if _scout.task == Task.FETCHING_COCONUTS:
			return "%s is returning to the coast for food." % _scout.display_name
		if _scout.task == Task.RETURNING_FROM_SCOUT:
			return "%s is on the way back from exploring." % _scout.display_name
		if _scout.task == Task.VISITING_NEIGHBOR_CAMP:
			return "%s is looking for someone at Birch Camp." % _scout.display_name
		return "%s is scouting %s." % [_scout.display_name, SCOUT_NAMES[_scout.scout_target].to_lower()]
	if coast_reported:
		return "Coast found · %d unopened coconuts at camp" % unopened_coconuts
	return "Places explored: %d" % sites_explored.size()

func call_lightning() -> bool:
	if fire == Fire.BURNING:
		return false
	divine_strikes += 1
	_strike_branch("Divine lightning struck the fallen branch.")
	return true

func can_whisper(index: int) -> bool:
	if index < 0 or index >= residents.size():
		return false
	var resident: Resident = residents[index]
	if resident.task in [Task.RIDGE_SETTLER, Task.VISITING_RIDGE] or not resident.noticed_fire or resident.sick_until > elapsed:
		return false
	if fire == Fire.COLD:
		return times_fire_went_cold > 0 and not resident.knows_ignition and not resident.ignition_hint \
			and not _working_on_ignition(resident) and resident.position.distance_to(BRANCH) <= 8.0
	return not resident.knows_tending and not resident.has_heard_whisper and resident.position.distance_to(BRANCH) <= WITNESS_RADIUS

func whisper(index: int) -> bool:
	if not can_whisper(index):
		return false
	var resident: Resident = residents[index]
	if fire == Fire.COLD:
		resident.ignition_hint = true
		_record("You whispered to %s to look for a spark among the loose stones." % resident.display_name)
		return true
	resident.whisper_pending = true
	resident.has_heard_whisper = true
	_record("You whispered to %s to try adding a stick. They still had to work out which one." % resident.display_name)
	return true

func can_renew_food(index: int) -> bool:
	return index >= 0 and index < food_sources.size() and food_sources[index].portions < food_sources[index].capacity

func renew_food(index: int) -> bool:
	if not can_renew_food(index):
		return false
	var source: FoodSource = food_sources[index]
	var amount: int = source.capacity - source.portions
	source.portions = source.capacity
	source.regrow_time = 0.0
	var witnesses := PackedStringArray()
	for resident: Resident in residents:
		if resident.position.distance_to(source.position) <= WITNESS_RADIUS:
			witnesses.append(resident.display_name)
	var detail: String = "No villager was nearby." if witnesses.is_empty() else "%s saw it happen." % ", ".join(witnesses)
	_record("You restored %d portions of %s. %s" % [amount, food_reference(index), detail])
	return true

func advance(step: float) -> void:
	var was_raining: bool = raining
	elapsed += step
	if home_birch_tuber_left > 0.0:
		home_birch_tuber_left = maxf(0.0, home_birch_tuber_left - step)
		if home_birch_tuber_left == 0.0:
			_record("The whole tuber from Birch spoiled at the clearing before anyone prepared it.")
	for camp: int in food_names.languages.advance(elapsed):
		_record_food_name_event(camp, "People at %s changed how they pronounced familiar words." % camp_name(camp))
		food_names.apply_local_sound_shift(camp)
	_regrow_supplies(step)
	_age_food_pile(step)
	if _lesson != null and (elapsed >= _lesson.expires_at or _lesson.guide.task != Task.FETCHING_FOOD):
		_end_field_lesson()
	if not was_raining and raining:
		_record("A shower hit the clearing. The open flame began to lose heat faster.")
	_update_fire(step)
	if not _natural_spark_offered and elapsed >= NATURAL_SPARK:
		_natural_spark_offered = true
		if fire == Fire.COLD:
			_strike_branch("Lightning from the passing storm lit the fallen branch.")
	if not _second_spark_offered and elapsed >= SECOND_SPARK:
		_second_spark_offered = true
		if fire == Fire.COLD:
			_strike_branch("A later lightning strike gave the camp another flame.")

	var tender: Resident = _choose_tender()
	var investigator: Resident = _choose_fire_investigator()
	ridge.regrow(step)
	for resident: Resident in residents:
		_advance_resident(resident, tender, investigator, step)
	_advance_household(FoodNames.Camp.BIRCH, step)
	_advance_household(FoodNames.Camp.TIDEPOOL, step)
	_advance_ridge_storage(step)
	_share_food_knowledge()
	_share_coast_route()
	var busy_hosts: Array[NeighborCamp.Resident] = []
	if active_visit != null and active_visit.from_birch:
		busy_hosts.append(neighbor.residents[active_visit.traveler_index])
	if birch_storage_trial != null and birch_storage_trial.stage != BirchStorageTrial.Stage.WAITING:
		busy_hosts.append(neighbor.residents[birch_storage_trial.learner_index])
	if birch_storage_lesson != null:
		busy_hosts.append(neighbor.residents[birch_storage_lesson.guide_index])
		busy_hosts.append(neighbor.residents[birch_storage_lesson.learner_index])
	if birch_kindling_work != null:
		busy_hosts.append(neighbor.residents[birch_kindling_work.worker_index])
	if ridge.storage_visit != null and ridge.storage_visit.origin == RidgeSettlement.GuideOrigin.BIRCH:
		busy_hosts.append(neighbor.residents[ridge.storage_visit.guide_index])
	if camp_present(FoodNames.Camp.BIRCH):
		neighbor.advance(step, false, busy_hosts)
		if birch_storage_lesson != null:
			_advance_birch_storage_lesson(step)
		else:
			_advance_birch_storage_trial(step)
			if birch_storage_trial == null:
				_start_birch_storage_lesson()
		_advance_birch_hearth(step)
		_advance_birch_kindling(step)
	_share_neighbor_story()
	_advance_social_visit(step)
	if camp_present(FoodNames.Camp.TIDEPOOL):
		coastal_camp.advance(step, elapsed, raining)
		_advance_coastal_trade(step)
	_advance_ridge_storage_visit(step)
	if ridge.founder.phase == RidgeSettlement.Phase.INACTIVE:
		_try_found_ridge()
	elif ridge.founded() and ridge.newcomer.phase == RidgeSettlement.Phase.INACTIVE:
		_try_join_ridge()
	if floori(elapsed / 5.0) != floori((elapsed - step) / 5.0):
		var clearing_people: Array = []
		clearing_people.append_array(residents)
		if birch_settlement == SettlementPhase.CLEARING:
			clearing_people.append_array(neighbor.residents)
		if coast_settlement == SettlementPhase.CLEARING:
			clearing_people.append_array(coastal_camp.residents)
		_share_food_names(FoodNames.Camp.HOME, clearing_people, FOOD_STORE)
		if camp_present(FoodNames.Camp.BIRCH):
			_share_food_names(FoodNames.Camp.BIRCH, neighbor.residents, NEIGHBOR_SITE)
		if camp_present(FoodNames.Camp.TIDEPOOL):
			_share_food_names(FoodNames.Camp.TIDEPOOL, coastal_camp.residents, CoastalCamp.SITE)
		if ridge.founded():
			var speakers: Array[Resident] = [residents[ridge.founder.resident_index]]
			if ridge.newcomer.arrived():
				speakers.append(residents[ridge.newcomer.resident_index])
			_share_food_names(FoodNames.Camp.RIDGE, speakers, RidgeSettlement.SITE)
	if was_raining and not raining:
		match fire:
			Fire.BURNING: _shower_result = "The flame survived the shower."
			Fire.EMBERS: _shower_result = "Only embers remained when the shower passed."
			_: _shower_result = "The branch was cold when the shower passed."
		_record(_shower_result)
	if recap.is_empty() and elapsed >= OPENING_END:
		_finish_opening()

func _advance_resident(resident: Resident, tender: Resident, investigator: Resident, step: float) -> void:
	if resident.task == Task.RIDGE_SETTLER:
		var member: RidgeSettlement.Member = ridge.founder if residents[ridge.founder.resident_index] == resident else ridge.newcomer
		if ridge.storage_instruction != null and ridge.storage_instruction.busy(member.resident_index):
			return
		_advance_ridge_member(resident, member, step)
		return
	if resident.task in [Task.SOCIAL_VISIT, Task.VISITING_RIDGE]:
		return
	resident.previous_position = resident.position
	if resident.suggested_scout_site != -1 and elapsed >= resident.scouting_whisper_until:
		_expire_scout_whisper(resident)
	resident.hunger = minf(1.0, resident.hunger + 0.0125 * step)
	if resident.task != Task.RECOVERING:
		if resident.position.distance_to(FOOD_STORE) <= PILE_NOTICE_RADIUS:
			_discard_spoiled_food(resident, FoodStorage.OPEN_GROUND)
		if resident.position.distance_to(OVERHANG_STORE) <= PILE_NOTICE_RADIUS:
			_observe_storage_trial(resident)
			_discard_spoiled_food(resident, FoodStorage.OVERHANG)
	var distance_to_fire: float = resident.position.distance_to(BRANCH)
	if fire == Fire.COLD and times_fire_went_cold > 0 and resident.noticed_fire and distance_to_fire <= 8.0:
		resident.noticed_cold_branch = true
	if elapsed >= COLD_START and (fire != Fire.BURNING or distance_to_fire > WITNESS_RADIUS):
		resident.cold_seconds += step
	if fire == Fire.BURNING and distance_to_fire <= WITNESS_RADIUS:
		resident.watch_seconds += step
		if not resident.noticed_fire:
			resident.noticed_fire = true
			_record("%s felt warmth near the burning branch." % resident.display_name)
	if _advance_fire_experiment(resident, step) or _advance_exploration_task(resident, step) or _advance_food_task(resident, step):
		return

	match resident.task:
		Task.FETCHING_DRY, Task.FETCHING_DAMP:
			var dry: bool = resident.task == Task.FETCHING_DRY
			var wood_source: Vector2 = DAMP_STICKS
			if dry:
				wood_source = FOREST_STICKS if resident.uses_forest_sticks else DRY_STICKS
			if _walk_to(resident, wood_source, step):
				if dry:
					if resident.uses_forest_sticks:
						forest_sticks -= 1
					else:
						dry_sticks -= 1
					resident.task = Task.BRINGING_DRY
				else:
					damp_sticks -= 1
					resident.task = Task.BRINGING_DAMP
		Task.BRINGING_DRY, Task.BRINGING_DAMP:
			if _walk_to(resident, resident.watch_spot, step):
				_try_stick(resident, resident.task == Task.BRINGING_DRY)
				resident.task = Task.WATCHING
		_:
			if resident == tender:
				var prefers_dry: bool = resident.tried_damp or resident.saw_dry_tending or resident.knows_tending
				var can_fetch_dry: bool = dry_sticks + forest_sticks > 0 and (prefers_dry or damp_sticks == 0)
				resident.task = Task.FETCHING_DRY if can_fetch_dry else Task.FETCHING_DAMP
				resident.uses_forest_sticks = can_fetch_dry and dry_sticks == 0
			elif resident == investigator:
				_begin_fire_experiment(resident)
			elif _start_food_task(resident):
				return
			elif fire != Fire.COLD:
				resident.task = Task.WATCHING
				_walk_to(resident, resident.watch_spot, step)
			else:
				resident.task = Task.WAITING
				_walk_to(resident, resident.start, step)

func _try_found_ridge() -> void:
	if elapsed < 180.0 or stored_food < 2:
		return
	for index: int in range(residents.size()):
		var founder: Resident = residents[index]
		if founder.task not in [Task.WAITING, Task.WATCHING] or founder.hunger >= 0.44:
			continue
		if founder.suggested_scout_site != -1 or (_storage_trial != null and _storage_trial.observer == founder):
			continue
		if not founder.scout_memories.has(RidgeSettlement.SCOUT_INDEX):
			continue
		var packed: float = _pack_berries(false, 1, RidgeSettlement.SITE)
		if packed <= 0.0:
			return
		ridge.founder.resident_index = index
		ridge.founder.phase = RidgeSettlement.Phase.MIGRATING
		ridge.founder.carried_food = packed
		founder.task = Task.RIDGE_SETTLER
		_record("%s packed berries and set out to settle near the patch beyond the west ridge." % founder.display_name)
		return

func _try_join_ridge() -> void:
	if stored_food < 2 or ridge.food + ridge.berries < 2:
		return
	for index: int in range(residents.size()):
		var candidate: Resident = residents[index]
		if candidate.ridge_reports == 0 or elapsed < candidate.next_ridge_review:
			continue
		if candidate.task not in [Task.WAITING, Task.WATCHING] or candidate.hunger >= 0.44:
			continue
		if candidate.suggested_scout_site != -1 or (_storage_trial != null and _storage_trial.observer == candidate):
			continue
		var portion: StoredPortion = _find_berries_to_pack(1, RidgeSettlement.SITE)
		if portion == null:
			return
		var familiarity: float = food_names.languages.familiarity(FoodNames.Camp.HOME, FoodNames.Camp.RIDGE)
		var odds: float = 0.42 + familiarity * 0.30 + mini(candidate.ridge_reports, 3) * 0.08
		candidate.next_ridge_review = elapsed + 55.0
		if _route_choices.randf() >= odds:
			_record("%s considered joining Ridge Camp and decided to stay home for now." % candidate.display_name)
			continue
		food_pile.erase(portion)
		ridge.newcomer.resident_index = index
		ridge.newcomer.phase = RidgeSettlement.Phase.MIGRATING
		ridge.newcomer.carried_food = portion.freshness_left
		candidate.task = Task.RIDGE_SETTLER
		_record("%s decided to join Ridge Camp after hearing how the settlement was doing. They packed a spare portion and set out." % candidate.display_name)
		return

func _advance_ridge_member(resident: Resident, member: RidgeSettlement.Member, step: float) -> void:
	resident.previous_position = resident.position
	resident.hunger = minf(1.0, resident.hunger + 0.0125 * step)
	member.carried_food = maxf(0.0, member.carried_food - step)
	member.root_left = maxf(0.0, member.root_left - step)
	member.extra_berries_left = maxf(0.0, member.extra_berries_left - step)
	var seat: Vector2 = RidgeSettlement.SITE + (Vector2(1.3, 0.8) if member == ridge.newcomer else Vector2.ZERO)
	match member.phase:
		RidgeSettlement.Phase.MIGRATING:
			if not _walk_to(resident, seat, step):
				return
			member.phase = RidgeSettlement.Phase.CAMP
			ridge.put_away(member)
			if resident.knows_home_scraper:
				member.has_scraper = true
				member.knows_scraper = true
			if member == ridge.founder:
				ridge.next_visit = elapsed + 65.0
				food_names.found_offshoot(FoodNames.Camp.HOME, resident.display_name)
				_record("%s settled beyond the ridge. The settlement became known as %s." % [resident.display_name, camp_name(FoodNames.Camp.RIDGE)])
			else:
				food_names.move_speaker(FoodNames.Camp.HOME, FoodNames.Camp.RIDGE, resident.display_name)
				_record_ridge_arrival(resident)
		RidgeSettlement.Phase.CAMP:
			if resident.hunger >= MEAL_HUNGER and ridge.food > 0:
				var under_cover: bool = ridge.open_food.is_empty()
				if _walk_to(resident, RidgeSettlement.COVER if under_cover else RidgeSettlement.SITE, step):
					var store: Array[float] = ridge.covered_food if under_cover else ridge.open_food
					store.remove_at(store.find(store.min()))
					resident.hunger = maxf(0.0, resident.hunger - MEAL_VALUE)
				return
			var lesson := ridge.storage_instruction
			var checking_sample: bool = lesson != null and lesson.learner_index == member.resident_index and lesson.stage >= RidgeSettlement.StorageInstruction.Stage.GATHERING
			if elapsed >= ridge.next_visit and not ridge.visiting_home() and not checking_sample and ridge.food > 0 and resident.hunger < 0.44:
				ridge.next_visit = elapsed + 75.0
				if _route_choices.randf() < clampf(0.53 + ridge.visit_confidence, 0.15, 0.88):
					var can_share_root: bool = resident.knows_ridge_cutting and ridge.roots >= 2 and ridge.home_root_left == 0.0
					member.phase = RidgeSettlement.Phase.PACKING_ROOT if can_share_root else RidgeSettlement.Phase.VISITING_HOME
					ridge.visit_wait = 0.0
					_record("%s set out from Ridge Camp to visit their old neighbors." % resident.display_name)
					return
			var try_roots: bool = ridge.food == 0 and (ridge.berries == 0 or resident.hunger >= 0.43)
			var review_scraper: bool = resident.knows_ridge_cutting and not member.scraper_teacher_name.is_empty() and not member.has_scraper and ridge.food <= 1 and resident.hunger < 0.55
			var try_fibers: bool = resident.knows_ridge_cutting and not member.has_fiber_bundle and ridge.berries >= 2 and ridge.food <= 1 and resident.hunger < 0.48
			if try_fibers:
				member.phase = RidgeSettlement.Phase.CUTTING_FIBERS
				member.fiber_work_seconds = 0.0
				_record("%s looked for a way to bring back two portions from the berry patch in one trip." % resident.display_name)
			elif (try_roots or review_scraper) and ridge.roots > 0:
				member.phase = RidgeSettlement.Phase.GATHERING_ROOT
				member.root_work_seconds = 0.0
			elif ridge.food < 2 + int(ridge.newcomer.arrived()) and ridge.berries > 0:
				member.phase = RidgeSettlement.Phase.FORAGING
			else:
				_walk_to(resident, seat, step)
		RidgeSettlement.Phase.FORAGING:
			var patch: Vector2 = RidgeSettlement.PATCH + (Vector2(0.9, -0.5) if member == ridge.newcomer else Vector2.ZERO)
			if _walk_to(resident, patch, step):
				if ridge.berries > 0:
					ridge.berries -= 1
					member.carried_food = food_sources[RED_BERRY_SOURCE_INDEX].shelf_life
					if member.has_fiber_bundle and ridge.berries > 0:
						ridge.berries -= 1
						member.extra_berries_left = member.carried_food
					_name_discovery(FoodNames.Camp.RIDGE, RED_BERRY_SOURCE_INDEX, resident.display_name)
				member.phase = RidgeSettlement.Phase.BRINGING_FOOD
		RidgeSettlement.Phase.VISITING_HOME:
			if _walk_to(resident, FOOD_STORE, step):
				_visit_from_ridge(resident, member, step)
		RidgeSettlement.Phase.GATHERING_ROOT, RidgeSettlement.Phase.LOOKING_FOR_EDGE, RidgeSettlement.Phase.OPENING_ROOT, RidgeSettlement.Phase.PACKING_ROOT:
			_advance_ridge_root_work(resident, member, step)
		RidgeSettlement.Phase.CUTTING_FIBERS, RidgeSettlement.Phase.TYING_BUNDLE:
			_advance_ridge_fiber_work(resident, member, step)
		RidgeSettlement.Phase.FETCHING_SCRAPER_HANDLE, RidgeSettlement.Phase.FITTING_SCRAPER, RidgeSettlement.Phase.FETCHING_SCRAPER_FIBERS:
			_advance_ridge_scraper_work(resident, member, step)
		RidgeSettlement.Phase.WATCHING_SCRAPER:
			var teacher := _ridge_campmate(member)
			if teacher.phase == RidgeSettlement.Phase.OPENING_ROOT and teacher.has_scraper:
				_walk_to(resident, RidgeSettlement.SCRAPER_WATCH_SPOT, step)
			else:
				member.phase = RidgeSettlement.Phase.CAMP
		RidgeSettlement.Phase.BRINGING_FOOD, RidgeSettlement.Phase.RETURNING_FROM_HOME:
			var portions: int = 1 + int(member.extra_berries_left > 0.0)
			var under_cover: bool = member.carried_food > 0.0 and resident.knows_dry_storage and ridge.covered_food.size() + portions <= 2
			if _walk_to(resident, RidgeSettlement.COVER if under_cover else RidgeSettlement.SITE, step):
				if member.extra_berries_left > 0.0 and not member.knows_fiber_carrying:
					member.knows_fiber_carrying = true
					_record("%s brought back two portions in the same leaf bundle. The cut fibers held for the whole walk." % resident.display_name)
				if under_cover and ridge.covered_food.is_empty():
					_record("%s used their dry-storage knowledge to put berries under cover at Ridge Camp." % resident.display_name)
				ridge.put_away(member, under_cover)
				member.phase = RidgeSettlement.Phase.CAMP

func _advance_ridge_fiber_work(resident: Resident, member: RidgeSettlement.Member, step: float) -> void:
	var cutting: bool = member.phase == RidgeSettlement.Phase.CUTTING_FIBERS
	if not _walk_to(resident, RidgeSettlement.FIBER_PATCH if cutting else RidgeSettlement.SITE, step):
		return
	member.fiber_work_seconds += step
	if member.fiber_work_seconds < 2.5:
		return
	member.fiber_work_seconds = 0.0
	if cutting:
		member.phase = RidgeSettlement.Phase.TYING_BUNDLE
		_record("%s found that pulling the stems apart left short strands. With the flake, they cut longer fibers to try." % resident.display_name)
	else:
		member.has_fiber_bundle = true
		member.phase = RidgeSettlement.Phase.FORAGING
		_record("%s tried holding a leaf bundle together with the cut fibers, then took it to the berry patch." % resident.display_name)

func _advance_ridge_root_work(resident: Resident, member: RidgeSettlement.Member, step: float) -> void:
	var phase: RidgeSettlement.Phase = member.phase
	if phase in [RidgeSettlement.Phase.GATHERING_ROOT, RidgeSettlement.Phase.PACKING_ROOT]:
		if not _walk_to(resident, RidgeSettlement.ROOT_PATCH, step):
			return
		var reserve: int = 1 if phase == RidgeSettlement.Phase.PACKING_ROOT else 0
		if ridge.roots > reserve:
			ridge.roots -= 1
			member.root_left = RidgeSettlement.ROOT_FRESH_SECONDS
		if phase == RidgeSettlement.Phase.PACKING_ROOT:
			member.phase = RidgeSettlement.Phase.VISITING_HOME
			return
		if member.root_left == 0.0:
			member.phase = RidgeSettlement.Phase.CAMP
		elif resident.knows_ridge_cutting and (member.knows_fiber_carrying or not member.scraper_teacher_name.is_empty()) and not member.has_scraper and resident.hunger < 0.86:
			member.phase = RidgeSettlement.Phase.FETCHING_SCRAPER_HANDLE
			if member.scraper_teacher_name.is_empty():
				_record("%s wondered whether the fibers that held their berry bundle could hold a scraper steady." % resident.display_name)
			else:
				_record("%s wanted to try making a scraper after watching %s." % [resident.display_name, member.scraper_teacher_name])
		elif resident.knows_ridge_cutting:
			member.phase = RidgeSettlement.Phase.OPENING_ROOT
		else:
			_record("%s pulled up a root when berries ran short. Its tough skin resisted their fingers." % resident.display_name)
			member.phase = RidgeSettlement.Phase.LOOKING_FOR_EDGE
		return
	if member.root_left <= 0.0:
		member.phase = RidgeSettlement.Phase.CAMP
		member.root_work_seconds = 0.0
		return
	var finding_edge: bool = phase == RidgeSettlement.Phase.LOOKING_FOR_EDGE
	var destination: Vector2 = RidgeSettlement.LOOSE_STONE if finding_edge else RidgeSettlement.SITE
	if not _walk_to(resident, destination, step):
		return
	var observer := _ridge_campmate(member)
	if not finding_edge and member.has_scraper and observer.arrived():
		_offer_scraper_demonstration(resident, observer)
		if observer.phase == RidgeSettlement.Phase.WATCHING_SCRAPER and not residents[observer.resident_index].position.is_equal_approx(RidgeSettlement.SCRAPER_WATCH_SPOT):
			return
	member.root_work_seconds += step
	var work_time: float = 0.75 if not finding_edge and member.has_scraper else 2.0
	if member.root_work_seconds < work_time:
		return
	member.root_work_seconds = 0.0
	if finding_edge:
		_record("%s tried a rounded stone, then picked out a thin flake whose edge caught on the root skin." % resident.display_name)
		member.phase = RidgeSettlement.Phase.OPENING_ROOT
		return
	member.root_left = 0.0
	member.phase = RidgeSettlement.Phase.CAMP
	if not resident.knows_ridge_cutting:
		resident.knows_ridge_cutting = true
		resident.hunger = maxf(0.0, resident.hunger - MEAL_VALUE)
		_name_discovery(FoodNames.Camp.RIDGE, ridge_root_source_index, resident.display_name)
		_record("%s opened the tough skin with the flake and tasted the root inside. Ridge Camp had another food." % resident.display_name)
	else:
		ridge.open_food.append(food_sources[ridge_root_source_index].shelf_life)
		if member.has_scraper and not member.knows_scraper:
			member.knows_scraper = true
			_record("%s prepared the root faster with the handled scraper and kept it for the next harvest." % resident.display_name)
			food_names.discover(FoodNames.Camp.RIDGE, Topic.HANDLED_SCRAPER, resident.display_name)
		if observer.phase == RidgeSettlement.Phase.WATCHING_SCRAPER:
			var learner: String = residents[observer.resident_index].display_name
			observer.scraper_teacher_name = resident.display_name
			observer.phase = RidgeSettlement.Phase.CAMP
			food_names.pass_word(FoodNames.Camp.RIDGE, FoodNames.Camp.RIDGE, Topic.HANDLED_SCRAPER, resident.display_name, learner)
			_record("%s watched %s prepare a root with the handled scraper. They had an idea to try on their own." % [
				learner, resident.display_name,
			])

func _ridge_campmate(member: RidgeSettlement.Member) -> RidgeSettlement.Member:
	return ridge.newcomer if member == ridge.founder else ridge.founder

func _offer_scraper_demonstration(teacher: Resident, observer: RidgeSettlement.Member) -> void:
	if observer.has_scraper or not observer.scraper_teacher_name.is_empty() or not _available_for_ridge_storage(observer, MEAL_HUNGER):
		return
	var storage := ridge.storage_instruction
	if storage != null and storage.busy(observer.resident_index):
		return
	observer.phase = RidgeSettlement.Phase.WATCHING_SCRAPER
	_record("%s called %s over to see the scraper at work." % [teacher.display_name, residents[observer.resident_index].display_name])

func _advance_ridge_scraper_work(resident: Resident, member: RidgeSettlement.Member, step: float) -> void:
	if member.root_left <= 0.0:
		member.root_work_seconds = 0.0
		member.phase = RidgeSettlement.Phase.CAMP
		return
	if member.phase == RidgeSettlement.Phase.FETCHING_SCRAPER_HANDLE:
		if _walk_to(resident, RidgeSettlement.HANDLE_SITE, step):
			member.phase = RidgeSettlement.Phase.FITTING_SCRAPER if member.knows_fiber_carrying else RidgeSettlement.Phase.FETCHING_SCRAPER_FIBERS
		return
	if member.phase == RidgeSettlement.Phase.FETCHING_SCRAPER_FIBERS:
		if _walk_to(resident, RidgeSettlement.FIBER_PATCH, step):
			member.phase = RidgeSettlement.Phase.FITTING_SCRAPER
		return
	if not _walk_to(resident, RidgeSettlement.SITE, step):
		return
	member.root_work_seconds += step
	if member.root_work_seconds < 2.0:
		return
	member.root_work_seconds = 0.0
	if not member.scraper_fit_failed:
		member.scraper_fit_failed = true
		_record("%s tried the scraper on the root, but the stone shifted. They stopped to adjust it." % resident.display_name)
		return
	member.has_scraper = true
	member.phase = RidgeSettlement.Phase.OPENING_ROOT

func _record_ridge_arrival(resident: Resident) -> void:
	var skills := PackedStringArray()
	if resident.knows_dry_storage:
		skills.append("dry storage")
	if resident.knows_ignition:
		skills.append("starting fires")
	if resident.knows_shell_pounding:
		skills.append("opening coconuts with a stone")
	var detail: String = " They brought their knowledge of %s." % ", ".join(skills) if not skills.is_empty() else ""
	_record("%s arrived at Ridge Camp with the food names and experiences they remembered from home.%s" % [resident.display_name, detail])

func _ridge_member(index: int) -> RidgeSettlement.Member:
	return ridge.founder if ridge.founder.resident_index == index else ridge.newcomer

func _available_for_ridge_storage(member: RidgeSettlement.Member, hunger_limit: float) -> bool:
	if member.phase not in [RidgeSettlement.Phase.CAMP, RidgeSettlement.Phase.FORAGING]:
		return false
	var resident: Resident = residents[member.resident_index]
	return resident.hunger < hunger_limit and resident.position.distance_to(RidgeSettlement.SITE) <= 6.0

func _advance_ridge_storage(step: float) -> void:
	var lesson := ridge.storage_instruction
	if lesson == null:
		_start_ridge_storage_lesson()
	elif lesson.stage <= RidgeSettlement.StorageInstruction.Stage.SHOW_COVER:
		_advance_ridge_storage_tour(lesson, step)
	else:
		_advance_ridge_storage_practice(lesson, step)

func _start_ridge_storage_lesson() -> void:
	if not ridge.newcomer.arrived() or ridge.food == 0:
		return
	var first: Resident = residents[ridge.founder.resident_index]
	var second: Resident = residents[ridge.newcomer.resident_index]
	if first.knows_dry_storage == second.knows_dry_storage:
		return
	if not _available_for_ridge_storage(ridge.founder, MEAL_HUNGER) or not _available_for_ridge_storage(ridge.newcomer, MEAL_HUNGER):
		return
	var guide: int = ridge.founder.resident_index if first.knows_dry_storage else ridge.newcomer.resident_index
	var learner: int = ridge.newcomer.resident_index if first.knows_dry_storage else ridge.founder.resident_index
	ridge.founder.phase = RidgeSettlement.Phase.CAMP
	ridge.newcomer.phase = RidgeSettlement.Phase.CAMP
	ridge.storage_instruction = RidgeSettlement.StorageInstruction.new(guide, learner)
	_record("%s invited %s to compare Ridge Camp's open pile and rock shelf." % [residents[guide].display_name, residents[learner].display_name])

func _ridge_lacks_dry_storage() -> bool:
	return ridge.newcomer.arrived() and not residents[ridge.founder.resident_index].knows_dry_storage and not residents[ridge.newcomer.resident_index].knows_dry_storage

func _is_ridge_birch_visitor(index: int) -> bool:
	return ridge.storage_visit != null and ridge.storage_visit.origin == RidgeSettlement.GuideOrigin.BIRCH and ridge.storage_visit.guide_index == index

func _start_ridge_storage_visit() -> void:
	if elapsed < ridge.next_storage_visit or ridge.storage_instruction != null or not _ridge_lacks_dry_storage():
		return
	ridge.next_storage_visit = elapsed + 12.0
	for index: int in range(residents.size()):
		var guide: Resident = residents[index]
		if not guide.knows_dry_storage or guide.ridge_reports == 0 or guide.hunger >= 0.42:
			continue
		if guide.task not in [Task.WAITING, Task.WATCHING] or guide.position.distance_to(FOOD_STORE) > 7.0:
			continue
		if guide.suggested_scout_site != -1:
			continue
		guide.task = Task.VISITING_RIDGE
		ridge.storage_visit = RidgeSettlement.StorageVisit.new(index, RidgeSettlement.GuideOrigin.HOME)
		_record("%s set out from home to show Ridge Camp how they keep berries under cover." % guide.display_name)
		return
	if not ridge.birch_heard_storage_need:
		return
	for index: int in range(neighbor.residents.size()):
		var guide: NeighborCamp.Resident = neighbor.residents[index]
		if not guide.knows_dry_storage or guide.activity != NeighborCamp.Activity.AT_CAMP or guide.hunger >= 0.46:
			continue
		if guide.position.distance_to(NEIGHBOR_SITE) > 5.0:
			continue
		if (active_visit != null and active_visit.from_birch and active_visit.traveler_index == index) or (birch_kindling_work != null and birch_kindling_work.worker_index == index):
			continue
		if birch_storage_lesson != null and index in [birch_storage_lesson.guide_index, birch_storage_lesson.learner_index]:
			continue
		ridge.storage_visit = RidgeSettlement.StorageVisit.new(index, RidgeSettlement.GuideOrigin.BIRCH)
		_record("%s set out from Birch Camp to share their dry-storage practice at Ridge Camp." % guide.display_name)
		return

func _advance_ridge_storage_visit(step: float) -> void:
	var visit := ridge.storage_visit
	if visit == null:
		_start_ridge_storage_visit()
		return
	if visit.phase == RidgeSettlement.StorageVisit.Phase.TEACHING:
		return
	var guide := _ridge_storage_guide(visit.origin, visit.guide_index)
	if visit.phase == RidgeSettlement.StorageVisit.Phase.RETURNING:
		var home: Vector2 = NEIGHBOR_SITE if visit.origin == RidgeSettlement.GuideOrigin.BIRCH else FOOD_STORE
		if _walk_for_ridge_storage(guide, home, step):
			if visit.origin == RidgeSettlement.GuideOrigin.HOME:
				residents[visit.guide_index].task = Task.WAITING
			ridge.storage_visit = null
			ridge.next_storage_visit = elapsed + 42.0
		return
	if not _walk_for_ridge_storage(guide, RidgeSettlement.SITE, step):
		return
	if ridge.storage_instruction != null or not _ridge_lacks_dry_storage():
		visit.phase = RidgeSettlement.StorageVisit.Phase.RETURNING
		return
	for member: RidgeSettlement.Member in [ridge.founder, ridge.newcomer]:
		if not _available_for_ridge_storage(member, MEAL_HUNGER):
			continue
		var learner: Resident = residents[member.resident_index]
		var source: int = FoodNames.Camp.BIRCH if visit.origin == RidgeSettlement.GuideOrigin.BIRCH else FoodNames.Camp.HOME
		food_names.languages.record_contact(source, FoodNames.Camp.RIDGE)
		food_names.exchange_words(source, FoodNames.Camp.RIDGE, RED_BERRY_SOURCE_INDEX, guide.display_name, learner.display_name)
		member.phase = RidgeSettlement.Phase.CAMP
		ridge.storage_instruction = RidgeSettlement.StorageInstruction.new(visit.guide_index, member.resident_index)
		ridge.storage_instruction.guide_origin = visit.origin
		visit.phase = RidgeSettlement.StorageVisit.Phase.TEACHING
		_record("%s reached Ridge Camp and offered to show %s the two storage spots." % [guide.display_name, learner.display_name])
		return
	visit.wait_seconds += step
	if visit.wait_seconds >= VISIT_PATIENCE:
		visit.phase = RidgeSettlement.StorageVisit.Phase.RETURNING
		_record("%s found nobody free to walk the stores at Ridge Camp and headed back." % guide.display_name)

func _ridge_storage_guide(origin: RidgeSettlement.GuideOrigin, index: int) -> RefCounted:
	return neighbor.residents[index] if origin == RidgeSettlement.GuideOrigin.BIRCH else residents[index]

func _walk_for_ridge_storage(resident: RefCounted, site: Vector2, step: float) -> bool:
	resident.previous_position = resident.position
	resident.hunger = minf(1.0, resident.hunger + 0.0125 * step)
	resident.position = resident.position.move_toward(site, WALK_SPEED * step)
	return resident.position.is_equal_approx(site)

func _advance_ridge_storage_tour(lesson: RidgeSettlement.StorageInstruction, step: float) -> void:
	var guide := _ridge_storage_guide(lesson.guide_origin, lesson.guide_index)
	var learner: Resident = residents[lesson.learner_index]
	var at_cover: bool = lesson.stage == RidgeSettlement.StorageInstruction.Stage.SHOW_COVER
	var site: Vector2 = RidgeSettlement.COVER if at_cover else RidgeSettlement.SITE
	var guide_arrived: bool = _walk_for_ridge_storage(guide, site, step)
	var learner_arrived: bool = _walk_for_ridge_storage(learner, site + Vector2(-0.75, 0.65), step)
	if not guide_arrived or not learner_arrived:
		return
	lesson.talk_seconds += step
	if lesson.talk_seconds < 1.5:
		return
	if not at_cover:
		lesson.stage = RidgeSettlement.StorageInstruction.Stage.SHOW_COVER
		lesson.talk_seconds = 0.0
		if lesson.guide_origin == RidgeSettlement.GuideOrigin.BIRCH and _ridge_member(lesson.learner_index).knows_scraper:
			_show_birch_scraper(FoodNames.Camp.RIDGE, learner.display_name, neighbor.residents[lesson.guide_index])
		_record("%s showed %s where rain could reach berries in Ridge Camp's open pile." % [guide.display_name, learner.display_name])
		return
	_ridge_member(lesson.learner_index).storage_teacher_name = guide.display_name
	if lesson.guide_origin != RidgeSettlement.GuideOrigin.BIRCH:
		learner.storage_teacher = lesson.guide_index
		learner.saw_dry_storage_lesson = true
	if lesson.guide_origin != RidgeSettlement.GuideOrigin.RIDGE:
		ridge.storage_visit.phase = RidgeSettlement.StorageVisit.Phase.RETURNING
	lesson.stage = RidgeSettlement.StorageInstruction.Stage.READY
	lesson.retry_after = elapsed + 4.0
	_record("%s showed %s the dry spot under the rock shelf. %s wanted to try storing berries both ways." % [
		guide.display_name, learner.display_name, learner.display_name,
	])

func _advance_ridge_storage_practice(lesson: RidgeSettlement.StorageInstruction, step: float) -> void:
	var learner: Resident = residents[lesson.learner_index]
	var member := _ridge_member(lesson.learner_index)
	var stage: RidgeSettlement.StorageInstruction.Stage = lesson.stage
	lesson.open_left = maxf(0.0, lesson.open_left - step)
	var covered_rate: float = RidgeSettlement.COVER_AGE_RATE if stage >= RidgeSettlement.StorageInstruction.Stage.AGING else 1.0
	lesson.covered_left = maxf(0.0, lesson.covered_left - step * covered_rate)
	if stage == RidgeSettlement.StorageInstruction.Stage.READY:
		if elapsed >= lesson.retry_after and ridge.food > 0 and ridge.berries > 0 and _available_for_ridge_storage(member, 0.48):
			member.phase = RidgeSettlement.Phase.CAMP
			lesson.stage = RidgeSettlement.StorageInstruction.Stage.GATHERING
		return
	if stage >= RidgeSettlement.StorageInstruction.Stage.LEAVE_OPEN and lesson.covered_left <= 0.0:
		_retry_ridge_storage(lesson)
		_record("%s missed the comparison at Ridge Camp before both samples spoiled." % learner.display_name)
		return
	if stage == RidgeSettlement.StorageInstruction.Stage.AGING:
		if lesson.open_left <= 0.0 and _available_for_ridge_storage(member, 0.74):
			member.phase = RidgeSettlement.Phase.CAMP
			lesson.stage = RidgeSettlement.StorageInstruction.Stage.CHECK_OPEN
		return
	var destination: Vector2
	match stage:
		RidgeSettlement.StorageInstruction.Stage.GATHERING: destination = RidgeSettlement.PATCH
		RidgeSettlement.StorageInstruction.Stage.LEAVE_OPEN, RidgeSettlement.StorageInstruction.Stage.CHECK_OPEN: destination = RidgeSettlement.SITE
		_: destination = RidgeSettlement.COVER
	if not _walk_for_ridge_storage(learner, destination, step):
		return
	match stage:
		RidgeSettlement.StorageInstruction.Stage.GATHERING:
			if ridge.berries == 0:
				_retry_ridge_storage(lesson)
				return
			ridge.berries -= 1
			lesson.open_left = food_sources[RED_BERRY_SOURCE_INDEX].shelf_life
			lesson.covered_left = lesson.open_left
			lesson.stage = RidgeSettlement.StorageInstruction.Stage.LEAVE_OPEN
		RidgeSettlement.StorageInstruction.Stage.LEAVE_OPEN:
			lesson.stage = RidgeSettlement.StorageInstruction.Stage.LEAVE_COVER
		RidgeSettlement.StorageInstruction.Stage.LEAVE_COVER:
			lesson.stage = RidgeSettlement.StorageInstruction.Stage.AGING
			_record("%s left one berry sample at the open pile and one under the rock shelf." % learner.display_name)
		RidgeSettlement.StorageInstruction.Stage.CHECK_OPEN:
			lesson.stage = RidgeSettlement.StorageInstruction.Stage.CHECK_COVER
			_record("%s came back to the open pile and found their sample spoiled." % learner.display_name)
		RidgeSettlement.StorageInstruction.Stage.CHECK_COVER:
			learner.knows_dry_storage = true
			ridge.storage_instruction = null
			_record("%s found their covered berries still fresh. They learned why the shelf was worth using." % learner.display_name)

func _retry_ridge_storage(lesson: RidgeSettlement.StorageInstruction) -> void:
	lesson.stage = RidgeSettlement.StorageInstruction.Stage.READY
	lesson.open_left = 0.0
	lesson.covered_left = 0.0
	lesson.retry_after = elapsed + 12.0

func _visit_from_ridge(visitor: Resident, member: RidgeSettlement.Member, step: float) -> void:
	var host: String = _visit_host_name(true)
	if host.is_empty():
		member.root_work_seconds = 0.0
		ridge.visit_wait += step
		if ridge.visit_wait < VISIT_PATIENCE:
			return
		ridge.visit_confidence = maxf(-0.38, ridge.visit_confidence - 0.17)
		_record("%s found nobody to talk to at the old camp and headed back alone." % visitor.display_name)
	else:
		if visitor.knows_ridge_cutting and member.root_left > 0.0 and ridge.home_root_left == 0.0:
			member.root_work_seconds += step
			if member.root_work_seconds < 1.5:
				return
		food_names.languages.record_contact(FoodNames.Camp.RIDGE, FoodNames.Camp.HOME)
		food_names.exchange_words(FoodNames.Camp.RIDGE, FoodNames.Camp.HOME, RED_BERRY_SOURCE_INDEX, visitor.display_name, host)
		_say_phrase(FoodNames.Camp.HOME, host, "hello", "Hello!")
		_say_phrase(FoodNames.Camp.RIDGE, visitor.display_name, "farewell", "See you again!")
		for candidate: Resident in residents:
			if candidate.display_name != host:
				continue
			candidate.ridge_reports += 1
			if visitor.knows_ridge_cutting and member.root_left > 0.0 and ridge.home_root_left == 0.0:
				ridge.home_root_left = member.root_left
				member.root_left = 0.0
				if not candidate.knows_ridge_cutting and candidate.ridge_cutting_teacher.is_empty():
					candidate.ridge_cutting_teacher = visitor.display_name
				food_names.pass_word(FoodNames.Camp.RIDGE, FoodNames.Camp.HOME, ridge_root_source_index, visitor.display_name, host)
				if member.knows_scraper and candidate.home_scraper_teacher.is_empty():
					candidate.home_scraper_teacher = visitor.display_name
					food_names.pass_word(FoodNames.Camp.RIDGE, FoodNames.Camp.HOME, Topic.HANDLED_SCRAPER, visitor.display_name, host)
					_record("%s showed %s how a handle steadied the flake on the root skin. They kept their scraper and left a root and loose flake for %s to try." % [visitor.display_name, host, host])
				else:
					_record("%s showed %s how the flake caught on the tough root and left both for them to try." % [visitor.display_name, host])
			if candidate.ridge_reports == 1 and ridge.newcomer.phase == RidgeSettlement.Phase.INACTIVE:
				_record("%s told %s how the new camp was doing. %s began thinking about joining them." % [visitor.display_name, host, host])
			elif candidate.ridge_reports == 1 and _ridge_lacks_dry_storage():
				_record("%s told %s that Ridge was still keeping its berries out in the open." % [visitor.display_name, host])
			break
		member.carried_food = _pack_berries(false, 2, RidgeSettlement.SITE)
		if member.carried_food > 0.0:
			ridge.visit_confidence = minf(0.35, ridge.visit_confidence + 0.20)
			_record("%s and %s talked about the ridge. %s shared a portion of berries for the walk back." % [visitor.display_name, host, host])
		else:
			ridge.visit_confidence = minf(0.35, ridge.visit_confidence + 0.07)
			_record("%s caught up with %s before walking back to Ridge Camp." % [visitor.display_name, host])
	ridge.next_visit = elapsed + 60.0
	member.root_left = 0.0
	member.root_work_seconds = 0.0
	member.phase = RidgeSettlement.Phase.RETURNING_FROM_HOME

func suggest_scout_destination(index: int, site: int) -> bool:
	if index < 0 or index >= residents.size() or site < 0 or site >= SCOUT_SITES.size():
		return false
	var resident: Resident = residents[index]
	if resident.task in [Task.RIDGE_SETTLER, Task.VISITING_RIDGE]:
		return false
	if resident.suggested_scout_site != -1 or resident.guided_scout_trip:
		return false
	resident.suggested_scout_site = site
	resident.scouting_whisper_until = elapsed + 70.0
	resident.scouting_whisper_status = "%s is considering %s." % [resident.display_name, SCOUT_NAMES[site].to_lower()]
	_record("You whispered to %s to scout %s." % [resident.display_name, SCOUT_NAMES[site].to_lower()])
	return true

func _try_guided_scout(resident: Resident) -> bool:
	var site: int = resident.suggested_scout_site
	if site == -1:
		return false
	if elapsed >= resident.scouting_whisper_until:
		_expire_scout_whisper(resident)
		return false
	if _scout != null or elapsed < _next_scout_at or resident.hunger >= 0.53:
		return false
	if stored_food == 0 and resident.hunger >= 0.40:
		return false
	resident.suggested_scout_site = -1
	var distance: float = resident.position.distance_to(SCOUT_SITES[site])
	var odds: float = 0.84 + resident.guidance_trust * 0.19 - distance * 0.002 - resident.hunger * 0.38
	if _route_choices.randf() >= clampf(odds, 0.12, 0.94):
		resident.scouting_whisper_status = "%s decided against scouting %s." % [resident.display_name, SCOUT_NAMES[site].to_lower()]
		_record(resident.scouting_whisper_status)
		return false
	_depart_on_trip(resident, site, Task.SCOUTING)
	resident.guided_scout_trip = true
	resident.waits_for_guidance = minf(0.8, resident.waits_for_guidance + 0.11)
	resident.scouting_whisper_status = "%s followed your suggestion to scout %s." % [resident.display_name, SCOUT_NAMES[site].to_lower()]
	_record(resident.scouting_whisper_status)
	return true

func _expire_scout_whisper(resident: Resident) -> void:
	resident.suggested_scout_site = -1
	resident.scouting_whisper_status = "%s set the scouting suggestion aside while busy." % resident.display_name
	_record(resident.scouting_whisper_status)

func _hesitates_to_scout(resident: Resident) -> bool:
	if elapsed < resident.next_independent_scout:
		return true
	if resident.waits_for_guidance <= 0.0 or _route_choices.randf() >= resident.waits_for_guidance:
		return false
	resident.next_independent_scout = elapsed + 20.0
	_record("%s considered scouting, then decided to wait and see if more guidance came." % resident.display_name)
	return true

func _try_start_scouting(resident: Resident) -> bool:
	if _scout != null or elapsed < _next_scout_at or resident.hunger >= 0.44:
		return false
	if stored_food == 0 and resident.hunger >= 0.30:
		return false

	if sites_explored.size() < SCOUT_SITES.size():
		if _hesitates_to_scout(resident):
			return false
		# A villager who passes can reconsider later, leaving room for others to volunteer.
		var initiative: float = 0.78 - resident.curiosity_delay * 0.035 - resident.hunger * 0.22
		if _route_choices.randf() >= initiative:
			resident.next_independent_scout = elapsed + 6.0
			return false
		var site: int = _choose_unvisited_scout_site(resident)
		if site == -1:
			return false
		_depart_on_trip(resident, site, Task.SCOUTING)
		_record("%s set out toward %s to look for other sources of food and materials." % [
			resident.display_name, SCOUT_NAMES[site].to_lower(),
		])
		return true

	if _try_shore_greens_trip(resident):
		return true
	if not resident.knows_coast or not coast_reported or elapsed < _next_coconut_trip or elapsed < resident.next_coast_review:
		return false
	if unopened_coconuts > 0 or _shell_worker != null or stored_food > 1:
		return false
	if _hesitates_to_scout(resident):
		return false
	return _consider_coast_trip(resident)

func _try_shore_greens_trip(resident: Resident) -> bool:
	if resident.coastal_tide_teacher.is_empty() or elapsed < resident.next_coast_review or stored_food > 2:
		return false
	var arrival: float = elapsed + resident.position.distance_to(CoastalCamp.TIDE_POOL) / WALK_SPEED
	if not coastal_camp.harvest_window(arrival) or _hesitates_to_scout(resident):
		return false
	_depart_on_trip(resident, COAST_SCOUT_INDEX, Task.FETCHING_SHORE_GREENS)
	resident.coastal_forage_seconds = 0.0
	resident.next_coast_review = elapsed + 35.0
	_record("%s set out to see whether %s's tide advice would help them gather shore greens." % [resident.display_name, resident.coastal_tide_teacher])
	return true

func _choose_unvisited_scout_site(resident: Resident) -> int:
	var sites := PackedInt32Array()
	var weights := PackedFloat32Array()
	var distance_tolerance: float = lerpf(72.0, 32.0, clampf(resident.hunger / 0.44, 0.0, 1.0))
	for site: int in range(SCOUT_SITES.size()):
		if sites_explored.has(site):
			continue
		var relative_distance: float = resident.position.distance_to(SCOUT_SITES[site]) / distance_tolerance
		sites.append(site)
		weights.append(1.0 / (1.0 + relative_distance * relative_distance))
	if sites.is_empty():
		return -1
	return sites[_route_choices.rand_weighted(weights)]

func _depart_on_trip(resident: Resident, site: int, task: Task) -> void:
	_scout = resident
	resident.scout_target = site
	resident.scout_departure_time = elapsed
	resident.scout_departure_hunger = resident.hunger
	resident.task = task

func _consider_coast_trip(resident: Resident) -> bool:
	var memory: ScoutMemory = resident.scout_memories.get(COAST_SCOUT_INDEX)
	var local_option: bool = _choose_food_source(resident, false) != -1
	var trusts_coconuts: bool = resident.knows_food(coconut_source_index) in [FoodKnowledge.SAFE, FoodKnowledge.HEARD_SAFE]
	var expected_seconds: float = memory.average_seconds if memory != null else 48.0
	var expected_finds: float = memory.average_finds if memory != null else 1.0
	var expected_hunger: float = memory.average_hunger_gain if memory != null else 0.4

	var odds: float = 0.40 + 0.18 * (expected_finds - 1.0) - 0.0045 * (expected_seconds - 25.0) - 0.23 * expected_hunger
	odds += -0.15 if local_option else 0.18
	if trusts_coconuts:
		odds += 0.13
	if stored_food == 0:
		odds += 0.11

	# A single decision per opportunity, rather than a fresh roll every tick.
	resident.next_coast_review = elapsed + COAST_REVIEW_SECONDS + resident.curiosity_delay
	var go: bool = _route_choices.randf() < clampf(odds, 0.07, 0.88)
	var remembered: String = "They had heard how to get there."
	if memory != null:
		remembered = "Their last walk took %ds and brought back %d coconuts." % [roundi(memory.last_seconds), memory.last_finds]
	var context: String = "Familiar food was closer to camp." if local_option else "They had no familiar nearby food to gather."
	if go:
		_depart_on_trip(resident, COAST_SCOUT_INDEX, Task.FETCHING_COCONUTS)
		resident.last_decline_context = -1
		_record("%s decided to try the coast again. %s %s" % [resident.display_name, remembered, context])
		return true

	var decline_context: int = int(local_option) + 2 * int(stored_food == 0) + 4 * int(trusts_coconuts)
	if decline_context != resident.last_decline_context:
		resident.last_decline_context = decline_context
		_record("%s passed on another coast trip for now. %s %s" % [resident.display_name, remembered, context])
	return false

func _advance_exploration_task(resident: Resident, step: float) -> bool:
	match resident.task:
		Task.SCOUTING, Task.FETCHING_COCONUTS:
			if _walk_to(resident, SCOUT_SITES[resident.scout_target], step):
				_reach_scout_site(resident)
		Task.RETURNING_FROM_SCOUT:
			if _walk_to(resident, FOOD_STORE, step):
				_return_from_exploring(resident)
		Task.VISITING_NEIGHBOR_CAMP:
			_visit_neighbor_camp(resident)
		Task.FETCHING_SHORE_GREENS:
			var destination: Vector2 = CoastalCamp.TIDE_POOL if coastal_camp.exposed(elapsed) else CoastalCamp.TIDE_LOOKOUT
			if _walk_to(resident, destination, step):
				_check_shore_greens(resident, step)
		Task.RETURNING_FROM_TIDE_POOL:
			resident.carried_shore_greens = maxf(0.0, resident.carried_shore_greens - step)
			if _walk_to(resident, FOOD_STORE, step):
				if resident.carried_shore_greens > 0.0:
					_store_shore_greens(resident.carried_shore_greens)
					_record("%s brought their own shore greens back to the food pile." % resident.display_name)
				resident.carried_shore_greens = 0.0
				resident.scout_target = -1
				resident.task = Task.WAITING
				_scout = null
				_next_scout_at = elapsed + SCOUT_RECOVERY_SECONDS
		Task.TRYING_SHELL_BY_HAND:
			if _walk_to(resident, SHELL_SITE, step):
				resident.shell_work_time += step
				if resident.shell_work_time >= SHELL_ATTEMPT_SECONDS:
					resident.shell_work_time = 0.0
					resident.tried_shell_by_hand = true
					resident.task = Task.FETCHING_POUNDING_STONE
					_record("%s tried to pull the coconut open by hand. The shell held, so they went looking for a hard stone." % resident.display_name)
		Task.FETCHING_POUNDING_STONE:
			if _walk_to(resident, STONE_SITE, step):
				resident.has_pounding_stone = true
				resident.task = Task.CRACKING_SHELL
		Task.CRACKING_SHELL:
			if _walk_to(resident, SHELL_SITE, step):
				resident.shell_work_time += step
				if resident.shell_work_time >= SHELL_ATTEMPT_SECONDS:
					_finish_cracking_shell(resident)
		_:
			return false
	return true

func _check_shore_greens(resident: Resident, step: float) -> void:
	if not coastal_camp.exposed(elapsed):
		if coastal_camp.tide_phase(elapsed) >= CoastalCamp.TIDE_PERIOD - 5.0:
			return
		_record("%s found the rocks already underwater and came away empty-handed." % resident.display_name)
	elif coastal_camp.greens <= 1:
		_record("%s left the last greens for Tidepool Camp and turned back." % resident.display_name)
	else:
		resident.coastal_forage_seconds += step
		if resident.coastal_forage_seconds < CoastalCamp.GATHER_SECONDS:
			return
		coastal_camp.greens -= 1
		resident.carried_shore_greens = CoastalCamp.GREENS_FRESH_SECONDS
		if not resident.knows_coastal_tide:
			resident.knows_coastal_tide = true
			_record("%s gathered greens while the rocks were exposed. They had put Tidepool Camp's advice to use." % resident.display_name)
	resident.task = Task.RETURNING_FROM_TIDE_POOL

func _reach_scout_site(resident: Resident) -> void:
	var first_visit: bool = not sites_explored.has(resident.scout_target)
	if first_visit:
		sites_explored.append(resident.scout_target)
	if resident.scout_target == NEIGHBOR_SCOUT_INDEX:
		if camp_present(FoodNames.Camp.BIRCH):
			resident.neighbor_visit_until = elapsed + 12.0
			resident.task = Task.VISITING_NEIGHBOR_CAMP
		else:
			if first_visit:
				_record("%s found a berry patch and fallen birch in the south woodland, with room to settle." % resident.display_name)
			resident.task = Task.RETURNING_FROM_SCOUT
		return
	if resident.scout_target == COAST_SCOUT_INDEX:
		resident.visited_coast = true
		resident.knows_coast = true
		var source: FoodSource = food_sources[coconut_source_index]
		resident.carried_coconuts = mini(source.portions, 2)
		source.portions -= resident.carried_coconuts
		if first_visit and resident.carried_coconuts > 0:
			_record("%s reached a sandy coast and found fallen coconuts under the palms. They picked up %d to examine back at camp." % [
				resident.display_name, resident.carried_coconuts,
			])
		elif resident.carried_coconuts == 0:
			_record("%s reached the coast but found no fallen coconuts this time." % resident.display_name)
	elif resident.scout_target == RidgeSettlement.SCOUT_INDEX:
		if first_visit:
			_record("%s found a sheltered clearing and a berry patch beyond the west ridge." % resident.display_name)
	else:
		_record("%s checked %s. It held more of the woods they already knew, so they turned back with no new find." % [
			resident.display_name, SCOUT_NAMES[resident.scout_target].to_lower(),
		])
	resident.task = Task.RETURNING_FROM_SCOUT

func _visit_neighbor_camp(resident: Resident) -> void:
	for host in neighbor.residents:
		if host.position.distance_to(resident.position) > WITNESS_RADIUS:
			continue
		food_names.languages.record_contact(FoodNames.Camp.HOME, FoodNames.Camp.BIRCH)
		if resident.neighbor_host.is_empty():
			resident.neighbor_host = host.display_name
			resident.heard_about_neighbor = true
			_record("%s met %s at Birch Camp. %s said their foragers gather red berries with round leaves." % [
				resident.display_name, host.display_name, host.display_name,
			])
			_remember_neighbor_berry_tip(resident)
			food_names.pass_word(FoodNames.Camp.BIRCH, FoodNames.Camp.HOME, RED_BERRY_SOURCE_INDEX, host.display_name, resident.display_name)
		resident.task = Task.RETURNING_FROM_SCOUT
		return
	if elapsed >= resident.neighbor_visit_until:
		_record("%s left Birch Camp after waiting without meeting anyone." % resident.display_name)
		resident.task = Task.RETURNING_FROM_SCOUT

func _remember_neighbor_berry_tip(resident: Resident) -> void:
	if resident.knows_food(RED_BERRY_SOURCE_INDEX) == FoodKnowledge.UNKNOWN:
		resident.food_knowledge[RED_BERRY_SOURCE_INDEX] = FoodKnowledge.HEARD_SAFE

func _share_neighbor_story() -> void:
	if not neighbor_contact_reported:
		return
	for scout: Resident in residents:
		if scout.neighbor_host.is_empty() or scout.task in [Task.RECOVERING, Task.RIDGE_SETTLER] or scout.position.distance_to(FOOD_STORE) > 6.0:
			continue
		for listener: Resident in residents:
			if listener.task == Task.RIDGE_SETTLER or listener.heard_about_neighbor or listener.position.distance_to(scout.position) > WITNESS_RADIUS:
				continue
			listener.heard_about_neighbor = true
			_remember_neighbor_berry_tip(listener)
			_record("%s told %s about meeting %s at Birch Camp and the round leaf berry tip." % [
				scout.display_name, listener.display_name, scout.neighbor_host,
			])

func _return_from_exploring(resident: Resident) -> void:
	_remember_scout_trip(resident)
	var brings_news: bool = resident.scout_target == NEIGHBOR_SCOUT_INDEX and not resident.neighbor_host.is_empty() and not neighbor_contact_reported
	if brings_news:
		neighbor_contact_reported = true
		next_visit_at = elapsed + 10.0
		_record("%s brought news of Birch Camp back home." % resident.display_name)
		for host: NeighborCamp.Resident in neighbor.residents:
			if host.knows_birch_kindling:
				_record("%s at Birch Camp had learned to relight the hearth with kindling from fallen birch." % host.display_name)
	if resident.guided_scout_trip:
		var useful: bool = resident.carried_coconuts > 0 or brings_news or (resident.scout_target == NEIGHBOR_SCOUT_INDEX and not camp_present(FoodNames.Camp.BIRCH))
		resident.guidance_trust = clampf(resident.guidance_trust + (0.24 if useful else -0.22), -1.0, 1.0)
		resident.waits_for_guidance = clampf(resident.waits_for_guidance + (0.16 if useful else -0.24), 0.0, 0.8)
		resident.scouting_whisper_status = "%s returned with a useful find and became more receptive to guidance." % resident.display_name if useful else "%s returned without a new find and put less faith in your directions." % resident.display_name
		_record(resident.scouting_whisper_status)
		resident.guided_scout_trip = false
	if resident.scout_target == COAST_SCOUT_INDEX:
		if not coast_reported:
			_record("%s told the clearing how to reach the palms and tide pools." % resident.display_name)
			for host: CoastalCamp.Resident in coastal_camp.residents:
				if host.knows_tide:
					_record("%s at Tidepool Camp already knew when the sea uncovered the greens." % host.display_name)
				if host.knows_drying:
					_record("%s at Tidepool Camp had worked out how to keep greens by drying them on a rock." % host.display_name)
		coast_reported = true
		_next_coconut_trip = elapsed + 22.0
		if resident.carried_coconuts > 0:
			unopened_coconuts += resident.carried_coconuts
			_record("%s brought %d unopened coconuts to camp. Nobody could eat them through the shell." % [
				resident.display_name, resident.carried_coconuts,
			])
			resident.carried_coconuts = 0
	resident.task = Task.WAITING
	resident.scout_target = -1
	_scout = null
	_next_scout_at = elapsed + SCOUT_RECOVERY_SECONDS

func _remember_scout_trip(resident: Resident) -> void:
	var index: int = resident.scout_target
	var memory: ScoutMemory = resident.scout_memories.get(index)
	if memory == null:
		memory = ScoutMemory.new()
		resident.scout_memories[index] = memory
	var travel_seconds: float = elapsed - resident.scout_departure_time
	var hunger_gain: float = maxf(0.0, resident.hunger - resident.scout_departure_hunger)
	memory.record_trip(travel_seconds, resident.carried_coconuts, hunger_gain)
	resident.last_decline_context = -1
	var result: String = "%d coconuts" % resident.carried_coconuts if resident.carried_coconuts > 0 else "nothing to bring home"
	if index == NEIGHBOR_SCOUT_INDEX and not resident.neighbor_host.is_empty():
		result = "news of Birch Camp"
	elif index == NEIGHBOR_SCOUT_INDEX:
		result = "a berry patch and fallen birch"
	elif index == RidgeSettlement.SCOUT_INDEX:
		result = "a clearing with a berry patch"
	var hunger_note: String = " They came back hungry." if resident.hunger >= MEAL_HUNGER else ""
	_record("%s remembered the trip to %s: %ds and %s.%s" % [
		resident.display_name, SCOUT_NAMES[index].to_lower(), roundi(travel_seconds), result, hunger_note,
	])

func visit_status() -> String:
	if active_visit == null:
		return ""
	var traveler: String = _visitor(active_visit).display_name
	if active_visit.returning:
		if active_visit.tuber_payment_wood:
			return "%s is carrying the wood from the tuber trade back to Birch Camp." % traveler
		if active_visit.purpose == VisitPurpose.KINDLING_TRADE:
			if active_visit.kindling_payment_wood:
				return "%s is taking a dry stick from the kindling trade back to Birch Camp." % traveler
			if active_visit.cargo_freshness > 0.0:
				return "%s is taking the berries from the kindling trade back to Birch Camp." % traveler
		return "%s is heading home after a camp visit." % traveler
	if not active_visit.fire_lesson_host.is_empty():
		return "%s is watching %s prepare a spark at Birch Camp." % [traveler, active_visit.fire_lesson_host]
	if active_visit.storage_guide >= 0:
		var guide: Resident = residents[active_visit.storage_guide]
		var stop: String = "the overhang" if active_visit.storage_at_cover else "the open food pile"
		return "%s is following %s to %s." % [traveler, guide.display_name, stop]
	if active_visit.purpose == VisitPurpose.KINDLING_TRADE:
		if active_visit.carries_kindling:
			return "%s is carrying birch kindling to trade." % traveler
		return "%s is collecting a spare bundle at the fallen birch." % traveler
	if active_visit.purpose == VisitPurpose.TRADE:
		return "%s is carrying dry wood to Birch Camp to trade." % traveler
	if active_visit.purpose == VisitPurpose.TUBER_TRADE:
		return "%s is carrying a whole tuber to trade." % traveler
	var target: String = "the home camp" if active_visit.from_birch else "Birch Camp"
	return "%s is visiting %s." % [traveler, target]

func _visitor(visit: CampVisit) -> RefCounted:
	return neighbor.residents[visit.traveler_index] if visit.from_birch else residents[visit.traveler_index]

func _pick_visitor(from_birch: bool, tuber_seller: bool = false) -> int:
	if from_birch:
		var fallback: int = -1
		for index: int in range(neighbor.residents.size()):
			if _is_ridge_birch_visitor(index):
				continue
			if birch_kindling_work != null and birch_kindling_work.worker_index == index:
				continue
			if birch_storage_trial != null and birch_storage_trial.learner_index == index:
				continue
			if birch_storage_lesson != null and index in [birch_storage_lesson.guide_index, birch_storage_lesson.learner_index]:
				continue
			var host := neighbor.residents[index]
			if tuber_seller and not host.knows_scraper:
				continue
			if host.activity == NeighborCamp.Activity.AT_CAMP and host.hunger < 0.62 and host.position.distance_to(NEIGHBOR_SITE) <= 4.0:
				if tuber_seller:
					return index
				if host.dry_storage_teacher.is_empty():
					return index
				if fallback == -1:
					fallback = index
		return fallback
	else:
		var fallback: int = -1
		for index: int in range(residents.size()):
			var resident: Resident = residents[index]
			var ready: bool = resident.task in [Task.WAITING, Task.WATCHING] and resident.hunger < MEAL_HUNGER
			if resident.heard_about_neighbor and ready and resident.position.distance_to(FOOD_STORE) <= 7.0:
				if resident.knows_home_scraper and neighbor.residents.any(func(host: NeighborCamp.Resident) -> bool: return host.scraper_teacher.is_empty()):
					return index
				if not resident.knows_ignition and not resident.saw_ignition:
					return index
				if fallback == -1:
					fallback = index
		return fallback
	return -1

func _start_social_visit() -> void:
	if _try_start_tuber_trade():
		return
	var from_birch: bool = birch_visits_next
	var birch_trade_possible: bool = neighbor.food <= 2 and _birch_can_offer_kindling()
	var home_trade_possible: bool = _home_can_offer_trade()
	if regular_trade_route and birch_trade_possible != home_trade_possible and _route_choices.randf() < 0.67:
		from_birch = birch_trade_possible
	var index: int = _pick_visitor(from_birch)
	if index == -1:
		from_birch = not from_birch
		index = _pick_visitor(from_birch)
	if index == -1:
		next_visit_at = elapsed + 4.0
		return
	var visit := CampVisit.new()
	visit.from_birch = from_birch
	visit.traveler_index = index
	var own_food: int = neighbor.food if from_birch else stored_food
	var trade_odds: float = clampf(0.68 + trade_score * 0.07 + home_trusts_birch * 0.12, 0.3, 0.96)
	if from_birch and birch_trade_possible and _route_choices.randf() < trade_odds:
		visit.purpose = VisitPurpose.KINDLING_TRADE
	elif not from_birch and home_trade_possible and _route_choices.randf() < trade_odds:
		dry_sticks -= 1
		visit.carries_trade_stick = true
		visit.purpose = VisitPurpose.TRADE
	elif own_food <= 1:
		visit.purpose = VisitPurpose.REQUEST
	elif own_food >= 3:
		visit.cargo_freshness = _pack_berries(from_birch, 2)
		if visit.cargo_freshness > 0.0:
			visit.purpose = VisitPurpose.GIFT
	active_visit = visit
	birch_visits_next = not from_birch
	if not from_birch:
		residents[index].task = Task.SOCIAL_VISIT
	var reason: String = "to say hello"
	if visit.purpose == VisitPurpose.REQUEST:
		reason = "to ask for food"
	elif visit.purpose == VisitPurpose.GIFT:
		reason = "with a gift of berries"
	elif visit.purpose == VisitPurpose.TRADE:
		reason = "to offer dry wood for berries"
	elif visit.purpose == VisitPurpose.KINDLING_TRADE:
		reason = "to offer birch kindling"
	_record("%s set out for %s %s." % [_visitor(visit).display_name, "the home camp" if from_birch else "Birch Camp", reason])

func _try_start_tuber_trade() -> bool:
	if neighbor.food < neighbor.food_reserve_for_aid(false) or neighbor.whole_tuber_left <= 0.0:
		return false
	var index: int = _pick_visitor(true, true)
	if index < 0:
		return false
	var seller: NeighborCamp.Resident = neighbor.residents[index]
	var travel_seconds: float = seller.position.distance_to(FOOD_STORE) / WALK_SPEED
	if neighbor.whole_tuber_left <= travel_seconds + 4.0:
		return false
	var visit := CampVisit.new()
	visit.from_birch = true
	visit.traveler_index = index
	visit.purpose = VisitPurpose.TUBER_TRADE
	visit.whole_tuber_left = neighbor.whole_tuber_left
	neighbor.whole_tuber_left = 0.0
	active_visit = visit
	birch_visits_next = false
	_record("%s packed a whole tuber to trade for dry wood. Birch kept enough meals for its settlers." % seller.display_name)
	return true

func _pack_berries(from_birch: bool, reserve: int, destination: Vector2 = NEIGHBOR_SITE) -> float:
	if from_birch:
		if neighbor.offer_food(1, reserve):
			return food_sources[RED_BERRY_SOURCE_INDEX].shelf_life
		return 0.0
	var portion: StoredPortion = _find_berries_to_pack(reserve, destination)
	if portion == null:
		return 0.0
	food_pile.erase(portion)
	return portion.freshness_left

func _find_berries_to_pack(reserve: int, destination: Vector2) -> StoredPortion:
	if stored_food <= reserve:
		return null
	var fresh_enough: float = destination.distance_to(FOOD_STORE) / WALK_SPEED + 1.0
	for portion: StoredPortion in food_pile:
		var source: FoodSource = food_sources[portion.source_index]
		if portion.storage == FoodStorage.IN_TRANSIT or portion.freshness_left <= fresh_enough:
			continue
		if not source.looks_similar_to(food_sources[RED_BERRY_SOURCE_INDEX]) or source.leaf_shape != LeafShape.ROUND:
			continue
		if _storage_trial != null and _storage_trial.portion == portion:
			continue
		return portion
	return null

func _advance_social_visit(step: float) -> void:
	if regular_trade_route and elapsed - last_trade_success >= 190.0:
		regular_trade_route = false
		trade_score = 0
		_record("The trade route between the camps went quiet. Too long had passed without a useful exchange.")
	if active_visit == null:
		if neighbor_contact_reported and elapsed >= next_visit_at:
			_start_social_visit()
		return
	var visit: CampVisit = active_visit
	var traveler := _visitor(visit)
	traveler.previous_position = traveler.position
	traveler.hunger = minf(1.0, traveler.hunger + 0.0125 * step)
	visit.cargo_freshness = maxf(0.0, visit.cargo_freshness - step)
	if visit.whole_tuber_left > 0.0:
		visit.whole_tuber_left = maxf(0.0, visit.whole_tuber_left - step)
		if visit.whole_tuber_left == 0.0:
			_record("%s's whole tuber spoiled along the way." % traveler.display_name)
			visit.returning = true
	if visit.storage_guide >= 0:
		_advance_visitor_storage_lesson(visit, step)
		return
	if visit.purpose == VisitPurpose.KINDLING_TRADE and not visit.returning and not visit.carries_kindling:
		_collect_kindling_for_trade(visit, step)
		return
	var home: Vector2 = NEIGHBOR_SITE if visit.from_birch else FOOD_STORE
	if visit.returning and visit.carries_kindling:
		home = BIRCH_DEADFALL
	var other: Vector2 = FOOD_STORE if visit.from_birch else NEIGHBOR_SITE
	var destination: Vector2 = home if visit.returning else other
	traveler.position = traveler.position.move_toward(destination, WALK_SPEED * step)
	if not traveler.position.is_equal_approx(destination):
		return
	if visit.returning:
		_finish_social_visit(visit)
		return
	if not visit.fire_lesson_host.is_empty():
		if elapsed >= visit.fire_lesson_until:
			_finish_birch_fire_lesson(visit)
			visit.fire_lesson_host = ""
			visit.returning = true
		return
	visit.wait_seconds += step
	var host_name: String = _visit_host_name(visit.from_birch)
	if host_name.is_empty():
		if visit.wait_seconds >= VISIT_PATIENCE:
			_record("%s waited, but found no one nearby to speak with." % traveler.display_name)
			visit.returning = true
	elif visit.wait_seconds >= 2.0:
		_resolve_social_visit(visit, host_name)
		visit.returning = not (_offer_visitor_storage_lesson(visit) or _offer_birch_fire_lesson(visit, host_name))

func _offer_visitor_storage_lesson(visit: CampVisit) -> bool:
	if not visit.from_birch or visit.cargo_freshness > 0.0 or visit.purpose == VisitPurpose.TUBER_TRADE:
		return false
	var visitor: NeighborCamp.Resident = neighbor.residents[visit.traveler_index]
	if visitor.hunger >= 0.87 or not visitor.dry_storage_teacher.is_empty():
		return false
	for guide: Resident in residents:
		if not guide.knows_dry_storage or guide.task not in [Task.WAITING, Task.WATCHING]:
			continue
		if guide.hunger >= MEAL_HUNGER or guide.position.distance_to(FOOD_STORE) > 8.0:
			continue
		visit.storage_guide = residents.find(guide)
		guide.task = Task.SHOWING_DRY_STORAGE
		_record("%s invited %s to look at both food stores." % [guide.display_name, visitor.display_name])
		return true
	return false

func _advance_visitor_storage_lesson(visit: CampVisit, step: float) -> void:
	var guide: Resident = residents[visit.storage_guide]
	var visitor: NeighborCamp.Resident = neighbor.residents[visit.traveler_index]
	if guide.task != Task.SHOWING_DRY_STORAGE:
		visit.storage_guide = -1
		visit.returning = true
		return
	var site: Vector2 = OVERHANG_STORE if visit.storage_at_cover else FOOD_STORE
	var listening_spot: Vector2 = site + Vector2(-0.85, 0.65)
	visitor.position = visitor.position.move_toward(listening_spot, WALK_SPEED * step)
	if visitor.position.distance_to(listening_spot) > 0.2 or guide.position.distance_to(site) > 0.6:
		return
	visit.storage_talk_seconds += step
	if visit.storage_talk_seconds < 1.5:
		return
	if not visit.storage_at_cover:
		_record("%s showed %s where rain reached the food at the open pile." % [guide.display_name, visitor.display_name])
		visit.storage_at_cover = true
		visit.storage_talk_seconds = 0.0
		return
	visitor.dry_storage_teacher = guide.display_name
	food_names.discover(FoodNames.Camp.HOME, Topic.ROCK_SHELTER, guide.display_name)
	food_names.pass_word(FoodNames.Camp.HOME, FoodNames.Camp.BIRCH, Topic.ROCK_SHELTER, guide.display_name, visitor.display_name)
	guide.task = Task.WAITING
	visit.storage_guide = -1
	visit.returning = true
	_record("%s and %s compared the dry spot under the overhang with the open pile. %s took the idea home to Birch Camp." % [
		guide.display_name, visitor.display_name, visitor.display_name,
	])

func _offer_birch_fire_lesson(visit: CampVisit, host_name: String) -> bool:
	if visit.from_birch or raining or birch_sticks == 0:
		return false
	var learner: Resident = residents[visit.traveler_index]
	if learner.saw_ignition or learner.knows_ignition or learner.hunger >= 0.85:
		return false
	var odds: float = clampf(0.78 + birch_trusts_home * 0.18, 0.35, 0.95)
	if _route_choices.randf() >= odds:
		return false
	visit.fire_lesson_host = host_name
	visit.fire_lesson_until = elapsed + 2.5
	_record("%s invited %s to stay and see how Birch Camp starts a fire." % [host_name, learner.display_name])
	return true

func _finish_birch_fire_lesson(visit: CampVisit) -> void:
	var learner: Resident = residents[visit.traveler_index]
	for host in neighbor.residents:
		if host.display_name != visit.fire_lesson_host or host.position.distance_to(NEIGHBOR_SITE) > 5.0:
			continue
		if birch_sticks > 0 and not raining:
			birch_sticks -= 1
			birch_practice_flame_until = elapsed + 4.0
			learner.saw_ignition = true
			learner.birch_fire_teacher = host.display_name
			food_names.discover(FoodNames.Camp.BIRCH, Topic.FIRE, host.display_name)
			food_names.pass_word(FoodNames.Camp.BIRCH, FoodNames.Camp.HOME, Topic.FIRE, host.display_name, learner.display_name)
			_record("%s watched %s strike a spark and catch it in dry fuel at Birch Camp. They still had to try it at home." % [learner.display_name, host.display_name])
			return
		break
	_record("%s left Birch Camp before seeing a spark catch." % learner.display_name)

func _visit_host_name(at_home: bool) -> String:
	if at_home:
		for resident: Resident in residents:
			if resident.task not in [Task.RECOVERING, Task.RIDGE_SETTLER, Task.VISITING_RIDGE] and resident.position.distance_to(FOOD_STORE) <= 6.0:
				return resident.display_name
	else:
		for index: int in range(neighbor.residents.size()):
			if _is_ridge_birch_visitor(index):
				continue
			var host: NeighborCamp.Resident = neighbor.residents[index]
			if host.position.distance_to(NEIGHBOR_SITE) <= 5.0:
				return host.display_name
	return ""

func _resolve_social_visit(visit: CampVisit, host_name: String) -> void:
	var name: String = _visitor(visit).display_name
	var from_camp: int = FoodNames.Camp.BIRCH if visit.from_birch else FoodNames.Camp.HOME
	var to_camp: int = FoodNames.Camp.HOME if visit.from_birch else FoodNames.Camp.BIRCH
	food_names.languages.record_contact(from_camp, to_camp)
	food_names.exchange_words(from_camp, to_camp, RED_BERRY_SOURCE_INDEX, name, host_name)
	_say_phrase(to_camp, host_name, "hello", "Hello!")
	_say_phrase(from_camp, name, "farewell", "See you again!")
	if visit.from_birch:
		var learner: NeighborCamp.Resident = neighbor.residents[visit.traveler_index]
		for resident: Resident in residents:
			if resident.knows_home_scraper and resident.task != Task.RIDGE_SETTLER and resident.position.distance_to(learner.position) <= WITNESS_RADIUS:
				_show_birch_scraper(FoodNames.Camp.HOME, resident.display_name, learner)
				break
	elif residents[visit.traveler_index].knows_home_scraper:
		for host: NeighborCamp.Resident in neighbor.residents:
			if host.display_name == host_name:
				_show_birch_scraper(FoodNames.Camp.HOME, name, host)
				break
	if not ridge.birch_heard_storage_need and _ridge_lacks_dry_storage():
		var home_speaker: String = host_name if visit.from_birch else name
		for resident: Resident in residents:
			if resident.display_name == home_speaker and resident.ridge_reports > 0:
				ridge.birch_heard_storage_need = true
				_record("%s told a Birch villager that Ridge Camp was still keeping its berries in the open." % home_speaker)
				break
	match visit.purpose:
		VisitPurpose.GREETING:
			_record("%s and %s stopped to talk about the two camps." % [name, host_name])
		VisitPurpose.GIFT:
			if visit.cargo_freshness <= 0.0:
				_record("%s's berry gift spoiled along the way." % name)
				return
			_receive_visit_food(not visit.from_birch, visit.cargo_freshness)
			visit.cargo_freshness = 0.0
			_remember_visit_treatment(visit.from_birch, 0.22)
			_record("%s gave %s a portion of berries. The receiving camp remembered the gift." % [name, host_name])
		VisitPurpose.REQUEST:
			var host_trust: float = home_trusts_birch if visit.from_birch else birch_trusts_home
			var reserve: int = 1 if host_trust > 0.2 else 2
			if _route_choices.randf() < clampf(0.76 + host_trust * 0.21, 0.2, 0.96):
				visit.cargo_freshness = _pack_berries(not visit.from_birch, reserve)
			if visit.cargo_freshness > 0.0:
				_remember_visit_treatment(not visit.from_birch, 0.26)
				_record("%s asked for food. %s shared a portion that they could spare." % [name, host_name])
			else:
				_remember_visit_treatment(not visit.from_birch, -0.14)
				_record("%s asked for food. %s chose to keep their stores." % [name, host_name])
		VisitPurpose.TRADE:
			_resolve_wood_trade(visit, name, host_name)
		VisitPurpose.KINDLING_TRADE:
			_resolve_kindling_trade(visit, host_name)
		VisitPurpose.TUBER_TRADE:
			_resolve_tuber_trade(visit, host_name)

func _resolve_tuber_trade(visit: CampVisit, host_name: String) -> void:
	if visit.whole_tuber_left <= 0.0:
		return
	var seller: NeighborCamp.Resident = neighbor.residents[visit.traveler_index]
	if home_birch_tuber_left > 0.0 or stored_food > 2 or dry_sticks < 2:
		_record("%s offered a whole tuber, but %s passed on the exchange." % [seller.display_name, host_name])
		return
	dry_sticks -= 1
	home_birch_tuber_left = visit.whole_tuber_left
	visit.whole_tuber_left = 0.0
	visit.tuber_payment_wood = true
	food_names.pass_word(FoodNames.Camp.BIRCH, FoodNames.Camp.HOME, Topic.WOODLAND_TUBER, seller.display_name, host_name)
	for resident: Resident in residents:
		if resident.display_name == host_name and resident.birch_tuber_teacher.is_empty():
			resident.birch_tuber_teacher = seller.display_name
			break
	_record("%s traded a whole tuber to %s for dry wood and showed where to begin peeling. The tuber stayed whole for storage." % [seller.display_name, host_name])

func _show_birch_scraper(origin: int, teacher: String, learner: NeighborCamp.Resident) -> void:
	if not learner.scraper_teacher.is_empty() or learner.activity == NeighborCamp.Activity.WATCHING_SCRAPER:
		return
	learner.scraper_teacher = teacher
	food_names.pass_word(origin, FoodNames.Camp.BIRCH, Topic.HANDLED_SCRAPER, teacher, learner.display_name)
	_record("%s showed %s the handled scraper. %s wondered whether it would peel the tough tubers in the south woodland." % [teacher, learner.display_name, learner.display_name])

func _home_can_offer_trade() -> bool:
	return dry_sticks >= 2 and stored_food <= 2

func _birch_can_offer_kindling() -> bool:
	if birch_kindling_stock < 2 or (birch_fuel <= 4.0 and birch_sticks == 0):
		return false
	for resident: NeighborCamp.Resident in neighbor.residents:
		if resident.knows_birch_kindling:
			return true
	return false

func _collect_kindling_for_trade(visit: CampVisit, step: float) -> void:
	var traveler: NeighborCamp.Resident = neighbor.residents[visit.traveler_index]
	traveler.position = traveler.position.move_toward(BIRCH_DEADFALL, WALK_SPEED * step)
	if not traveler.position.is_equal_approx(BIRCH_DEADFALL):
		return
	if not _birch_can_offer_kindling():
		_record("%s left the kindling at Birch Camp. The camp needed the reserve." % traveler.display_name)
		visit.returning = true
		return
	birch_kindling_stock -= 1
	visit.carries_kindling = true
	_record("%s picked up a spare bundle of kindling and left the reserve at Birch Camp." % traveler.display_name)

func _advance_birch_hearth(step: float) -> void:
	# Birch Camp has its own supply of fallen wood and already knows how to start its hearth.
	if birch_sticks < 2:
		birch_wood_time += step
		if birch_wood_time >= 30.0:
			birch_wood_time -= 30.0
			birch_sticks += 1
	birch_fuel = maxf(0.0, birch_fuel - step * (1.6 if raining else 1.0))
	if birch_fuel <= 1.0 and birch_sticks > 0:
		birch_sticks -= 1
		birch_fuel += 17.0

func birch_kindling_status() -> String:
	if not neighbor_contact_reported:
		return ""
	if birch_kindling_work != null:
		var worker: String = neighbor.residents[birch_kindling_work.worker_index].display_name
		if birch_kindling_work.stage == BirchKindlingWork.Stage.SEARCHING:
			return "%s is looking for dry kindling at the fallen birch." % worker
		return "%s is bringing birch kindling to the hearth." % worker
	var learners := PackedStringArray()
	for host: NeighborCamp.Resident in neighbor.residents:
		if host.knows_birch_kindling:
			learners.append(host.display_name)
	return "" if learners.is_empty() else "Birch kindling: %s" % ", ".join(learners)

func _advance_birch_kindling(step: float) -> void:
	var bundle_out_for_trade: bool = active_visit != null and active_visit.carries_kindling
	if birch_kindling_stock + int(bundle_out_for_trade) < BIRCH_KINDLING_CAPACITY:
		birch_kindling_regrow += step
		if birch_kindling_regrow >= BIRCH_KINDLING_REGROW_SECONDS:
			birch_kindling_stock += 1
			birch_kindling_regrow -= BIRCH_KINDLING_REGROW_SECONDS
	if birch_fuel > 0.0:
		birch_kindling_work = null
		return
	if birch_kindling_work == null:
		_start_birch_kindling_search()
		return
	var work: BirchKindlingWork = birch_kindling_work
	var host: NeighborCamp.Resident = neighbor.residents[work.worker_index]
	var searching: bool = work.stage == BirchKindlingWork.Stage.SEARCHING
	var destination: Vector2 = BIRCH_DEADFALL if searching else NEIGHBOR_SITE + Vector2(-0.95, 0.25)
	if not _walk_birch_resident(host, destination, step):
		return
	if work.stage == BirchKindlingWork.Stage.CARRYING:
		work.stage = BirchKindlingWork.Stage.TRYING
	work.seconds_at_site += step
	if work.seconds_at_site < 1.5:
		return
	if searching:
		if not host.knows_birch_kindling and _route_choices.randf() >= 0.7:
			_finish_birch_kindling_search()
			if neighbor_contact_reported:
				_record("%s checked the fallen birch, but everything they tried felt too damp." % host.display_name)
			return
		birch_kindling_stock -= 1
		work.stage = BirchKindlingWork.Stage.CARRYING
		work.seconds_at_site = 0.0
		if neighbor_contact_reported and not host.knows_birch_kindling:
			_record("%s found dry bark and twigs tucked under the fallen birch and carried them back to the cold hearth." % host.display_name)
		return
	birch_fuel = 12.0
	if neighbor_contact_reported and not host.knows_birch_kindling:
		_record("%s caught a spark in the dry bark and got the twigs burning. Birch Camp had a new way to relight the hearth when dry sticks ran out." % host.display_name)
	host.knows_birch_kindling = true
	_finish_birch_kindling_search()

func _start_birch_kindling_search() -> void:
	if birch_kindling_stock == 0 or elapsed < next_birch_kindling_search or birch_storage_lesson != null:
		return
	var fallback: int = -1
	for index: int in range(neighbor.residents.size()):
		if _is_ridge_birch_visitor(index):
			continue
		if active_visit != null and active_visit.from_birch and active_visit.traveler_index == index:
			continue
		if birch_storage_trial != null and birch_storage_trial.learner_index == index:
			continue
		var host: NeighborCamp.Resident = neighbor.residents[index]
		if host.activity != NeighborCamp.Activity.AT_CAMP or host.hunger >= NeighborCamp.MEAL_HUNGER:
			continue
		fallback = index
		if host.knows_birch_kindling:
			break
	if fallback >= 0:
		birch_kindling_work = BirchKindlingWork.new(fallback)

func _finish_birch_kindling_search() -> void:
	birch_kindling_work = null
	next_birch_kindling_search = elapsed + 12.0

func birch_storage_status() -> String:
	if birch_storage_lesson != null:
		var guide: NeighborCamp.Resident = neighbor.residents[birch_storage_lesson.guide_index]
		var learner: NeighborCamp.Resident = neighbor.residents[birch_storage_lesson.learner_index]
		var stop: String = "the rock shelf" if birch_storage_lesson.at_cover else "the open pile"
		return "%s is showing %s %s at Birch Camp." % [guide.display_name, learner.display_name, stop]
	if birch_storage_trial != null:
		var learner: NeighborCamp.Resident = neighbor.residents[birch_storage_trial.learner_index]
		return "%s is comparing open and covered food at Birch Camp." % learner.display_name
	var learners := PackedStringArray()
	for host: NeighborCamp.Resident in neighbor.residents:
		if host.knows_dry_storage:
			learners.append(host.display_name)
	if not learners.is_empty():
		return "Birch Camp dry storage: %s" % ", ".join(learners)
	return ""

func _start_birch_storage_lesson() -> void:
	if birch_kindling_work != null:
		return
	var guide_index: int = -1
	var learner_index: int = -1
	for index: int in range(neighbor.residents.size()):
		if _is_ridge_birch_visitor(index):
			continue
		if active_visit != null and active_visit.from_birch and active_visit.traveler_index == index:
			continue
		var host: NeighborCamp.Resident = neighbor.residents[index]
		if host.activity != NeighborCamp.Activity.AT_CAMP or host.hunger >= 0.48:
			continue
		if host.knows_dry_storage:
			guide_index = index
		elif host.dry_storage_teacher.is_empty():
			learner_index = index
	if guide_index < 0 or learner_index < 0:
		return
	birch_storage_lesson = BirchStorageLesson.new(guide_index, learner_index)
	_record("%s asked %s to walk between Birch Camp's two food stores." % [
		neighbor.residents[guide_index].display_name, neighbor.residents[learner_index].display_name,
	])

func _advance_birch_storage_lesson(step: float) -> void:
	var lesson: BirchStorageLesson = birch_storage_lesson
	var guide: NeighborCamp.Resident = neighbor.residents[lesson.guide_index]
	var learner: NeighborCamp.Resident = neighbor.residents[lesson.learner_index]
	var site: Vector2 = BIRCH_COVERED_STORE if lesson.at_cover else BIRCH_OPEN_STORE
	var guide_arrived: bool = _walk_birch_resident(guide, site, step)
	var learner_arrived: bool = _walk_birch_resident(learner, site + Vector2(-0.85, 0.65), step)
	if not guide_arrived or not learner_arrived:
		return
	lesson.talk_seconds += step
	if lesson.talk_seconds < 1.5:
		return
	if not lesson.at_cover:
		lesson.at_cover = true
		lesson.talk_seconds = 0.0
		_record("%s and %s stopped at Birch Camp's open pile. %s described how their sample spoiled there." % [
			guide.display_name, learner.display_name, guide.display_name,
		])
		return
	learner.dry_storage_teacher = guide.display_name
	birch_storage_lesson = null
	_record("%s showed %s where the other sample stayed fresh under the rock shelf. %s could try the comparison themselves." % [
		guide.display_name, learner.display_name, learner.display_name,
	])

func _walk_birch_resident(host: NeighborCamp.Resident, destination: Vector2, step: float) -> bool:
	host.previous_position = host.position
	host.hunger = minf(1.0, host.hunger + 0.035 * step)
	host.position = host.position.move_toward(destination, WALK_SPEED * step)
	return host.position.is_equal_approx(destination)

func _advance_birch_storage_trial(step: float) -> void:
	if birch_storage_trial == null:
		_start_birch_storage_trial()
		return
	var trial: BirchStorageTrial = birch_storage_trial
	var learner: NeighborCamp.Resident = neighbor.residents[trial.learner_index]
	var stage: BirchStorageTrial.Stage = trial.stage
	var sample_age: float = elapsed - trial.sampled_at
	if stage >= BirchStorageTrial.Stage.WAITING and sample_age >= NeighborCamp.COVERED_FRESH_SECONDS:
		_record("%s missed the chance to compare the two samples before both spoiled." % learner.display_name)
		birch_storage_trial = null
		return
	if stage == BirchStorageTrial.Stage.WAITING:
		if sample_age >= BIRCH_OPEN_FRESH_SECONDS and learner.activity == NeighborCamp.Activity.AT_CAMP:
			trial.stage = BirchStorageTrial.Stage.CHECK_OPEN
		return

	var destination: Vector2
	match stage:
		BirchStorageTrial.Stage.GATHERING: destination = learner.berry_spot
		BirchStorageTrial.Stage.OPEN_PILE, BirchStorageTrial.Stage.CHECK_OPEN: destination = BIRCH_OPEN_STORE
		_: destination = BIRCH_COVERED_STORE
	if not _walk_birch_resident(learner, destination, step):
		return
	match stage:
		BirchStorageTrial.Stage.GATHERING:
			if neighbor.berries == 0:
				birch_storage_trial = null
				return
			neighbor.berries -= 1
			trial.sampled_at = elapsed
			trial.stage = BirchStorageTrial.Stage.OPEN_PILE
		BirchStorageTrial.Stage.OPEN_PILE:
			trial.stage = BirchStorageTrial.Stage.SHELTER
		BirchStorageTrial.Stage.SHELTER:
			trial.stage = BirchStorageTrial.Stage.WAITING
			_record("%s left one small sample in the open and another under the rock shelf." % learner.display_name)
		BirchStorageTrial.Stage.CHECK_OPEN:
			trial.stage = BirchStorageTrial.Stage.CHECK_COVER
			_record("%s checked the open sample and found it spoiled." % learner.display_name)
		BirchStorageTrial.Stage.CHECK_COVER:
			learner.knows_dry_storage = true
			birch_storage_trial = null
			_record("%s found the covered sample still fresh. They started keeping some of Birch Camp's berries under the rock shelf." % learner.display_name)

func _start_birch_storage_trial() -> void:
	if neighbor.food == 0 or neighbor.berries == 0:
		return
	for index: int in range(neighbor.residents.size()):
		if _is_ridge_birch_visitor(index):
			continue
		if birch_kindling_work != null and birch_kindling_work.worker_index == index:
			continue
		if active_visit != null and active_visit.from_birch and active_visit.traveler_index == index:
			continue
		var learner: NeighborCamp.Resident = neighbor.residents[index]
		if learner.dry_storage_teacher.is_empty() or learner.knows_dry_storage:
			continue
		if learner.activity != NeighborCamp.Activity.AT_CAMP or learner.hunger >= 0.48:
			continue
		birch_storage_trial = BirchStorageTrial.new(index)
		_record("%s went to gather berries to try %s's storage idea at Birch Camp." % [learner.display_name, learner.dry_storage_teacher])
		return

func _resolve_wood_trade(visit: CampVisit, traveler: String, host: String) -> void:
	if birch_sticks >= 3:
		_record("%s offered dry wood, but %s already had enough at Birch Camp." % [traveler, host])
		return
	var reserve: int = 1
	for resident in neighbor.residents:
		if resident.hunger >= NeighborCamp.MEAL_HUNGER:
			reserve = 2
	var odds: float = clampf(0.86 + birch_trusts_home * 0.16, 0.5, 0.98)
	if _route_choices.randf() >= odds or not neighbor.offer_food(1, reserve):
		_record("%s offered dry wood, but %s held on to Birch Camp's berries." % [traveler, host])
		return
	birch_sticks += 1
	visit.carries_trade_stick = false
	visit.cargo_freshness = food_sources[RED_BERRY_SOURCE_INDEX].shelf_life
	_remember_visit_treatment(false, 0.1)
	_record("%s and %s exchanged dry wood for berries. Birch kept the wood for its hearth." % [traveler, host])

func _resolve_kindling_trade(visit: CampVisit, host_name: String) -> void:
	var seller: NeighborCamp.Resident = neighbor.residents[visit.traveler_index]
	var bundles_at_home: int = home_kindling_total()
	if bundles_at_home >= HOME_KINDLING_CAPACITY:
		_record("%s offered kindling, but %s already had enough at home." % [seller.display_name, host_name])
		return
	var reserve: int = 1
	for resident: Resident in residents:
		if resident.hunger >= MEAL_HUNGER:
			reserve = 2
			break
	var odds: float = clampf(0.84 + home_trusts_birch * 0.2, 0.48, 0.97)
	if _route_choices.randf() >= odds:
		_record("%s offered kindling, but %s passed on the exchange." % [seller.display_name, host_name])
		return
	visit.cargo_freshness = _pack_berries(false, reserve)
	var payment: String = "fresh berries"
	if visit.cargo_freshness <= 0.0:
		if dry_sticks < 2 or dry_sticks + forest_sticks < 3 or bundles_at_home > 0 or birch_sticks >= 3:
			_record("%s offered kindling. Home had no fresh berries to spare, and no deal was made for dry wood." % seller.display_name)
			return
		dry_sticks -= 1
		visit.kindling_payment_wood = true
		payment = "a dry stick"
	visit.carries_kindling = false
	home_unpacked_kindling += 1
	for resident: Resident in residents:
		if resident.display_name == host_name and resident.kindling_guide.is_empty():
			resident.kindling_guide = seller.display_name
			break
	_remember_visit_treatment(true, 0.1)
	_record("%s traded a bundle of birch kindling to %s for %s and explained how Birch Camp used it." % [seller.display_name, host_name, payment])

func home_kindling_total() -> int:
	var bundles: int = home_kindling + home_unpacked_kindling
	for resident: Resident in residents:
		if resident.carrying_ignition_kindling or resident.task == Task.STORING_KINDLING:
			bundles += 1
	return bundles

func _receive_visit_food(at_birch: bool, freshness: float) -> void:
	if at_birch:
		neighbor.food += 1
	else:
		food_pile.append(StoredPortion.new(RED_BERRY_SOURCE_INDEX, freshness, FoodStorage.OPEN_GROUND))

func _remember_visit_treatment(giver_is_birch: bool, change: float) -> void:
	if giver_is_birch:
		home_trusts_birch = clampf(home_trusts_birch + change, -1.0, 1.0)
	else:
		birch_trusts_home = clampf(birch_trusts_home + change, -1.0, 1.0)

func _finish_social_visit(visit: CampVisit) -> void:
	var traveler := _visitor(visit)
	if visit.cargo_freshness > 0.0:
		_receive_visit_food(visit.from_birch, visit.cargo_freshness)
		if visit.purpose == VisitPurpose.REQUEST:
			_record("%s got home with berries from the other camp." % traveler.display_name)
	if visit.purpose == VisitPurpose.TRADE:
		_finish_trade_trip(visit, traveler.display_name)
	elif visit.purpose == VisitPurpose.KINDLING_TRADE:
		_finish_kindling_trade(visit, traveler.display_name)
	elif visit.purpose == VisitPurpose.TUBER_TRADE:
		if visit.tuber_payment_wood:
			birch_sticks += 1
			_trade_trip_succeeded(true, "%s brought dry wood back from the whole-tuber trade." % traveler.display_name)
		elif visit.whole_tuber_left > 0.0:
			neighbor.whole_tuber_left = maxf(neighbor.whole_tuber_left, visit.whole_tuber_left)
			_record("%s returned the unsold tuber to Birch's reserve." % traveler.display_name)
	if not visit.from_birch:
		residents[visit.traveler_index].task = Task.WAITING
	active_visit = null
	next_visit_at = elapsed + VISIT_INTERVAL

func _finish_trade_trip(visit: CampVisit, traveler: String) -> void:
	if visit.carries_trade_stick:
		dry_sticks += 1
		_record("%s returned with the wood after finding no exchange." % traveler)
	if not visit.carries_trade_stick and visit.cargo_freshness > 0.0:
		_trade_trip_succeeded(false, "%s returned with berries from the wood trade." % traveler)
	else:
		if not visit.carries_trade_stick:
			_record("%s brought no usable berries home. They had spoiled on the return walk." % traveler)
		_trade_trip_failed()

func _finish_kindling_trade(visit: CampVisit, traveler: String) -> void:
	if visit.kindling_payment_wood or visit.cargo_freshness > 0.0:
		if visit.kindling_payment_wood:
			birch_sticks += 1
		completed_kindling_trades += 1
		var goods: String = "a dry stick" if visit.kindling_payment_wood else "berries"
		_trade_trip_succeeded(true, "%s returned with %s from the kindling trade." % [traveler, goods])
		return
	if visit.carries_kindling:
		birch_kindling_stock += 1
		_record("%s returned the unsold kindling to Birch Camp." % traveler)
	_trade_trip_failed()

func _trade_trip_succeeded(from_birch: bool, detail: String) -> void:
	completed_trades += 1
	trade_score = mini(4, trade_score + 2)
	last_trade_success = elapsed
	_remember_visit_treatment(not from_birch, 0.1)
	_record(detail)
	if trade_score >= 4 and not regular_trade_route:
		regular_trade_route = true
		_record("Repeated exchanges made the walk worthwhile. The camps began to rely on a regular trade route.")

func _trade_trip_failed() -> void:
	trade_score = maxi(0, trade_score - 1)
	if regular_trade_route and trade_score <= 1:
		regular_trade_route = false
		_record("The trade route went quiet after too many unproductive trips.")

func _share_coast_route() -> void:
	if not coast_reported:
		return
	for speaker: Resident in residents:
		if not speaker.visited_coast or speaker.task in [Task.RECOVERING, Task.RIDGE_SETTLER] or speaker.position.distance_to(FOOD_STORE) > 5.0:
			continue
		for listener: Resident in residents:
			if listener.task == Task.RIDGE_SETTLER or listener.knows_coast or listener.position.distance_to(speaker.position) > WITNESS_RADIUS:
				continue
			listener.knows_coast = true
			_record("%s told %s how to reach the coast where the coconuts grow." % [speaker.display_name, listener.display_name])

func _record_coastal_event(detail: String) -> void:
	if coast_reported:
		_record(detail)

func _advance_coastal_trade(step: float) -> void:
	if coastal_camp.trade_resident < 0:
		coastal_camp.try_start_trade(elapsed, FOOD_STORE, NEIGHBOR_SITE)
		if coastal_camp.trade_resident >= 0:
			var trader: CoastalCamp.Resident = coastal_camp.residents[coastal_camp.trade_resident]
			var carried_source: int = dried_greens_source_index if coastal_camp.trade_dried else shore_greens_source_index
			_name_discovery(FoodNames.Camp.TIDEPOOL, carried_source, trader.display_name)
		return
	if not coastal_camp.advance_trader(step, FOOD_STORE, FOREST_STICKS, NEIGHBOR_SITE):
		return
	var visitor: CoastalCamp.Resident = coastal_camp.residents[coastal_camp.trade_resident]
	if coastal_camp.trade_forest_pickup:
		coastal_camp.trade_forest_pickup = false
		coastal_camp.trade_wood = true
		_record("%s picked up the promised dry stick at the forest pile." % visitor.display_name)
		return
	if coastal_camp.trade_returning:
		coastal_camp.finish_trade(elapsed)
		return
	var host_name: String = _visit_host_name(not coastal_camp.trade_to_birch)
	if host_name.is_empty():
		coastal_camp.trade_wait += step
		if coastal_camp.trade_wait >= VISIT_PATIENCE:
			coastal_camp.begin_trade_return()
			_record("%s waited at the food pile, then left when nobody came to trade." % visitor.display_name)
		return
	if coastal_camp.trade_to_birch:
		_resolve_birch_greens_trade(visitor, host_name)
	else:
		_resolve_home_greens_trade(visitor, host_name)
	coastal_camp.begin_trade_return()

func _resolve_birch_greens_trade(visitor: CoastalCamp.Resident, host_name: String) -> void:
	food_names.languages.record_contact(FoodNames.Camp.TIDEPOOL, FoodNames.Camp.BIRCH)
	var can_pay: bool = birch_sticks >= 2 or (birch_sticks == 1 and birch_fuel >= 8.0 and neighbor.food <= 2)
	if (not can_pay and not _birch_can_offer_kindling()) or neighbor.dried_greens_freshness > 0.0:
		_record("%s offered dried greens at Birch Camp, but %s kept the camp's supplies." % [visitor.display_name, host_name])
		return
	if can_pay:
		birch_sticks -= 1
		coastal_camp.trade_wood = true
	else:
		birch_kindling_stock -= 1
		coastal_camp.trade_kindling = true
	neighbor.receive_dried_greens(coastal_camp.trade_greens)
	food_names.pass_word(FoodNames.Camp.TIDEPOOL, FoodNames.Camp.BIRCH, dried_greens_source_index, visitor.display_name, host_name)
	food_names.pass_word(FoodNames.Camp.BIRCH, FoodNames.Camp.TIDEPOOL, RED_BERRY_SOURCE_INDEX, host_name, visitor.display_name)
	coastal_camp.trade_greens = 0.0
	var payment: String = "a dry stick" if can_pay else "a bundle of kindling"
	_record("%s reached Birch Camp with dried greens still good. %s traded %s for them." % [visitor.display_name, host_name, payment])

func _resolve_home_greens_trade(visitor: CoastalCamp.Resident, host_name: String) -> void:
	food_names.languages.record_contact(FoodNames.Camp.TIDEPOOL, FoodNames.Camp.HOME)
	var can_pay_near_camp: bool = dry_sticks >= 2 or (dry_sticks == 1 and stored_food == 0)
	var goods: String = "dried shore greens" if coastal_camp.trade_dried else "shore greens"
	var source_index: int = dried_greens_source_index if coastal_camp.trade_dried else shore_greens_source_index
	if (can_pay_near_camp or forest_sticks >= 2) and stored_food <= PANTRY_TARGET:
		for host: Resident in residents:
			if host.display_name != host_name:
				continue
			if can_pay_near_camp:
				dry_sticks -= 1
				coastal_camp.trade_wood = true
			else:
				forest_sticks -= 1
				coastal_camp.trade_forest_pickup = true
			_store_shore_greens(coastal_camp.trade_greens, source_index)
			food_names.pass_word(FoodNames.Camp.TIDEPOOL, FoodNames.Camp.HOME, source_index, visitor.display_name, host.display_name)
			food_names.pass_word(FoodNames.Camp.HOME, FoodNames.Camp.TIDEPOOL, RED_BERRY_SOURCE_INDEX, host.display_name, visitor.display_name)
			coastal_camp.trade_greens = 0.0
			var payment: String = "a dry stick" if can_pay_near_camp else "a dry stick set aside at the forest pile"
			_record("%s traded %s to %s for %s." % [visitor.display_name, goods, host.display_name, payment])
			if neighbor_contact_reported and not coastal_camp.knows_birch_route:
				coastal_camp.knows_birch_route = true
				_record("%s described the trail to Birch Camp. %s could make the longer walk with food that kept." % [host.display_name, visitor.display_name])
			if host.coastal_tide_teacher.is_empty():
				host.coastal_tide_teacher = visitor.display_name
				host.knows_coast = true
				_record("%s told %s to look for the exposed rocks on the falling tide and leave the last greens for Tidepool Camp." % [
					visitor.display_name, host.display_name,
				])
			if host.knows_food(source_index) == FoodKnowledge.UNKNOWN:
				host.food_knowledge[source_index] = FoodKnowledge.HEARD_SAFE
			break
	else:
		var reason: String = "the home camp had enough food" if stored_food > PANTRY_TARGET else "the home camp had too little dry wood to spare"
		_record("%s offered %s, but %s." % [visitor.display_name, goods, reason])

func _store_shore_greens(freshness: float, source_index: int = -1) -> void:
	var index: int = shore_greens_source_index if source_index == -1 else source_index
	var portion := StoredPortion.new(index, freshness, FoodStorage.OPEN_GROUND)
	portion.age_seconds = food_sources[index].shelf_life - freshness
	food_pile.append(portion)

func coastal_trade_status() -> String:
	if not coast_reported:
		return ""
	if coastal_camp.trade_resident >= 0:
		var visitor: CoastalCamp.Resident = coastal_camp.residents[coastal_camp.trade_resident]
		if coastal_camp.trade_forest_pickup:
			return "%s is collecting the dry wood promised at the forest pile." % visitor.display_name
		if coastal_camp.trade_returning:
			return "%s is heading back to Tidepool Camp." % visitor.display_name
		if coastal_camp.trade_to_birch:
			return "%s is taking dried greens farther inland to Birch Camp." % visitor.display_name
		if coastal_camp.trade_dried:
			return "%s is bringing dried greens inland to trade." % visitor.display_name
		return "%s is bringing shore greens inland to trade." % visitor.display_name
	if coastal_camp.completed_trades > 0:
		return "Tidepool trade · %d exchanges · %d to Birch" % [coastal_camp.completed_trades, coastal_camp.completed_birch_trades]
	return ""

func _try_start_shell_work(resident: Resident) -> bool:
	if unopened_coconuts == 0 or _shell_worker != null or resident.position.distance_to(SHELL_SITE) > 8.0:
		return false
	if resident.knows_shell_pounding:
		# Leave a turn for an available witness to practice.
		for learner: Resident in residents:
			if learner.saw_shell_pounding and not learner.knows_shell_pounding \
				and (learner.task == Task.WAITING or learner.task == Task.WATCHING) \
				and learner.position.distance_to(SHELL_SITE) <= 8.0 and (learner.hunger < MEAL_HUNGER or stored_food == 0):
				return false
	_shell_worker = resident
	unopened_coconuts -= 1
	resident.shell_work_time = 0.0
	if resident.has_pounding_stone:
		resident.task = Task.CRACKING_SHELL
	elif resident.tried_shell_by_hand or resident.saw_shell_pounding:
		resident.task = Task.FETCHING_POUNDING_STONE
	else:
		resident.task = Task.TRYING_SHELL_BY_HAND
	return true

func _finish_cracking_shell(resident: Resident) -> void:
	_shell_worker = null
	resident.shell_work_time = 0.0
	if resident.knows_shell_pounding:
		_record("%s used their pounding stone to crack another coconut." % resident.display_name)
	else:
		resident.knows_shell_pounding = true
		var practice: String = "tried what they had watched and cracked" if resident.saw_shell_pounding else "discovered that a hard stone could crack"
		_record("%s %s the coconut shell." % [resident.display_name, practice])
		for witness: Resident in residents:
			if witness == resident or witness.knows_shell_pounding or witness.saw_shell_pounding or witness.position.distance_to(SHELL_SITE) > WITNESS_RADIUS:
				continue
			witness.saw_shell_pounding = true
			_record("%s watched %s open the shell with a stone. They had yet to try it themselves." % [
				witness.display_name, resident.display_name,
			])

	resident.food_target = coconut_source_index
	if resident.knows_food(coconut_source_index) == FoodKnowledge.SAFE:
		resident.food_destination = _choose_storage_for_haul(resident)
		resident.task = Task.BRINGING_FOOD
	else:
		resident.sample_until = elapsed + SAMPLE_DELAY
		resident.task = Task.WAITING_FOR_SAMPLE
		_record("%s tasted the exposed coconut flesh to find out whether it was food." % resident.display_name)

func _working_on_ignition(resident: Resident) -> bool:
	return resident.task >= Task.TRYING_STONES and resident.task <= Task.TRYING_TO_IGNITE

func _choose_fire_investigator() -> Resident:
	if fire != Fire.COLD or times_fire_went_cold == 0:
		return null
	var best: Resident = null
	var best_priority: int = -1
	for resident: Resident in residents:
		if _working_on_ignition(resident):
			return null
		if resident.task != Task.WAITING and resident.task != Task.WATCHING:
			continue
		if not resident.noticed_cold_branch and not resident.ignition_hint:
			continue
		if resident.made_stone_spark and dry_sticks + forest_sticks + home_kindling == 0:
			continue
		if resident.hunger >= MEAL_HUNGER and stored_food > 0:
			continue
		if resident.hunger >= 0.76 and stored_food == 0 and _choose_food_source(resident, true) != -1:
			continue
		var priority: int = 0
		if resident.ignition_hint:
			priority = 6
		elif home_kindling > 0 and not resident.kindling_guide.is_empty() and not resident.knows_birch_kindling:
			priority = 5 if resident.made_stone_spark else 4
		elif not resident.knows_ignition and not resident.birch_fire_teacher.is_empty() and dry_sticks >= 2:
			priority = 4
		elif resident.knows_ignition or resident.made_stone_spark:
			priority = 3
		elif resident.saw_ignition:
			priority = 2
		elif resident.knows_tending or resident.saw_dry_tending:
			priority = 1
		if priority > best_priority:
			best_priority = priority
			best = resident
	return best

func _begin_fire_experiment(resident: Resident) -> void:
	resident.ignition_hint = false
	resident.fire_experiment_time = 0.0
	if resident.made_stone_spark:
		resident.task = Task.GATHERING_IGNITION_FUEL
	else:
		resident.task = Task.TRYING_STONES
		_record("%s went to look for something that might replace the lost spark." % resident.display_name)

func _advance_fire_experiment(resident: Resident, step: float) -> bool:
	match resident.task:
		Task.TRYING_STONES:
			if not _walk_to(resident, STONE_SITE, step):
				return true
			resident.fire_experiment_time += step
			if resident.fire_experiment_time < STONE_ATTEMPT_SECONDS:
				return true
			resident.fire_experiment_time = 0.0
			if not resident.tried_dull_stones and not resident.saw_ignition:
				resident.tried_dull_stones = true
				_record("%s tried two dull stones. They knocked together without a spark." % resident.display_name)
				return true
			resident.made_stone_spark = true
			stone_sparks += 1
			resident.task = Task.GATHERING_IGNITION_FUEL
			_record("%s tried a different pair of stones and saw a spark. They kept the pair to try at camp." % resident.display_name)
		Task.GATHERING_IGNITION_FUEL:
			if fire != Fire.COLD:
				resident.task = Task.WAITING
			elif _would_use_kindling(resident):
				if _walk_to(resident, HOME_KINDLING_STORE, step):
					home_kindling -= 1
					resident.carrying_ignition_kindling = true
					resident.task = Task.BRINGING_FIRE_MATERIALS
					if not resident.knows_birch_kindling:
						_record("%s picked up some birch kindling to see if it would catch at the cold branch." % resident.display_name)
			elif dry_sticks + forest_sticks == 0:
				_record("%s could make a spark, but found no dry fuel to take back to the branch." % resident.display_name)
				resident.task = Task.WAITING
			else:
				var in_forest: bool = dry_sticks == 0
				var source: Vector2 = FOREST_STICKS if in_forest else DRY_STICKS
				if _walk_to(resident, source, step):
					if in_forest:
						forest_sticks -= 1
					else:
						dry_sticks -= 1
					resident.task = Task.BRINGING_FIRE_MATERIALS
		Task.BRINGING_FIRE_MATERIALS:
			if _walk_to(resident, resident.watch_spot, step):
				if fire == Fire.COLD:
					resident.task = Task.TRYING_TO_IGNITE
				else:
					_put_ignition_fuel_away(resident)
		Task.TRYING_TO_IGNITE:
			if fire != Fire.COLD:
				_put_ignition_fuel_away(resident)
			else:
				resident.fire_experiment_time += step
				var attempt_seconds: float = IGNITION_ATTEMPT_SECONDS * 0.5 if resident.carrying_ignition_kindling else IGNITION_ATTEMPT_SECONDS
				if resident.fire_experiment_time >= attempt_seconds:
					_finish_ignition(resident)
		Task.RETURNING_KINDLING:
			if _walk_to(resident, HOME_KINDLING_STORE, step):
				resident.carrying_ignition_kindling = false
				home_kindling += 1
				resident.task = Task.WATCHING
		Task.COLLECTING_TRADE_KINDLING:
			if home_unpacked_kindling == 0:
				resident.task = Task.WAITING
			elif _walk_to(resident, FOOD_STORE, step):
				home_unpacked_kindling -= 1
				resident.task = Task.STORING_KINDLING
		Task.STORING_KINDLING:
			if _walk_to(resident, HOME_KINDLING_STORE, step):
				home_kindling += 1
				resident.task = Task.WATCHING
				_record("%s brought the traded kindling over to the hearth supplies." % resident.display_name)
		_:
			return false
	return true

func _would_use_kindling(resident: Resident) -> bool:
	if home_kindling == 0:
		return false
	if not resident.knows_birch_kindling and not resident.kindling_guide.is_empty():
		return true
	return dry_sticks + forest_sticks == 0 or (dry_sticks == 0 and resident.knows_birch_kindling)

func _put_ignition_fuel_away(resident: Resident) -> void:
	if resident.carrying_ignition_kindling:
		resident.task = Task.RETURNING_KINDLING
	else:
		_try_stick(resident, true)
		resident.task = Task.WATCHING

func _finish_ignition(resident: Resident) -> void:
	resident.task = Task.WATCHING
	var using_kindling: bool = resident.carrying_ignition_kindling
	resident.carrying_ignition_kindling = false
	if using_kindling:
		_light_branch("%s caught a spark in the birch kindling and brought the cold branch back to life." % resident.display_name, 4.5)
		resident.knows_birch_kindling = true
		for witness: Resident in residents:
			if witness == resident or witness.knows_birch_kindling or not witness.kindling_guide.is_empty():
				continue
			if witness.position.distance_to(BRANCH) <= WITNESS_RADIUS:
				witness.kindling_guide = resident.display_name
				_record("%s watched %s get the birch kindling to catch. They could try it with another bundle." % [witness.display_name, resident.display_name])
	if resident.knows_ignition:
		if not using_kindling:
			_light_branch("%s started another fire from a cold branch using a spark." % resident.display_name, 6.5)
		return
	resident.knows_ignition = true
	if not using_kindling:
		_light_branch("%s got dry fuel to catch from a spark. They started a fire without a flame or live embers." % resident.display_name, 6.5)
	if not resident.birch_fire_teacher.is_empty():
		_record("%s put %s's lesson from Birch Camp to use and learned to start a fire." % [resident.display_name, resident.birch_fire_teacher])
	for witness: Resident in residents:
		if witness == resident or witness.knows_ignition or witness.saw_ignition or witness.position.distance_to(BRANCH) > WITNESS_RADIUS:
			continue
		witness.saw_ignition = true
		_record("%s saw %s start a fire from a spark. They had yet to do it themselves." % [witness.display_name, resident.display_name])

func _regrow_supplies(step: float) -> void:
	if dry_sticks < NEAR_DRY_CAPACITY:
		_near_stick_time += step
		if _near_stick_time >= 24.0:
			dry_sticks += 1
			_near_stick_time -= 24.0
	if forest_sticks < FOREST_DRY_CAPACITY:
		_forest_stick_time += step
		if _forest_stick_time >= 14.0:
			forest_sticks += 1
			_forest_stick_time -= 14.0
	for source: FoodSource in food_sources:
		if source.portions >= source.capacity:
			continue
		source.regrow_time += step
		if source.regrow_time >= 18.0:
			source.portions += 1
			source.regrow_time -= 18.0

func _age_food_pile(step: float) -> void:
	damp_ground_seconds = DAMP_GROUND_SECONDS if raining else maxf(0.0, damp_ground_seconds - step)
	var damp: bool = damp_ground_seconds > 0.0
	for portion: StoredPortion in food_pile:
		if portion.freshness_left <= 0.0:
			continue
		var exposed: bool = damp and portion.storage == FoodStorage.OPEN_GROUND
		portion.age_seconds += step
		if exposed:
			portion.damp_exposure += step
		var rate: float = DAMP_SPOILAGE_RATE if exposed else 1.0
		if portion.storage == FoodStorage.OVERHANG:
			rate = OVERHANG_SPOILAGE_RATE
		portion.freshness_left = maxf(0.0, portion.freshness_left - step * rate)
		if portion.freshness_left == 0.0:
			food_lost_to_spoilage += 1

func _discard_spoiled_food(resident: Resident, storage: FoodStorage) -> void:
	var names := PackedStringArray()
	var discarded: int = 0
	var damp: bool = false
	for index: int in range(food_pile.size() - 1, -1, -1):
		var portion: StoredPortion = food_pile[index]
		if portion.storage != storage or portion.freshness_left > 0.0:
			continue
		var label: String = food_reference(portion.source_index)
		if not names.has(label):
			names.append(label)
		damp = damp or portion.damp_exposure > 0.0
		_note_seen_spoilage(portion)
		if _storage_trial != null and _storage_trial.portion == portion:
			if storage == FoodStorage.OPEN_GROUND:
				_record("The food for the trial spoiled before anyone took it under cover.")
			else:
				_record("The food under the overhang spoiled before anyone checked the comparison.")
			_end_storage_trial()
		discarded += 1
		food_pile.remove_at(index)
	if discarded == 0:
		return
	var detail: String = " Some had been sitting on damp ground after the rain." if damp else ""
	var place: String = "the overhang" if storage == FoodStorage.OVERHANG else "the open camp pile"
	_record("%s cleared spoiled food from %s (%d portions of %s).%s" % [
		resident.display_name, place, discarded, ", ".join(names), detail,
	])

func _note_seen_spoilage(portion: StoredPortion) -> void:
	for observer: Resident in residents:
		if observer.task == Task.RECOVERING or observer.position.distance_to(storage_position(portion.storage)) > PILE_NOTICE_RADIUS:
			continue
		observer.noticed_spoiled_food = true
		if portion.damp_exposure > 0.0:
			observer.noticed_damp_spoilage = true
		if portion.storage == FoodStorage.OPEN_GROUND:
			var previous_age: float = observer.open_spoilage_ages.get(portion.source_index, INF)
			observer.open_spoilage_ages[portion.source_index] = minf(previous_age, portion.age_seconds)

func _overhang_has_room(resident: Resident) -> bool:
	var occupied: int = usable_food_at(FoodStorage.OVERHANG)
	for other: Resident in residents:
		if other != resident and other.task in [Task.BRINGING_FOOD, Task.COLLECTING_STORAGE_SAMPLE, Task.MOVING_FOOD_UNDER_COVER] and other.food_destination == FoodStorage.OVERHANG:
			occupied += 1
	return occupied < OVERHANG_CAPACITY

func _prior_spoilage_age(resident: Resident, index: int) -> float:
	var age: float = resident.open_spoilage_ages.get(index, INF)
	var food: FoodSource = food_sources[index]
	for index_seen: int in resident.open_spoilage_ages:
		var seen: FoodSource = food_sources[index_seen]
		if food.looks_similar_to(seen) and food.leaf_shape == seen.leaf_shape:
			age = minf(age, resident.open_spoilage_ages[index_seen])
	return age

func _storage_comparison_age(resident: Resident, index: int) -> float:
	var age: float = _prior_spoilage_age(resident, index)
	var current: Resident = resident
	for _step in range(residents.size()):
		if not current.saw_dry_storage_lesson or current.storage_teacher < 0:
			break
		current = residents[current.storage_teacher]
		age = minf(age, _prior_spoilage_age(current, index))
	return age

func _try_show_dry_storage(guide: Resident) -> bool:
	if not guide.knows_dry_storage or guide.position.distance_to(OVERHANG_STORE) > PILE_NOTICE_RADIUS:
		return false
	if usable_food_at(FoodStorage.OVERHANG) == 0:
		return false
	for learner: Resident in residents:
		if learner == guide or learner.knows_dry_storage or learner.saw_dry_storage_lesson or learner.hunger >= MEAL_HUNGER:
			continue
		if learner.task not in [Task.WAITING, Task.WATCHING] or learner.position.distance_to(OVERHANG_STORE) > 12.0:
			continue
		guide.task = Task.SHOWING_DRY_STORAGE
		learner.task = Task.JOINING_STORAGE_LESSON
		learner.storage_teacher = residents.find(guide)
		learner.storage_lesson_until = elapsed + 20.0
		learner.storage_lesson_progress = 0.0
		learner.storage_lesson_at_cover = false
		_record("%s asked %s to meet at the open food pile and walk with them to the overhang." % [guide.display_name, learner.display_name])
		return true
	return false

func _storage_lesson_location(learner: Resident) -> Vector2:
	return OVERHANG_STORE if learner.storage_lesson_at_cover else FOOD_STORE

func _advance_storage_guide(guide: Resident, step: float) -> void:
	if active_visit != null and active_visit.storage_guide >= 0 and residents[active_visit.storage_guide] == guide:
		var site: Vector2 = OVERHANG_STORE if active_visit.storage_at_cover else FOOD_STORE
		_walk_to(guide, site, step)
		return
	for learner: Resident in residents:
		if learner.task == Task.JOINING_STORAGE_LESSON and learner.storage_teacher >= 0 and residents[learner.storage_teacher] == guide:
			_walk_to(guide, _storage_lesson_location(learner), step)
			return
	guide.task = Task.WAITING

func _advance_storage_lesson(learner: Resident, step: float) -> void:
	var guide: Resident = residents[learner.storage_teacher]
	if elapsed >= learner.storage_lesson_until or guide.task != Task.SHOWING_DRY_STORAGE:
		learner.task = Task.WAITING
		learner.storage_teacher = -1
		if guide.task == Task.SHOWING_DRY_STORAGE:
			guide.task = Task.WAITING
		return
	var site: Vector2 = _storage_lesson_location(learner)
	if not _walk_to(learner, site + Vector2(-0.85, 0.65), step) or guide.position.distance_to(site) > 0.6:
		return
	# Give both villagers time to stop and talk at each pile.
	learner.storage_lesson_progress += step
	if learner.storage_lesson_progress < 1.5:
		return
	if not learner.storage_lesson_at_cover:
		_record("%s and %s stopped at the open pile. %s showed where rain could reach the food and described what had spoiled there." % [
			guide.display_name, learner.display_name, guide.display_name,
		])
		learner.storage_lesson_at_cover = true
		learner.storage_lesson_progress = 0.0
		return
	learner.next_storage_trial = elapsed + 5.0
	learner.saw_dry_storage_lesson = true
	learner.task = Task.WAITING
	guide.task = Task.WAITING
	_record("%s and %s talked under the overhang. %s pointed out the dry spot and described how their food lasted longer there. %s could try it with their own food." % [
		guide.display_name, learner.display_name, guide.display_name, learner.display_name,
	])

func _willing_to_try_storage(resident: Resident) -> bool:
	if not resident.saw_dry_storage_lesson:
		return true
	if _route_choices.randf() < (0.82 if damp_ground_seconds > 0.0 else 0.66):
		return true
	resident.next_storage_trial = elapsed + 12.0
	return false

func _choose_storage_for_haul(resident: Resident) -> FoodStorage:
	if not _overhang_has_room(resident):
		return FoodStorage.OPEN_GROUND
	if resident.knows_dry_storage:
		var extra_walk: float = resident.position.distance_to(OVERHANG_STORE) - resident.position.distance_to(FOOD_STORE)
		var chance: float = (0.94 if damp_ground_seconds > 0.0 else 0.80) - maxf(extra_walk, 0.0) * 0.035
		return FoodStorage.OVERHANG if _route_choices.randf() < clampf(chance, 0.35, 0.96) else FoodStorage.OPEN_GROUND
	var prior_age: float = _storage_comparison_age(resident, resident.food_target)
	if _storage_trial != null or elapsed < resident.next_storage_trial or not is_finite(prior_age):
		return FoodStorage.OPEN_GROUND
	if not _willing_to_try_storage(resident):
		return FoodStorage.OPEN_GROUND

	_storage_trial = StorageTrial.new(resident, prior_age)
	_record("%s took %s under cover to make their own comparison." % [
		resident.display_name, food_reference(resident.food_target),
	])
	return FoodStorage.OVERHANG

func _try_move_food_for_storage_trial(resident: Resident) -> bool:
	if _storage_trial != null or resident.knows_dry_storage or elapsed < resident.next_storage_trial:
		return false
	if resident.open_spoilage_ages.is_empty() and not resident.saw_dry_storage_lesson:
		return false
	if resident.position.distance_to(FOOD_STORE) > 9.0 or not _overhang_has_room(resident):
		return false
	for portion: StoredPortion in food_pile:
		if portion.storage != FoodStorage.OPEN_GROUND or portion.freshness_left <= GOING_SOFT_SECONDS:
			continue
		var prior_age: float = _storage_comparison_age(resident, portion.source_index)
		if not is_finite(prior_age) or portion.age_seconds >= prior_age:
			continue
		if not _willing_to_try_storage(resident):
			return false
		_storage_trial = StorageTrial.new(resident, prior_age)
		_storage_trial.portion = portion
		resident.food_destination = FoodStorage.OVERHANG
		resident.task = Task.COLLECTING_STORAGE_SAMPLE
		_record("%s decided to move %s from the open pile to see whether it would keep better under the rock overhang." % [
			resident.display_name, food_reference(portion.source_index),
		])
		return true
	return false

func _observe_storage_trial(resident: Resident) -> void:
	if _storage_trial == null or _storage_trial.observer != resident or _storage_trial.portion == null:
		return
	var portion: StoredPortion = _storage_trial.portion
	if portion.storage != FoodStorage.OVERHANG or portion.freshness_left <= 0.0 or portion.age_seconds < _storage_trial.comparison_age:
		return
	resident.knows_dry_storage = true
	_record("%s checked %s under the overhang. It lasted longer than the batch left in the open. They started using the dry spot for later hauls." % [
		resident.display_name, food_reference(portion.source_index),
	])
	_end_storage_trial()

func _end_storage_trial() -> void:
	_storage_trial.observer.next_storage_trial = elapsed + 12.0
	_storage_trial = null

func _take_stored_meal(storage: FoodStorage, resident: Resident) -> bool:
	var trial_index: int = -1
	for index: int in range(food_pile.size()):
		var portion: StoredPortion = food_pile[index]
		if portion.storage != storage or portion.freshness_left <= 0.0:
			continue
		if _storage_trial != null and _storage_trial.portion == portion:
			trial_index = index
			continue
		if portion.source_index in [shore_greens_source_index, dried_greens_source_index, ridge_root_source_index] and resident.knows_food(portion.source_index) < FoodKnowledge.SAFE:
			resident.food_knowledge[portion.source_index] = FoodKnowledge.SAFE
			resident.sampled_food.append(portion.source_index)
			_record("%s ate %s and found they could make a meal." % [resident.display_name, food_reference(portion.source_index)])
		food_pile.remove_at(index)
		_name_discovery(FoodNames.Camp.HOME, portion.source_index, resident.display_name)
		return true
	if trial_index != -1 and stored_food == 1:
		_record("%s needed the last meal. The food under the overhang was eaten before the comparison was finished." % resident.display_name)
		food_pile.remove_at(trial_index)
		_end_storage_trial()
		return true
	return false

func _advance_food_task(resident: Resident, step: float) -> bool:
	match resident.task:
		Task.PREPARING_BIRCH_TUBER:
			_advance_home_tuber(resident, step)
			return true
		Task.GATHERING_HOME_ROOT, Task.PREPARING_HOME_ROOT:
			_advance_home_root(resident, step)
			return true
		Task.TRYING_RIDGE_ROOT:
			if ridge.home_root_left <= 0.0:
				resident.task = Task.WAITING
			elif _walk_to(resident, FOOD_STORE, step):
				resident.ridge_cutting_seconds += step
				if resident.ridge_cutting_seconds >= 2.0:
					var freshness: float = minf(ridge.home_root_left, food_sources[ridge_root_source_index].shelf_life)
					ridge.home_root_left = 0.0
					if not resident.knows_ridge_cutting:
						resident.knows_ridge_cutting = true
						_record("%s opened the root with the flake at home. %s's demonstration had helped them learn how to cut the tough skin." % [resident.display_name, resident.ridge_cutting_teacher])
					food_pile.append(StoredPortion.new(ridge_root_source_index, freshness, FoodStorage.OPEN_GROUND))
					resident.task = Task.WAITING
			return true
		Task.RECOVERING:
			if elapsed >= resident.sick_until:
				resident.task = Task.WAITING
				_record("%s was well enough to work again." % resident.display_name)
				return false
			_walk_to(resident, FOOD_STORE + resident.watch_spot - BRANCH, step, WALK_SPEED * 0.45)
		Task.WAITING_FOR_SAMPLE:
			_walk_to(resident, FOOD_STORE + resident.watch_spot - BRANCH, step)
			if elapsed >= resident.sample_until:
				_finish_food_sample(resident)
		Task.FETCHING_FOOD:
			var source: FoodSource = food_sources[resident.food_target]
			var knowledge: int = resident.knows_food(resident.food_target)
			if source.portions == 0 or knowledge >= FoodKnowledge.WARNED:
				resident.task = Task.WAITING
				if _lesson != null and _lesson.guide == resident:
					_end_field_lesson()
			elif _walk_to(resident, source.position, step):
				if _ready_to_collect_after_lesson(resident):
					_collect_or_sample(resident, source)
		Task.BRINGING_FOOD:
			if _walk_to(resident, storage_position(resident.food_destination), step):
				var source: FoodSource = food_sources[resident.food_target]
				var portion := StoredPortion.new(resident.food_target, source.shelf_life, resident.food_destination)
				food_pile.append(portion)
				if _storage_trial != null and _storage_trial.observer == resident and _storage_trial.portion == null:
					_storage_trial.portion = portion
					_record("%s left %s under the overhang to see if it would keep longer." % [resident.display_name, food_reference(resident.food_target)])
				resident.task = Task.WAITING
		Task.EATING:
			if usable_food_at(resident.food_destination) == 0:
				resident.task = Task.WAITING
			elif _walk_to(resident, storage_position(resident.food_destination), step):
				if _take_stored_meal(resident.food_destination, resident):
					resident.hunger = maxf(0.0, resident.hunger - MEAL_VALUE)
				resident.task = Task.WAITING
		Task.CHECKING_OVERHANG:
			if _storage_trial == null or _storage_trial.observer != resident:
				resident.task = Task.WAITING
			elif _walk_to(resident, OVERHANG_STORE, step):
				_observe_storage_trial(resident)
				_discard_spoiled_food(resident, FoodStorage.OVERHANG)
				resident.task = Task.WAITING
		Task.COLLECTING_STORAGE_SAMPLE:
			if _storage_trial == null or _storage_trial.observer != resident or _storage_trial.portion == null:
				resident.task = Task.WAITING
			elif _walk_to(resident, FOOD_STORE, step):
				if _storage_trial.portion.freshness_left <= 0.0:
					_discard_spoiled_food(resident, FoodStorage.OPEN_GROUND)
					resident.task = Task.WAITING
				else:
					_storage_trial.portion.storage = FoodStorage.IN_TRANSIT
					resident.task = Task.MOVING_FOOD_UNDER_COVER
		Task.MOVING_FOOD_UNDER_COVER:
			if _storage_trial == null or _storage_trial.observer != resident or _storage_trial.portion == null:
				resident.task = Task.WAITING
			elif _walk_to(resident, OVERHANG_STORE, step):
				_storage_trial.portion.storage = FoodStorage.OVERHANG
				_record("%s set the food down under the overhang." % resident.display_name)
				resident.task = Task.WAITING
		Task.SHOWING_DRY_STORAGE:
			_advance_storage_guide(resident, step)
		Task.JOINING_STORAGE_LESSON:
			_advance_storage_lesson(resident, step)
		Task.FOLLOWING_FORAGER:
			if _lesson != null:
				var destination: Vector2 = food_sources[_lesson.source_index].position + Vector2(-0.85, 0.75)
				_walk_to(resident, destination, step)
		Task.RETURNING_FROM_LESSON:
			if _walk_to(resident, FOOD_STORE + resident.watch_spot - BRANCH, step):
				resident.practice_after = elapsed + 5.0
				resident.task = Task.WAITING
		_:
			return false
	return true

func _invite_to_field_lesson(guide: Resident, index: int) -> void:
	var source: FoodSource = food_sources[index]
	if _lesson != null or source.leaf_shape == LeafShape.NONE or guide.knows_food(index) != FoodKnowledge.SAFE:
		return
	if guide.position.distance_to(FOOD_STORE) > 9.0:
		return

	for learner: Resident in residents:
		if learner == guide or learner.hunger >= MEAL_HUNGER or learner.position.distance_to(guide.position) > 5.0:
			continue
		if learner.task != Task.WAITING and learner.task != Task.WATCHING:
			continue
		if _has_seen_leaf_shape(learner, source):
			continue
		var travel_seconds: float = learner.position.distance_to(source.position) / WALK_SPEED
		_lesson = ForagingLesson.new(guide, learner, index, elapsed + travel_seconds + 8.0)
		learner.task = Task.FOLLOWING_FORAGER
		_record("%s invited %s to come see what they look for when gathering %s." % [
			guide.display_name, learner.display_name, food_reference(index),
		])
		return

func _has_seen_leaf_shape(resident: Resident, source: FoodSource) -> bool:
	for index: int in resident.sampled_food:
		var sample: FoodSource = food_sources[index]
		if source.looks_similar_to(sample) and source.leaf_shape == sample.leaf_shape:
			return true
	for index: int in resident.field_lessons:
		var sample: FoodSource = food_sources[index]
		if source.looks_similar_to(sample) and source.leaf_shape == sample.leaf_shape:
			return true
	return false

func _ready_to_collect_after_lesson(guide: Resident) -> bool:
	if _lesson == null or _lesson.guide != guide:
		return true
	var source: FoodSource = food_sources[_lesson.source_index]
	var learner: Resident = _lesson.learner
	if learner.position.distance_to(source.position) > 1.9:
		return false

	learner.field_lessons[_lesson.source_index] = guide.display_name
	_record("%s showed %s the %s on %s. %s had yet to identify them alone." % [
		guide.display_name, learner.display_name, source.leaf_description(),
		food_reference(_lesson.source_index), learner.display_name,
	])
	_end_field_lesson()
	return true

func _end_field_lesson() -> void:
	_lesson.learner.task = Task.RETURNING_FROM_LESSON
	_lesson = null

func _collect_or_sample(resident: Resident, source: FoodSource) -> void:
	var index: int = resident.food_target
	_inspect_food(resident, index)
	var knowledge: int = resident.knows_food(index)
	if knowledge >= FoodKnowledge.WARNED or (knowledge < FoodKnowledge.SAFE and resident.unfamiliar_leaves.has(index) and resident.hunger < RISKY_SAMPLE_HUNGER):
		resident.task = Task.WAITING
		# They can try another patch soon after deciding against this one.
		resident.next_food_experiment = minf(resident.next_food_experiment, elapsed + 3.0)
		return

	source.portions -= 1
	if knowledge == FoodKnowledge.SAFE:
		resident.food_destination = _choose_storage_for_haul(resident)
		resident.task = Task.BRINGING_FOOD
		return

	resident.task = Task.WAITING_FOR_SAMPLE
	resident.sample_until = elapsed + SAMPLE_DELAY
	var tip: int = _find_similar_food_tip(resident, index)
	if knowledge == FoodKnowledge.UNKNOWN and not resident.unfamiliar_leaves.has(index) and tip != -1:
		_record("%s thought %s looked like the berries from the story about %s, and took a taste." % [
			resident.display_name, food_reference(index), food_reference(tip),
		])
	else:
		_record("%s tasted %s to find out whether it was food." % [resident.display_name, food_reference(index)])

func _inspect_food(resident: Resident, index: int) -> void:
	var knowledge: int = resident.knows_food(index)
	if knowledge >= FoodKnowledge.SAFE:
		return
	var source: FoodSource = food_sources[index]
	var found_different_leaves: bool = false
	for sample_index: int in resident.sampled_food:
		var sample: FoodSource = food_sources[sample_index]
		if not source.looks_similar_to(sample):
			continue
		if source.leaf_shape != sample.leaf_shape:
			found_different_leaves = true
			continue
		if resident.knows_food(sample_index) == FoodKnowledge.SAFE:
			resident.food_knowledge[index] = FoodKnowledge.SAFE
			_record("%s recognized %s by their %s. They remembered eating the same berries at another patch." % [
				resident.display_name, food_reference(index), source.leaf_description(),
			])
		else:
			resident.food_knowledge[index] = FoodKnowledge.WARNED
			_record("%s recognized the %s on %s and avoided berries like the ones that made them ill." % [
				resident.display_name, source.leaf_description(), food_reference(index),
			])
		return
	for lesson_index: int in resident.field_lessons:
		var shown: FoodSource = food_sources[lesson_index]
		if not source.looks_similar_to(shown):
			continue
		if source.leaf_shape != shown.leaf_shape:
			found_different_leaves = true
			continue
		resident.food_knowledge[index] = FoodKnowledge.SAFE
		if not resident.practiced_lessons.has(lesson_index):
			resident.practiced_lessons.append(lesson_index)
		_record("%s identified %s on their own by the %s that %s showed them." % [
			resident.display_name, food_reference(index), source.leaf_description(), resident.field_lessons[lesson_index],
		])
		return
	if found_different_leaves and not resident.unfamiliar_leaves.has(index):
		resident.unfamiliar_leaves.append(index)
		_record("%s noticed %s had %s, unlike the berries they already knew." % [
			resident.display_name, food_reference(index), source.leaf_description(),
		])

func _find_similar_food_tip(resident: Resident, target: int) -> int:
	for index: int in resident.food_knowledge:
		if index != target and resident.knows_food(index) == FoodKnowledge.HEARD_SAFE and food_sources[target].looks_similar_to(food_sources[index]):
			return index
	return -1

func _finish_food_sample(resident: Resident) -> void:
	var source: FoodSource = food_sources[resident.food_target]
	resident.sampled_food.append(resident.food_target)
	if source.causes_illness:
		resident.food_knowledge[resident.food_target] = FoodKnowledge.GOT_SICK
		resident.sick_until = elapsed + SICK_SECONDS
		resident.task = Task.RECOVERING
		_record("%s fell ill after eating %s and had to stop working." % [resident.display_name, food_reference(resident.food_target)])
	else:
		resident.food_knowledge[resident.food_target] = FoodKnowledge.SAFE
		resident.hunger = maxf(0.0, resident.hunger - MEAL_VALUE)
		resident.task = Task.WAITING
		if source.hard_shell:
			_record("%s ate the flesh from %s and felt better. The hard shell had been hiding a meal." % [resident.display_name, food_reference(resident.food_target)])
		else:
			_record("%s ate %s and felt better. They can gather it again." % [resident.display_name, food_reference(resident.food_target)])
	_name_discovery(FoodNames.Camp.HOME, resident.food_target, resident.display_name)

func _advance_home_root(resident: Resident, step: float) -> void:
	if resident.task == Task.GATHERING_HOME_ROOT:
		if elapsed < next_home_root:
			resident.task = Task.WAITING
		elif _walk_to(resident, HOME_ROOT_PATCH, step):
			next_home_root = elapsed + HOME_ROOT_REGROW_SECONDS
			resident.home_root_fresh_until = elapsed + RidgeSettlement.ROOT_FRESH_SECONDS
			resident.ridge_cutting_seconds = 0.0
			resident.task = Task.PREPARING_HOME_ROOT
			if not resident.home_scraper_teacher.is_empty() and not resident.knows_home_scraper:
				_record("%s found the same tough roots near home and picked a stick and fibers to try %s's scraper idea." % [resident.display_name, resident.home_scraper_teacher])
		return
	var freshness: float = resident.home_root_fresh_until - elapsed
	if freshness <= 0.0:
		resident.home_root_fresh_until = 0.0
		resident.task = Task.WAITING
		return
	if not _walk_to(resident, FOOD_STORE, step):
		return
	resident.ridge_cutting_seconds += step
	var testing_scraper: bool = not resident.home_scraper_teacher.is_empty() and not resident.knows_home_scraper
	var work_seconds: float = 4.75 if testing_scraper else (0.75 if resident.knows_home_scraper else 2.0)
	if resident.ridge_cutting_seconds < work_seconds:
		return
	if testing_scraper:
		resident.knows_home_scraper = true
		_record("%s made their own scraper and peeled a root gathered near home. They kept the tool for the next harvest." % resident.display_name)
		food_names.discover(FoodNames.Camp.HOME, Topic.HANDLED_SCRAPER, resident.display_name)
	food_pile.append(StoredPortion.new(ridge_root_source_index, minf(freshness, food_sources[ridge_root_source_index].shelf_life), FoodStorage.OPEN_GROUND))
	resident.home_root_fresh_until = 0.0
	resident.task = Task.WAITING

func _advance_home_tuber(resident: Resident, step: float) -> void:
	if home_birch_tuber_left <= 0.0:
		resident.task = Task.WAITING
		return
	if not _walk_to(resident, FOOD_STORE, step):
		return
	resident.ridge_cutting_seconds += step
	if resident.ridge_cutting_seconds < (0.75 if resident.knows_home_scraper else 1.5):
		return
	home_birch_tuber_left = 0.0
	resident.hunger = maxf(0.0, resident.hunger - MEAL_VALUE)
	resident.task = Task.WAITING
	if not resident.knows_birch_tuber_preparation:
		resident.knows_birch_tuber_preparation = true
		food_names.discover(FoodNames.Camp.HOME, Topic.WOODLAND_TUBER, resident.display_name)
		_record("%s peeled and ate the tuber from Birch. They now knew how to prepare the traded food." % resident.display_name)
	else:
		_record("%s peeled the whole tuber from Birch just before eating." % resident.display_name)

func _start_food_task(resident: Resident) -> bool:
	if home_birch_tuber_left > resident.position.distance_to(FOOD_STORE) / WALK_SPEED + 1.5 and stored_food <= 1 and resident.hunger >= 0.33:
		if not resident.birch_tuber_teacher.is_empty() or resident.knows_home_scraper:
			resident.ridge_cutting_seconds = 0.0
			resident.task = Task.PREPARING_BIRCH_TUBER
			return true
	if resident.hunger >= MEAL_HUNGER and stored_food > 0:
		resident.food_destination = FoodStorage.OPEN_GROUND if usable_food_at(FoodStorage.OPEN_GROUND) > 0 else FoodStorage.OVERHANG
		resident.task = Task.EATING
		return true
	if ridge.home_root_left > 0.0 and (not resident.ridge_cutting_teacher.is_empty() or resident.knows_ridge_cutting):
		resident.ridge_cutting_seconds = 0.0
		resident.task = Task.TRYING_RIDGE_ROOT
		return true
	var wants_root: bool = stored_food <= int(not resident.home_scraper_teacher.is_empty())
	if resident.knows_ridge_cutting and elapsed >= next_home_root and wants_root:
		resident.task = Task.GATHERING_HOME_ROOT
		return true
	if home_unpacked_kindling > 0 and resident.hunger < MEAL_HUNGER and resident.position.distance_to(FOOD_STORE) <= 8.0:
		resident.task = Task.COLLECTING_TRADE_KINDLING
		return true
	if _try_guided_scout(resident):
		return true
	if _try_start_shell_work(resident):
		return true
	if _try_show_dry_storage(resident):
		return true
	if _storage_trial != null and _storage_trial.observer == resident and _storage_trial.portion != null:
		var portion: StoredPortion = _storage_trial.portion
		if portion.storage == FoodStorage.OVERHANG and (portion.age_seconds >= _storage_trial.comparison_age or portion.freshness_left <= 0.0):
			resident.task = Task.CHECKING_OVERHANG
			return true
	if _try_move_food_for_storage_trial(resident):
		return true
	if elapsed >= resident.practice_after and not resident.field_lessons.is_empty() and (stored_food > 0 or resident.hunger >= MEAL_HUNGER):
		var practice_patch: int = _choose_practice_patch(resident)
		if practice_patch != -1:
			resident.food_target = practice_patch
			resident.task = Task.FETCHING_FOOD
			resident.practice_after = elapsed + 13.0
			_record("%s set out alone to compare berries with what they were shown." % resident.display_name)
			return true
	if stored_food > 0 and resident.hunger >= 0.27 and elapsed >= resident.next_food_experiment:
		var unfamiliar: int = _choose_food_source(resident, true, true)
		if unfamiliar != -1:
			resident.food_target = unfamiliar
			resident.task = Task.FETCHING_FOOD
			resident.next_food_experiment = elapsed + 28.0
			_record("%s went looking for unfamiliar food while camp still had a meal in reserve." % resident.display_name)
			return true
	if _try_start_scouting(resident):
		return true
	if stored_food >= PANTRY_TARGET:
		return false
	var target: int = _choose_food_source(resident, resident.hunger >= MEAL_HUNGER and stored_food == 0)
	if target == -1:
		return false
	resident.food_target = target
	resident.task = Task.FETCHING_FOOD
	_invite_to_field_lesson(resident, target)
	return true

func _choose_practice_patch(resident: Resident) -> int:
	var best: int = -1
	var best_cost: float = INF
	for lesson_index: int in resident.field_lessons:
		if resident.practiced_lessons.has(lesson_index):
			continue
		var shown: FoodSource = food_sources[lesson_index]
		for index: int in range(food_sources.size()):
			var source: FoodSource = food_sources[index]
			if source.portions == 0 or resident.knows_food(index) >= FoodKnowledge.SAFE:
				continue
			if not source.looks_similar_to(shown) or resident.unfamiliar_leaves.has(index):
				continue
			# Look at another site if practical. Leaf shape is only checked on arrival.
			var cost: float = resident.position.distance_to(source.position) + (10.0 if index == lesson_index else 0.0)
			if cost < best_cost:
				best = index
				best_cost = cost
	return best

func _choose_food_source(resident: Resident, willing_to_sample: bool, unfamiliar_only: bool = false) -> int:
	var best: int = -1
	var best_cost: float = INF
	for index: int in range(food_sources.size()):
		var source: FoodSource = food_sources[index]
		var knowledge: int = resident.knows_food(index)
		if source.hard_shell or source.portions == 0 or knowledge >= FoodKnowledge.WARNED:
			continue
		if unfamiliar_only and knowledge == FoodKnowledge.SAFE:
			continue
		if knowledge != FoodKnowledge.SAFE and resident.unfamiliar_leaves.has(index) and resident.hunger < RISKY_SAMPLE_HUNGER:
			continue
		if knowledge != FoodKnowledge.SAFE and (not willing_to_sample or _someone_is_sampling(index, resident)):
			continue
		var cost: float = resident.position.distance_to(source.position)
		if knowledge == FoodKnowledge.SAFE:
			cost -= 10.0
		elif knowledge == FoodKnowledge.HEARD_SAFE:
			cost -= 4.0
		elif _find_similar_food_tip(resident, index) != -1:
			cost -= 2.0
		if cost < best_cost:
			best_cost = cost
			best = index
	return best

func _someone_is_sampling(index: int, except: Resident) -> bool:
	for other: Resident in residents:
		if other != except and other.food_target == index and other.knows_food(index) != FoodKnowledge.SAFE:
			if other.task == Task.FETCHING_FOOD or other.task == Task.WAITING_FOR_SAMPLE:
				return true
	return false

func _share_food_knowledge() -> void:
	for speaker: Resident in residents:
		# Share firsthand experience only when people meet in the clearing.
		if speaker.task in [Task.RECOVERING, Task.RIDGE_SETTLER] or speaker.position.distance_to(FOOD_STORE) > 6.0:
			continue
		for listener: Resident in residents:
			if speaker == listener or listener.task == Task.RIDGE_SETTLER or listener.position.distance_to(speaker.position) > WITNESS_RADIUS:
				continue
			for index: int in speaker.food_knowledge:
				var knowledge: int = speaker.knows_food(index)
				var known_by_listener: int = listener.knows_food(index)
				var name: String = food_reference(index)
				if knowledge == FoodKnowledge.GOT_SICK and known_by_listener < FoodKnowledge.SAFE:
					listener.food_knowledge[index] = FoodKnowledge.WARNED
					_record("%s warned %s about getting sick after eating %s." % [speaker.display_name, listener.display_name, name])
				elif knowledge == FoodKnowledge.SAFE and speaker.sampled_food.has(index) and known_by_listener == FoodKnowledge.UNKNOWN:
					listener.food_knowledge[index] = FoodKnowledge.HEARD_SAFE
					_record("%s told %s about eating %s without getting sick." % [speaker.display_name, listener.display_name, name])

func _walk_to(resident: Resident, destination: Vector2, step: float, speed: float = WALK_SPEED) -> bool:
	resident.position = resident.position.move_toward(destination, speed * step)
	return resident.position.is_equal_approx(destination)

func _choose_tender() -> Resident:
	var available_dry: int = dry_sticks + forest_sticks
	if fire == Fire.COLD or fuel > TENDING_THRESHOLD or (available_dry == 0 and damp_sticks == 0):
		return null
	var best: Resident = null
	var best_priority: int = -1
	for resident: Resident in residents:
		if resident.task >= Task.FETCHING_DRY and resident.task <= Task.BRINGING_DAMP:
			return null # One villager supplies the flame at a time.
		if resident.task >= Task.FETCHING_FOOD or (resident.hunger >= MEAL_HUNGER and stored_food > 0):
			continue
		if resident.hunger >= 0.75 and stored_food == 0 and _choose_food_source(resident, true) != -1:
			continue
		if not resident.noticed_fire or (available_dry == 0 and resident.tried_damp):
			continue
		var priority: int = -1
		if resident.whisper_pending:
			priority = 4
		elif resident.saw_dry_tending and not resident.knows_tending:
			priority = 3
		elif resident.tried_damp and not resident.knows_tending:
			priority = 2
		elif resident.knows_tending:
			priority = 1
		elif resident.watch_seconds >= resident.curiosity_delay:
			priority = 0
		if priority > best_priority:
			best = resident
			best_priority = priority
	return best

func _try_stick(resident: Resident, dry: bool) -> void:
	resident.whisper_pending = false
	if not dry:
		resident.tried_damp = true
		if fire == Fire.BURNING:
			fuel = minf(MAX_FUEL, fuel + 0.75)
			_record("%s tried a damp stick. It hissed and did little to keep the flame going." % resident.display_name)
		else:
			_record("%s tried a damp stick, but it did not bring back the flame." % resident.display_name)
		return
	if fire == Fire.COLD:
		_record("%s brought a dry stick back to a cold branch. It did not catch without a spark." % resident.display_name)
		return
	if fire == Fire.EMBERS:
		fire = Fire.BURNING
		if not resident.knows_ember_recovery:
			resident.knows_ember_recovery = true
			_record("%s brought a flame back from live embers." % resident.display_name)
	fuel = minf(MAX_FUEL, fuel + 8.0)
	if not resident.knows_tending:
		resident.knows_tending = true
		var attempt: String = " tried what they had seen and kept the fire going." if resident.saw_dry_tending else " kept the fire going with a dry stick."
		_record(resident.display_name + attempt)
	for witness: Resident in residents:
		if witness != resident and not witness.saw_dry_tending and not witness.knows_tending and witness.position.distance_to(BRANCH) <= WITNESS_RADIUS:
			witness.saw_dry_tending = true
			_record("%s watched %s feed the flame." % [witness.display_name, resident.display_name])

func _update_fire(step: float) -> void:
	if fire == Fire.BURNING:
		fuel = maxf(0.0, fuel - step * (2.4 if raining else 1.0))
		if fuel <= 0.0:
			fire = Fire.EMBERS
			ember_seconds = 6.0
			_record("The flame dwindled to embers.")
	elif fire == Fire.EMBERS:
		ember_seconds = maxf(0.0, ember_seconds - step * (1.5 if raining else 1.0))
		if ember_seconds <= 0.0:
			fire = Fire.COLD
			times_fire_went_cold += 1
			_record("The embers went cold. More sticks alone could no longer bring the fire back.")

func _strike_branch(cause: String) -> void:
	lightning_strikes += 1
	_light_branch(cause)

func _light_branch(cause: String, initial_fuel: float = 12.0) -> void:
	fire = Fire.BURNING
	fuel = initial_fuel
	ember_seconds = 0.0
	_record(cause)

func _finish_opening() -> void:
	var keepers := PackedStringArray()
	var ember_keepers := PackedStringArray()
	var starters := PackedStringArray()
	var often_cold := PackedStringArray()
	var fell_ill := PackedStringArray()
	for resident: Resident in residents:
		if resident.knows_tending:
			keepers.append(resident.display_name)
		if resident.knows_ember_recovery:
			ember_keepers.append(resident.display_name)
		if resident.knows_ignition:
			starters.append(resident.display_name)
		if resident.cold_seconds >= 15.0:
			often_cold.append(resident.display_name)
		if resident.food_knowledge.values().has(FoodKnowledge.GOT_SICK):
			fell_ill.append(resident.display_name)
	recap = "%s\nCan tend a flame: %s.\nRecovered a flame from embers: %s.\nStarted a fire from a spark: %s.\nSpent time in the cold: %s.\nFell ill: %s. Food left: %d. Lost to spoilage: %d.\nYou provided %d lightning strikes." % [
		_shower_result,
		", ".join(keepers) if not keepers.is_empty() else "no one",
		", ".join(ember_keepers) if not ember_keepers.is_empty() else "no one",
		", ".join(starters) if not starters.is_empty() else "no one",
		", ".join(often_cold) if not often_cold.is_empty() else "no one for long",
		", ".join(fell_ill) if not fell_ill.is_empty() else "no one",
		stored_food,
		food_lost_to_spoilage,
		divine_strikes,
	]
	_record("The first night ended. " + _shower_result)
	recap_pending = true

func _record(detail: String) -> void:
	var seconds: int = floori(elapsed)
	journal.append("%02d:%02d  %s" % [floori(float(seconds) / 60.0), seconds % 60, detail])

func resident_status(index: int) -> String:
	var resident: Resident = residents[index]
	if resident.task == Task.RIDGE_SETTLER:
		var status: String = "%s · %s\nRidge food: %d · Hunger %d%%" % [resident.display_name, ridge_activity(index), ridge.food, roundi(resident.hunger * 100.0)]
		if resident.knows_dry_storage:
			status += "\nKnows dry storage"
		elif not _ridge_member(index).storage_teacher_name.is_empty():
			status += "\nDry storage still to try"
		if resident.knows_ridge_cutting:
			status += "\nCan open Ridge roots with a flake"
		return status
	var task: String = "Away from the fire"
	match resident.task:
		Task.TRYING_RIDGE_ROOT: task = "Trying a flake on the Ridge root"
		Task.GATHERING_HOME_ROOT: task = "Gathering roots near home"
		Task.PREPARING_HOME_ROOT: task = "Preparing a local root" if resident.home_scraper_teacher.is_empty() or resident.knows_home_scraper else "Testing a handled scraper on a local root"
		Task.PREPARING_BIRCH_TUBER: task = "Preparing a whole tuber from Birch"
		Task.VISITING_RIDGE: task = "Visiting Ridge Camp to show dry storage"
		Task.WATCHING: task = "Watching the branch"
		Task.FETCHING_DRY, Task.FETCHING_DAMP: task = "Looking for a stick"
		Task.BRINGING_DRY, Task.BRINGING_DAMP: task = "Bringing a stick"
		Task.FETCHING_FOOD: task = "Looking for " + food_reference(resident.food_target)
		Task.WAITING_FOR_SAMPLE: task = "Waiting after a taste"
		Task.BRINGING_FOOD: task = "Bringing food to camp"
		Task.EATING: task = "Getting a meal"
		Task.RECOVERING: task = "Sick · %ds to recover" % ceili(resident.sick_until - elapsed)
		Task.FOLLOWING_FORAGER: task = "Learning with " + _lesson.guide.display_name if _lesson != null else "Learning to forage"
		Task.RETURNING_FROM_LESSON: task = "Coming back from a lesson"
		Task.CHECKING_OVERHANG: task = "Checking food under cover"
		Task.TRYING_STONES: task = "Trying the loose stones"
		Task.GATHERING_IGNITION_FUEL: task = "Looking for dry fuel"
		Task.BRINGING_FIRE_MATERIALS: task = "Taking stones and fuel to the branch"
		Task.TRYING_TO_IGNITE: task = "Trying to start a fire"
		Task.RETURNING_KINDLING: task = "Putting the unused kindling back"
		Task.COLLECTING_TRADE_KINDLING: task = "Picking up traded kindling"
		Task.STORING_KINDLING: task = "Taking traded kindling to the hearth"
		Task.SCOUTING: task = "Scouting " + SCOUT_NAMES[resident.scout_target].to_lower()
		Task.VISITING_NEIGHBOR_CAMP: task = "Meeting the neighbors"
		Task.SOCIAL_VISIT: task = "On a visit between camps"
		Task.RETURNING_FROM_SCOUT: task = "Returning with coconuts" if resident.carried_coconuts > 0 else "Returning from scouting"
		Task.FETCHING_COCONUTS: task = "Walking to the coast for coconuts"
		Task.FETCHING_SHORE_GREENS: task = "Going to the coast to try the tide pools"
		Task.RETURNING_FROM_TIDE_POOL: task = "Returning from the tide pools"
		Task.TRYING_SHELL_BY_HAND: task = "Trying to open a shell by hand"
		Task.FETCHING_POUNDING_STONE: task = "Looking for a hard stone"
		Task.CRACKING_SHELL: task = "Trying a stone on a shell"
		Task.COLLECTING_STORAGE_SAMPLE: task = "Going to collect food for a trial"
		Task.MOVING_FOOD_UNDER_COVER: task = "Moving food under the overhang"
		Task.SHOWING_DRY_STORAGE: task = "Showing the two food stores"
		Task.JOINING_STORAGE_LESSON: task = "Comparing both food stores"
	if resident.task == Task.BRINGING_FOOD and resident.food_destination == FoodStorage.OVERHANG:
		task = "Taking food to the overhang"
	if _lesson != null and _lesson.guide == resident:
		task = "Showing plants to " + _lesson.learner.display_name
	var knowledge: String = "No fire experience yet"
	if resident.knows_ignition:
		knowledge = "Can start a fire"
	elif resident.made_stone_spark:
		knowledge = "Has made a spark"
	elif resident.saw_ignition:
		knowledge = "Saw how fire can start"
	elif resident.knows_ember_recovery:
		knowledge = "Can tend fire and recover embers"
	elif resident.knows_tending:
		knowledge = "Can tend a flame"
	elif resident.saw_dry_tending:
		knowledge = "Saw how to tend fire"
	elif resident.noticed_fire:
		knowledge = "Felt the fire's warmth"
	var status: String = "%s · %s\n%s · Hunger %d%%" % [resident.display_name, task, knowledge, roundi(resident.hunger * 100.0)]
	if not resident.birch_fire_teacher.is_empty():
		status += "\nFire lesson from %s at Birch Camp" % resident.birch_fire_teacher
	if resident.knows_birch_kindling:
		status += "\nCan start a fire with birch kindling"
	elif not resident.kindling_guide.is_empty():
		status += "\nHeard about birch kindling from %s" % resident.kindling_guide
	if resident.knows_dry_storage:
		status += "\nLearned dry storage"
	elif resident.saw_dry_storage_lesson:
		status += "\nSaw dry storage demonstrated"
	elif resident.noticed_damp_spoilage:
		status += "\nSaw food spoil on damp ground"
	elif resident.noticed_spoiled_food:
		status += "\nSaw stored food spoil"
	if resident.knows_shell_pounding:
		status += "\nCan crack a coconut shell"
	elif resident.saw_shell_pounding:
		status += "\nSaw a shell opened with a stone"
	if resident.knows_coastal_tide:
		status += "\nCan time a shore-green harvest"
	elif not resident.coastal_tide_teacher.is_empty():
		status += "\nTide-pool advice from %s" % resident.coastal_tide_teacher
	if resident.knows_ridge_cutting:
		status += "\nCan open Ridge roots with a flake"
	elif not resident.ridge_cutting_teacher.is_empty():
		status += "\nSaw %s use a flake on a root" % resident.ridge_cutting_teacher
	if resident.knows_home_scraper:
		status += "\nCan prepare local roots with a handled scraper"
	elif not resident.home_scraper_teacher.is_empty():
		status += "\nSaw %s use a handled scraper" % resident.home_scraper_teacher
	if resident.knows_birch_tuber_preparation:
		status += "\nCan prepare the whole tubers traded from Birch"
	elif not resident.birch_tuber_teacher.is_empty():
		status += "\nTuber preparation shown by %s" % resident.birch_tuber_teacher
	return status

func ridge_activity(index: int) -> String:
	var lesson := ridge.storage_instruction
	if lesson != null:
		if lesson.stage <= RidgeSettlement.StorageInstruction.Stage.SHOW_COVER:
			var site: String = "the open pile" if lesson.stage == RidgeSettlement.StorageInstruction.Stage.SHOW_OPEN else "the rock shelf"
			return "Showing " + site if index == lesson.guide_index else "Learning at " + site
		if lesson.learner_index == index and lesson.busy(index):
			return "Checking the berry samples" if lesson.stage >= RidgeSettlement.StorageInstruction.Stage.CHECK_OPEN else "Setting up a berry comparison"
	var member: RidgeSettlement.Member = ridge.founder if index == ridge.founder.resident_index else ridge.newcomer
	match member.phase:
		RidgeSettlement.Phase.CUTTING_FIBERS: return "Trying the flake on plant fibers"
		RidgeSettlement.Phase.TYING_BUNDLE: return "Putting a leaf bundle together"
		RidgeSettlement.Phase.FETCHING_SCRAPER_HANDLE: return "Looking for a scraper handle"
		RidgeSettlement.Phase.FITTING_SCRAPER: return "Testing a handled scraper"
		RidgeSettlement.Phase.WATCHING_SCRAPER: return "Watching a scraper demonstration"
		RidgeSettlement.Phase.FETCHING_SCRAPER_FIBERS: return "Gathering fibers for the scraper"
		RidgeSettlement.Phase.GATHERING_ROOT: return "Looking for roots"
		RidgeSettlement.Phase.LOOKING_FOR_EDGE: return "Trying loose stones on the root"
		RidgeSettlement.Phase.OPENING_ROOT: return "Opening a root at the pile"
		RidgeSettlement.Phase.PACKING_ROOT: return "Picking up a root to take home"
		RidgeSettlement.Phase.MIGRATING: return "Walking to the west ridge"
		RidgeSettlement.Phase.FORAGING: return "Gathering Ridge Camp berries"
		RidgeSettlement.Phase.BRINGING_FOOD: return "Taking berries back to Ridge Camp"
		RidgeSettlement.Phase.VISITING_HOME: return "Visiting the old camp"
		RidgeSettlement.Phase.RETURNING_FROM_HOME: return "Returning to Ridge Camp"
	return "At Ridge Camp"

func ridge_storage_visit_status() -> String:
	var visit := ridge.storage_visit
	if visit == null:
		return ""
	var guide := _ridge_storage_guide(visit.origin, visit.guide_index)
	match visit.phase:
		RidgeSettlement.StorageVisit.Phase.OUTBOUND: return "%s is walking to Ridge Camp to teach dry storage." % guide.display_name
		RidgeSettlement.StorageVisit.Phase.TEACHING: return "%s is showing dry storage at Ridge Camp." % guide.display_name
		_: return "%s is heading home from Ridge Camp." % guide.display_name
