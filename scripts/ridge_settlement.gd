extends RefCounted

enum Phase { INACTIVE, MIGRATING, CAMP, FORAGING, BRINGING_FOOD, VISITING_HOME, RETURNING_FROM_HOME,
	GATHERING_ROOT, LOOKING_FOR_EDGE, OPENING_ROOT, PACKING_ROOT, CUTTING_FIBERS, TYING_BUNDLE,
	FETCHING_SCRAPER_HANDLE, FITTING_SCRAPER, WATCHING_SCRAPER, FETCHING_SCRAPER_FIBERS }
enum GuideOrigin { RIDGE, HOME, BIRCH }

const SITE := Vector2(-32.0, 14.0)
const PATCH := Vector2(-37.0, 9.0)
const COVER := SITE + Vector2(-2.3, 1.6)
const SCOUT_INDEX: int = 0
const BERRY_CAPACITY: int = 3
const COVER_AGE_RATE: float = 0.68
const ROOT_PATCH := SITE + Vector2(-6.5, 5.2)
const LOOSE_STONE := SITE + Vector2(-3.8, 4.5)
const ROOT_CAPACITY: int = 3
const ROOT_FRESH_SECONDS: float = 46.0
const FIBER_PATCH := SITE + Vector2(-4.2, -3.5)
const HANDLE_SITE := SITE + Vector2(3.4, -3.0)
const SCRAPER_WATCH_SPOT := SITE + Vector2(-0.85, 0.65)

class Member:
	var resident_index: int = -1
	var phase: Phase = Phase.INACTIVE
	var carried_food: float = 0.0
	var storage_teacher_name: String = ""
	var root_left: float = 0.0
	var root_work_seconds: float = 0.0
	var fiber_work_seconds: float = 0.0
	var has_fiber_bundle: bool = false
	var knows_fiber_carrying: bool = false
	var extra_berries_left: float = 0.0
	var scraper_fit_failed: bool = false
	var has_scraper: bool = false
	var knows_scraper: bool = false
	var scraper_teacher_name: String = ""

	func arrived() -> bool:
		return phase >= Phase.CAMP

class StorageInstruction:
	enum Stage { SHOW_OPEN, SHOW_COVER, READY, GATHERING, LEAVE_OPEN, LEAVE_COVER, AGING, CHECK_OPEN, CHECK_COVER }
	var guide_index: int
	var learner_index: int
	var guide_origin: GuideOrigin = GuideOrigin.RIDGE
	var stage: Stage = Stage.SHOW_OPEN
	var talk_seconds: float = 0.0
	var open_left: float = 0.0
	var covered_left: float = 0.0
	var retry_after: float = 0.0

	func _init(guide: int, learner: int) -> void:
		guide_index = guide
		learner_index = learner

	func busy(index: int) -> bool:
		if stage <= Stage.SHOW_COVER:
			return index == learner_index or (guide_origin == GuideOrigin.RIDGE and index == guide_index)
		return index == learner_index and stage not in [Stage.READY, Stage.AGING]

class StorageVisit:
	enum Phase { OUTBOUND, TEACHING, RETURNING }
	var guide_index: int
	var origin: GuideOrigin
	var phase: Phase = Phase.OUTBOUND
	var wait_seconds: float = 0.0

	func _init(guide: int, from_camp: GuideOrigin) -> void:
		guide_index = guide
		origin = from_camp

var founder := Member.new()
var newcomer := Member.new()
var berries: int = BERRY_CAPACITY
var regrow_time: float = 0.0
var open_food: Array[float] = []
var covered_food: Array[float] = []
var next_visit: float = 0.0
var visit_wait: float = 0.0
var visit_confidence: float = 0.0
var storage_instruction: StorageInstruction
var storage_visit: StorageVisit
var next_storage_visit: float = 0.0
var birch_heard_storage_need: bool = false
var roots: int = ROOT_CAPACITY
var root_regrow: float = 0.0
var home_root_left: float = 0.0
var food: int:
	get:
		return open_food.size() + covered_food.size()

func founded() -> bool:
	return founder.arrived()

func visiting_home() -> bool:
	return founder.phase in [Phase.VISITING_HOME, Phase.PACKING_ROOT] or newcomer.phase in [Phase.VISITING_HOME, Phase.PACKING_ROOT]

func put_away(member: Member, under_cover: bool = false) -> void:
	var store: Array[float] = covered_food if under_cover else open_food
	if member.carried_food > 0.0:
		store.append(member.carried_food)
	if member.extra_berries_left > 0.0:
		store.append(member.extra_berries_left)
	member.carried_food = 0.0
	member.extra_berries_left = 0.0

func regrow(step: float) -> void:
	_age_food(open_food, step)
	_age_food(covered_food, step * COVER_AGE_RATE)
	home_root_left = maxf(0.0, home_root_left - step)
	if founded() and roots < ROOT_CAPACITY:
		root_regrow += step
		if root_regrow >= 30.0:
			roots += 1
			root_regrow -= 30.0
	if not founded() or berries >= BERRY_CAPACITY:
		return
	regrow_time += step
	if regrow_time >= 14.0:
		berries += 1
		regrow_time -= 14.0

func _age_food(store: Array[float], amount: float) -> void:
	for index: int in range(store.size() - 1, -1, -1):
		store[index] -= amount
		if store[index] <= 0.0:
			store.remove_at(index)
