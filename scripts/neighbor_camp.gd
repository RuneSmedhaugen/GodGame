extends RefCounted

signal home_gift_remembered(resident_name: String)
signal berries_gathered(resident_name: String)
signal tuber_gathered(resident_name: String)
signal scraper_proven(resident_name: String)
signal scraper_event(detail: String)
signal scraper_demonstrated(teacher_name: String, learner_name: String)

enum Activity { AT_CAMP, FORAGING, RETURNING, EATING, GATHERING_TUBER, FETCHING_SCRAPER_MATERIALS, PREPARING_TUBER, WATCHING_SCRAPER,
	CHECKING_TUBER_SAMPLES, TAKING_STORED_TUBER }
enum TuberIntent { MEAL, COMPARISON, STORE_WHOLE }

const FIRE_POSITION := Vector2(23.0, -12.0)
const PATCH_POSITION := Vector2(30.0, -16.0)
const BERRY_CAPACITY: int = 2
const PANTRY_TARGET: int = 2
const REGROW_SECONDS: float = 6.0
const WALK_SPEED: float = 2.8
const GATHER_SECONDS: float = 1.25
const COVERED_FRESH_SECONDS: float = 35.0
const MEAL_HUNGER: float = 0.62
const UPCOMING_MEAL_HUNGER: float = 0.5
const TUBER_REGROW_SECONDS: float = 38.0
const TUBER_FRESH_SECONDS: float = 30.0
const SCRAPER_TRIAL_SECONDS: float = 4.75
const PEELED_TUBER_FRESH_SECONDS: float = 9.0

class TuberComparison:
	var worker_index: int
	var whole_left: float
	var peeled_left: float = PEELED_TUBER_FRESH_SECONDS

	func _init(worker: int, freshness: float) -> void:
		worker_index = worker
		whole_left = freshness

class Resident:
	var display_name: String
	var seat: Vector2
	var berry_spot: Vector2
	var position: Vector2
	var previous_position: Vector2
	var hunger: float
	var activity: Activity = Activity.AT_CAMP
	var gather_time: float = 0.0
	var carrying_food: bool = false
	var remembers_home_gift: bool = false
	var dry_spell_hungry_seconds: float = 0.0
	var dry_storage_teacher: String = ""
	var knows_dry_storage: bool = false
	var knows_birch_kindling: bool = false
	var scraper_teacher: String = ""
	var knows_scraper: bool = false
	var tuber_freshness: float = 0.0
	var scraper_guide: int = -1
	var tuber_intent: TuberIntent = TuberIntent.MEAL
	var knows_whole_tuber_storage: bool = false

	func _init(resident_name: String, offset: Vector2, starting_hunger: float, fire_position: Vector2, patch_position: Vector2) -> void:
		display_name = resident_name
		seat = fire_position + offset
		berry_spot = patch_position + offset
		position = seat
		previous_position = seat
		hunger = starting_hunger

var residents: Array[Resident] = []
var food: int = 2
var berries: int = BERRY_CAPACITY
var gifted_food: int = 0
var _regrow_time: float = 0.0
var open_store: Vector2 = Vector2.INF
var covered_store: Vector2 = Vector2.INF
var covered_food_freshness: float = 0.0
var dried_greens_freshness: float = 0.0
var tuber_patch: Vector2 = Vector2.INF
var scraper_materials: Vector2 = Vector2.INF
var scraper_worksite: Vector2 = Vector2.INF
var tuber_regrow_left: float = 0.0
var whole_tuber_left: float = 0.0
var tuber_comparison: TuberComparison

func _init(fire_position: Vector2 = FIRE_POSITION, patch_position: Vector2 = PATCH_POSITION) -> void:
	residents = [
		Resident.new("Mira", Vector2(-1.6, 1.0), 0.4, fire_position, patch_position),
		Resident.new("Tavi", Vector2(1.5, 1.0), 0.15, fire_position, patch_position),
	]

func receive_food(amount: int) -> void:
	food += amount
	gifted_food += amount

func aid_volunteer() -> Resident:
	for resident: Resident in residents:
		if resident.remembers_home_gift:
			return resident
	return residents[0]

func food_reserve_for_aid(reciprocating: bool) -> int:
	var upcoming_meals: int = 0
	for resident: Resident in residents:
		if resident.hunger >= UPCOMING_MEAL_HUNGER:
			upcoming_meals += 1
	return maxi(1 if reciprocating else 2, upcoming_meals)

func offer_food(amount: int, reserve: int) -> bool:
	var tradable_berries: int = food - gifted_food - int(dried_greens_freshness > 0.0)
	if food - amount < reserve or tradable_berries < amount:
		return false
	if covered_food_freshness > 0.0 and amount == tradable_berries:
		covered_food_freshness = 0.0
	food -= amount
	return true

func receive_dried_greens(freshness: float) -> void:
	dried_greens_freshness = freshness
	food += 1

func advance(step: float, dry: bool, busy_residents: Array[Resident] = []) -> void:
	tuber_regrow_left = maxf(0.0, tuber_regrow_left - step)
	_age_tuber_storage(step)
	if dried_greens_freshness > 0.0:
		dried_greens_freshness = maxf(0.0, dried_greens_freshness - step)
		if dried_greens_freshness == 0.0:
			food -= 1
	if covered_food_freshness > 0.0:
		covered_food_freshness = maxf(0.0, covered_food_freshness - step)
		if covered_food_freshness == 0.0:
			food -= 1
	if not dry and berries < BERRY_CAPACITY:
		_regrow_time += step
		if _regrow_time >= REGROW_SECONDS:
			berries += 1
			_regrow_time -= REGROW_SECONDS

	for resident: Resident in residents:
		if resident in busy_residents:
			continue
		resident.previous_position = resident.position
		resident.hunger = minf(1.0, resident.hunger + 0.035 * step)
		if resident.activity == Activity.WATCHING_SCRAPER:
			_watch_scraper(resident, step)
			continue
		if resident.activity >= Activity.GATHERING_TUBER:
			_advance_scraper_work(resident, step, busy_residents)
			continue
		if _start_tuber_work(resident, busy_residents):
			continue
		if dry and food == 0 and resident.hunger >= MEAL_HUNGER:
			resident.dry_spell_hungry_seconds += step
		resident.activity = _choose_activity(resident)
		var foraging: bool = resident.activity == Activity.FORAGING
		var destination: Vector2 = resident.berry_spot if foraging else resident.seat
		var use_cover: bool = resident.activity == Activity.RETURNING and resident.knows_dry_storage and covered_food_freshness == 0.0 and covered_store.is_finite()
		var fresh_food: int = food - int(dried_greens_freshness > 0.0)
		var eating_under_cover: bool = resident.activity == Activity.EATING and (fresh_food == 0 or (fresh_food == 1 and covered_food_freshness > 0.0))
		if use_cover or eating_under_cover:
			destination = covered_store
		elif open_store.is_finite() and resident.activity in [Activity.RETURNING, Activity.EATING]:
			destination = open_store
		resident.position = resident.position.move_toward(destination, WALK_SPEED * step)
		if not foraging:
			resident.gather_time = 0.0
		if not resident.position.is_equal_approx(destination):
			continue
		match resident.activity:
			Activity.FORAGING:
				resident.gather_time += step
				if resident.gather_time >= GATHER_SECONDS and berries > 0:
					berries -= 1
					resident.carrying_food = true
					resident.gather_time = 0.0
					berries_gathered.emit(resident.display_name)
			Activity.RETURNING:
				food += 1
				if use_cover:
					covered_food_freshness = COVERED_FRESH_SECONDS
				resident.carrying_food = false
			Activity.EATING:
				if fresh_food == 0:
					dried_greens_freshness = 0.0
				elif fresh_food == 1:
					covered_food_freshness = 0.0
				if fresh_food > 0 and fresh_food == gifted_food:
					gifted_food -= 1
					if not resident.remembers_home_gift:
						resident.remembers_home_gift = true
						home_gift_remembered.emit(resident.display_name)
				food -= 1
				resident.hunger = maxf(0.0, resident.hunger - MEAL_HUNGER)

func _age_tuber_storage(step: float) -> void:
	if whole_tuber_left > 0.0:
		whole_tuber_left = maxf(0.0, whole_tuber_left - step)
		if whole_tuber_left == 0.0:
			scraper_event.emit("The whole tuber in Birch Camp's reserve finally spoiled.")
	if tuber_comparison == null:
		return
	tuber_comparison.whole_left = maxf(0.0, tuber_comparison.whole_left - step)
	tuber_comparison.peeled_left = maxf(0.0, tuber_comparison.peeled_left - step)
	if tuber_comparison.whole_left == 0.0:
		var worker: Resident = residents[tuber_comparison.worker_index]
		if worker.activity == Activity.CHECKING_TUBER_SAMPLES:
			worker.activity = Activity.AT_CAMP
		tuber_comparison = null
		scraper_event.emit("Both tuber samples spoiled before %s could compare them." % worker.display_name)

func _start_tuber_work(resident: Resident, busy_residents: Array[Resident]) -> bool:
	if resident.carrying_food or resident.scraper_teacher.is_empty():
		return false
	if tuber_comparison != null and residents[tuber_comparison.worker_index] == resident and tuber_comparison.peeled_left == 0.0:
		resident.activity = Activity.CHECKING_TUBER_SAMPLES
		return true
	if resident.knows_scraper and whole_tuber_left > 0.0 and food == 0 and resident.hunger >= MEAL_HUNGER:
		resident.activity = Activity.TAKING_STORED_TUBER
		return true
	if not tuber_patch.is_finite() or tuber_regrow_left > 0.0:
		return false
	if residents.any(func(other: Resident) -> bool: return other.activity == Activity.GATHERING_TUBER):
		return false
	if resident.knows_scraper and _apprentice_needs_tuber(busy_residents):
		return false
	if resident.knows_scraper and food >= 1 and resident.hunger < UPCOMING_MEAL_HUNGER and whole_tuber_left == 0.0 and tuber_comparison == null:
		resident.tuber_intent = TuberIntent.STORE_WHOLE if resident.knows_whole_tuber_storage else TuberIntent.COMPARISON
	elif not _wants_tuber_meal(resident):
		return false
	resident.activity = Activity.GATHERING_TUBER
	resident.gather_time = 0.0
	return true

func _apprentice_needs_tuber(busy_residents: Array[Resident]) -> bool:
	if food > 1:
		return false
	for candidate: Resident in residents:
		if candidate.knows_scraper or candidate.scraper_teacher.is_empty() or candidate.carrying_food or candidate in busy_residents:
			continue
		if candidate.activity in [Activity.AT_CAMP, Activity.FORAGING, Activity.EATING] and candidate.hunger >= 0.35:
			return true
	return false

func _wants_tuber_meal(resident: Resident) -> bool:
	if food > 1 or resident.hunger < UPCOMING_MEAL_HUNGER:
		return false
	if food == 1 and berries == BERRY_CAPACITY and resident.hunger < MEAL_HUNGER:
		return false
	return true

func _advance_scraper_work(resident: Resident, step: float, busy_residents: Array[Resident]) -> void:
	match resident.activity:
		Activity.GATHERING_TUBER:
			if tuber_regrow_left > 0.0:
				_finish_tuber_work(resident)
			elif _walk_to(resident, tuber_patch, step):
				tuber_regrow_left = TUBER_REGROW_SECONDS
				resident.tuber_freshness = TUBER_FRESH_SECONDS
				resident.activity = Activity.PREPARING_TUBER if resident.knows_scraper else Activity.FETCHING_SCRAPER_MATERIALS
				tuber_gathered.emit(resident.display_name)
				if not resident.knows_scraper:
					scraper_event.emit("%s found a tuber with a tough rind and wanted to try the scraper that %s showed them." % [resident.display_name, resident.scraper_teacher])
		Activity.FETCHING_SCRAPER_MATERIALS, Activity.PREPARING_TUBER:
			resident.tuber_freshness = maxf(0.0, resident.tuber_freshness - step)
			if resident.tuber_freshness == 0.0:
				_release_scraper_observer(_scraper_observer(resident))
				_finish_tuber_work(resident)
				return
			if resident.activity == Activity.FETCHING_SCRAPER_MATERIALS:
				if _walk_to(resident, scraper_materials, step):
					resident.activity = Activity.PREPARING_TUBER
			elif _walk_to(resident, scraper_worksite, step):
				_prepare_tuber(resident, step, busy_residents)
		Activity.CHECKING_TUBER_SAMPLES:
			if _walk_to(resident, scraper_worksite, step):
				resident.knows_whole_tuber_storage = true
				whole_tuber_left = tuber_comparison.whole_left
				tuber_comparison = null
				_finish_tuber_work(resident)
				scraper_event.emit("%s found the peeled tuber spoiled while the whole one was still good. They put the whole tuber aside to peel just before eating." % resident.display_name)
		Activity.TAKING_STORED_TUBER:
			if whole_tuber_left == 0.0 or food > 0:
				_finish_tuber_work(resident)
			elif _walk_to(resident, scraper_worksite, step):
				resident.tuber_freshness = whole_tuber_left
				whole_tuber_left = 0.0
				resident.activity = Activity.PREPARING_TUBER
				scraper_event.emit("%s took a whole tuber from the reserve to peel for a meal." % resident.display_name)

func _walk_to(resident: Resident, point: Vector2, step: float) -> bool:
	resident.position = resident.position.move_toward(point, WALK_SPEED * step)
	return resident.position.is_equal_approx(point)

func _prepare_tuber(resident: Resident, step: float, busy_residents: Array[Resident]) -> void:
	if resident.tuber_intent != TuberIntent.MEAL:
		if resident.hunger >= MEAL_HUNGER and food == 0:
			resident.tuber_intent = TuberIntent.MEAL
		elif resident.tuber_intent == TuberIntent.STORE_WHOLE and whole_tuber_left == 0.0:
			whole_tuber_left = resident.tuber_freshness
			scraper_event.emit("%s kept the rind on the tuber and set it aside for a lean spell." % resident.display_name)
			_finish_tuber_work(resident)
			return
		elif resident.tuber_intent == TuberIntent.STORE_WHOLE or tuber_comparison != null or resident.tuber_freshness <= PEELED_TUBER_FRESH_SECONDS:
			resident.tuber_intent = TuberIntent.MEAL
	var observer: Resident
	if resident.knows_scraper:
		observer = _scraper_observer(resident)
		if observer == null:
			observer = _invite_scraper_observer(resident, busy_residents)
		if observer != null and not observer.position.is_equal_approx(_scraper_watch_spot()):
			return
	resident.gather_time += step
	if resident.gather_time < (0.75 if resident.knows_scraper else SCRAPER_TRIAL_SECONDS):
		return
	if not resident.knows_scraper:
		resident.knows_scraper = true
		scraper_event.emit("%s peeled a woodland tuber with their own scraper and ate it. Birch Camp had a fallback when the berries ran short." % resident.display_name)
		scraper_proven.emit(resident.display_name)
	if observer != null:
		observer.scraper_teacher = resident.display_name
		scraper_demonstrated.emit(resident.display_name, observer.display_name)
		scraper_event.emit("%s watched %s peel a woodland tuber. They wanted to try it at the next harvest." % [observer.display_name, resident.display_name])
		_release_scraper_observer(observer)
	if resident.tuber_intent == TuberIntent.COMPARISON:
		tuber_comparison = TuberComparison.new(residents.find(resident), resident.tuber_freshness)
		scraper_event.emit("%s left two small tubers from the same harvest side by side, one whole and one peeled." % resident.display_name)
	else:
		resident.hunger = maxf(0.0, resident.hunger - MEAL_HUNGER)
	_finish_tuber_work(resident)

func _finish_tuber_work(resident: Resident) -> void:
	resident.tuber_freshness = 0.0
	resident.tuber_intent = TuberIntent.MEAL
	resident.gather_time = 0.0
	resident.activity = Activity.AT_CAMP

func _scraper_observer(teacher: Resident) -> Resident:
	var teacher_index: int = residents.find(teacher)
	for resident: Resident in residents:
		if resident.scraper_guide == teacher_index:
			return resident
	return null

func _invite_scraper_observer(teacher: Resident, busy_residents: Array[Resident]) -> Resident:
	for candidate: Resident in residents:
		if candidate == teacher or candidate in busy_residents or not candidate.scraper_teacher.is_empty():
			continue
		if candidate.activity not in [Activity.AT_CAMP, Activity.FORAGING] or candidate.hunger >= MEAL_HUNGER or candidate.carrying_food:
			continue
		if candidate.position.distance_to(scraper_worksite) > 5.0:
			continue
		candidate.scraper_guide = residents.find(teacher)
		candidate.activity = Activity.WATCHING_SCRAPER
		candidate.gather_time = 0.0
		scraper_event.emit("%s called %s over to see how the scraper peeled the tuber." % [teacher.display_name, candidate.display_name])
		return candidate
	return null

func _scraper_watch_spot() -> Vector2:
	return scraper_worksite + Vector2(0.9, 0.65)

func _watch_scraper(observer: Resident, step: float) -> void:
	var teacher: Resident = residents[observer.scraper_guide]
	if teacher.activity != Activity.PREPARING_TUBER or observer.hunger >= 0.8:
		_release_scraper_observer(observer)
	else:
		_walk_to(observer, _scraper_watch_spot(), step)

func _release_scraper_observer(observer: Resident) -> void:
	if observer != null:
		observer.activity = Activity.AT_CAMP
		observer.scraper_guide = -1

func _choose_activity(resident: Resident) -> Activity:
	if resident.carrying_food:
		return Activity.RETURNING
	if resident.hunger >= MEAL_HUNGER and food > 0:
		return Activity.EATING
	if food < PANTRY_TARGET and berries > 0:
		return Activity.FORAGING
	return Activity.AT_CAMP

func activity_text(resident: Resident) -> String:
	match resident.activity:
		Activity.FORAGING: return "Gathering berries"
		Activity.RETURNING: return "Bringing food back"
		Activity.EATING: return "Eating at camp"
		Activity.GATHERING_TUBER: return "Gathering a woodland tuber"
		Activity.FETCHING_SCRAPER_MATERIALS: return "Gathering materials for a scraper"
		Activity.PREPARING_TUBER:
			match resident.tuber_intent:
				TuberIntent.COMPARISON: return "Setting up a tuber comparison"
				TuberIntent.STORE_WHOLE: return "Bringing a whole tuber to storage"
			return "Peeling a tuber" if resident.knows_scraper else "Testing a scraper on a tuber"
		Activity.WATCHING_SCRAPER: return "Watching a scraper demonstration"
		Activity.CHECKING_TUBER_SAMPLES: return "Checking the whole and peeled tubers"
		Activity.TAKING_STORED_TUBER: return "Getting a whole tuber from storage"
	return "Hungry at camp" if resident.hunger >= MEAL_HUNGER else "At camp"

func tuber_storage_status() -> String:
	if tuber_comparison != null:
		var peeled: String = "spoiled" if tuber_comparison.peeled_left == 0.0 else "still fresh"
		return "Side by side · Whole still fresh · Peeled %s" % peeled
	if whole_tuber_left > 0.0:
		return "One whole tuber set aside for a meal"
	return ""
