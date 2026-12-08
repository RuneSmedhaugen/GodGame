extends RefCounted

const NeighborCamp = preload("res://scripts/neighbor_camp.gd")

enum Activity { IDLE, FORAGING, RETURNING, EATING, RESTING, CHECKING_PATCH, RETURNING_EMPTY, FORAGING_FAR, PLANTING_GARDEN, TENDING_GARDEN }
enum DrySpellIntervention { NONE, NEAR_REFILL, FAR_RAIN }
enum FoodSharingDecision { UNDECIDED, SHARED, KEPT }
enum NeighborAidDecision { NONE, WAITING, SHARED, KEPT, HOME_RECOVERED }

const FIRE_POSITION := Vector2(0.0, -2.0)
const PATCH_POSITION := Vector2(9.0, -6.0)
const FAR_PATCH_POSITION := Vector2(-13.0, -10.0)
const GARDEN_POSITION := Vector2(4.0, 0.5)
const MAX_BERRIES: int = 4
const FAR_PATCH_CAPACITY: int = 3
const STARTING_BERRIES: int = 2
const STARTING_FOOD: int = 1
const PANTRY_TARGET: int = 5
const EARLY_CHECK_PANTRY_TARGET: int = 7
const EARLY_CHECK_CONFIDENCE: int = 2
const MIN_MIRACLES_TO_CHECK_EARLY: int = 2
const MAX_PATCH_CONFIDENCE: int = 4
const MIN_PATCH_CONFIDENCE: int = -2
const FIRSTHAND_WEIGHT: int = 2
const STORY_WEIGHT: int = 1
const WALK_SPEED: float = 2.8
const GATHER_SECONDS: float = 1.25
const REGROW_SECONDS: float = 5.0
const FAR_PATCH_REGROW_SECONDS: float = 4.0
const MIRACLE_WITNESS_RADIUS: float = 4.0
const CAMP_FOOD_VIEW_RADIUS: float = 2.5
const STORY_SECONDS: float = 2.0
const DRY_SPELL_START: float = 32.0
const DRY_SPELL_DURATION: float = 48.0
const DRY_SPELL_RECOVERY: float = 32.0
const SCENARIO_DRY_SPELLS: int = 3
const SCENARIO_HUNGER_SECONDS: float = 3.0
const HUNGRY_THRESHOLD: float = 0.62
const GARDEN_HUNGER_SECONDS: float = 3.0
const GARDEN_FAR_ROUTE_SECONDS: float = 10.0
const GARDEN_MIN_FOOD_TO_PLANT: int = 2
const GARDEN_GROW_SECONDS: float = 16.0
const GARDEN_WORK_SECONDS: float = 2.0
const GARDEN_YIELD: int = 2
const FOOD_GIFT_AMOUNT: int = 2
const NEIGHBOR_REQUEST_THRESHOLD: int = 1
const HOME_REQUEST_THRESHOLD: int = 3
const NEIGHBOR_GIFT_AMOUNT: int = 1

class ChronicleEntry:
	var at_seconds: float
	var title: String
	var detail: String

	func _init(at: float, heading: String, description: String) -> void:
		at_seconds = at
		title = heading
		detail = description

class BerryMiracle:
	var tick: int
	var berries_restored: int
	var witnesses: PackedStringArray

	func _init(at_tick: int, restored: int, nearby_villagers: PackedStringArray) -> void:
		tick = at_tick
		berries_restored = restored
		witnesses = nearby_villagers

class Villager:
	var display_name: String
	var seat: Vector2
	var patch_spot: Vector2
	var far_patch_spot: Vector2
	var position: Vector2
	var previous_position: Vector2
	var hunger: float
	var fatigue: float
	var activity: Activity = Activity.IDLE
	var work_time: float = 0.0
	var carrying_food: bool = false
	var carrying_from_far_patch: bool = false
	var witnessed_miracles: Array[BerryMiracle] = []
	var heard_miracles: Dictionary[BerryMiracle, String] = {}
	var heard_empty_checks: Dictionary[String, int] = {}
	var last_storyteller: String = ""
	var last_warning_from: String = ""
	var warnings_heard: int = 0
	var story_time: float = 0.0
	var last_seen_camp_food: int = STARTING_FOOD
	var patch_confidence: int = 0
	var fruitful_checks: int = 0
	var empty_checks: int = 0
	var dry_spell_hungry_seconds: float = 0.0
	var dry_spell_far_route_seconds: float = 0.0
	var remembers_neighbor_gift: bool = false

	func _init(villager_name: String, camp_seat: Vector2, berry_spot: Vector2, starting_hunger: float, starting_fatigue: float) -> void:
		display_name = villager_name
		seat = camp_seat
		patch_spot = berry_spot
		far_patch_spot = FAR_PATCH_POSITION + (camp_seat - FIRE_POSITION)
		position = seat
		previous_position = seat
		hunger = starting_hunger
		fatigue = starting_fatigue

	func checks_patch_early() -> bool:
		var known_miracles: int = witnessed_miracles.size() + heard_miracles.size()
		return known_miracles >= MIN_MIRACLES_TO_CHECK_EARLY and patch_confidence >= EARLY_CHECK_CONFIDENCE

	func change_patch_confidence(amount: int) -> void:
		patch_confidence = clampi(patch_confidence + amount, MIN_PATCH_CONFIDENCE, MAX_PATCH_CONFIDENCE)

	func planting_reason() -> String:
		if dry_spell_hungry_seconds >= GARDEN_HUNGER_SECONDS:
			return "went hungry during dry weather"
		if dry_spell_far_route_seconds >= GARDEN_FAR_ROUTE_SECONDS:
			return "spent too much time on the far route in dry weather"
		return ""

var villagers: Array[Villager] = [
	Villager.new("Ari", FIRE_POSITION + Vector2(-2.0, 0.7), PATCH_POSITION + Vector2(-2.0, 0.8), 0.45, 0.05),
	Villager.new("Bo", FIRE_POSITION + Vector2(0.1, 2.0), PATCH_POSITION + Vector2(-0.5, 2.0), 0.25, 0.34),
	Villager.new("Nia", FIRE_POSITION + Vector2(1.5, -1.3), PATCH_POSITION + Vector2(-0.9, -1.9), 0.1, 0.61),
]
var food: int = STARTING_FOOD
var neighbor := NeighborCamp.new()
var food_sharing_decision: FoodSharingDecision = FoodSharingDecision.UNDECIDED
var neighbor_request_pending: bool = false
var food_decision_spell: int = 0
var food_shared_at: float = 0.0
var home_hungry_after_sharing := PackedStringArray()
var neighbor_aid_decision: NeighborAidDecision = NeighborAidDecision.NONE
var neighbor_aid_spell: int = 0
var neighbor_aid_volunteer: String = ""
var neighbor_aid_reciprocated: bool = false
var neighbor_aid_reserve: int = 0
var neighbor_aid_sent_at: float = 0.0
var _neighbor_donated_food: int = 0
var berries: int = STARTING_BERRIES
var far_patch_berries: int = FAR_PATCH_CAPACITY
var berry_regrowth_enabled: bool = true
var miracle_history: Array[BerryMiracle] = []
var chronicle: Array[ChronicleEntry] = []
var scenario_summary := PackedStringArray()
var scenario_recap_pending: bool = false
var _rain_calls: int = 0
var elapsed_seconds: float = 0.0
var dry_spell_number: int = 0
var next_dry_spell_start: float = DRY_SPELL_START
var dry_spell_ends_at: float = 0.0
var dry_spell_intervention: DrySpellIntervention = DrySpellIntervention.NONE
var dry_spell_near_deliveries: int = 0
var dry_spell_far_deliveries: int = 0
var rain_witnesses := PackedStringArray()
var garden_planter: String = ""
var garden_planting_reason: String = ""
var garden_first_harvester: String = ""
var garden_last_harvester: String = ""
var garden_last_harvest_at: float = 0.0
var garden_growth_seconds: float = 0.0
var garden_food_harvested: int = 0
var _regrow_time: float = 0.0
var _far_patch_regrow_time: float = 0.0
var _early_checkers := PackedStringArray()

var dry_spell_active: bool:
	get:
		return elapsed_seconds < dry_spell_ends_at

var rain_active: bool:
	get:
		return dry_spell_active and dry_spell_intervention == DrySpellIntervention.FAR_RAIN

var garden_planted: bool:
	get:
		return not garden_planter.is_empty()

var garden_ready: bool:
	get:
		return garden_planted and garden_growth_seconds >= GARDEN_GROW_SECONDS

func _init() -> void:
	neighbor.home_gift_remembered.connect(_record_home_gift_remembered)
	_remember("Two camps in the valley", "Ari, Bo, and Nia gather at the home fire. Mira and Tavi tend their own stores nearby.")

func _record_home_gift_remembered(resident_name: String) -> void:
	_remember("%s ate food from the home camp" % resident_name, "They remembered who helped during the shortage.")

func _remember(heading: String, detail: String) -> void:
	chronicle.append(ChronicleEntry.new(elapsed_seconds, heading, detail))

func can_replenish_berries() -> bool:
	return berries < MAX_BERRIES and (not dry_spell_active or dry_spell_intervention == DrySpellIntervention.NONE)

func can_answer_food_request() -> bool:
	return dry_spell_active and neighbor_request_pending and food_sharing_decision == FoodSharingDecision.UNDECIDED

func answer_food_request(share_food: bool) -> bool:
	if not can_answer_food_request() or (share_food and food < FOOD_GIFT_AMOUNT):
		return false

	food_decision_spell = dry_spell_number
	neighbor_request_pending = false
	food_sharing_decision = FoodSharingDecision.SHARED if share_food else FoodSharingDecision.KEPT
	if share_food:
		food -= FOOD_GIFT_AMOUNT
		neighbor.receive_food(FOOD_GIFT_AMOUNT)
		food_shared_at = elapsed_seconds
		_remember("Home shared food", "%d food went to Mira and Tavi's camp. Home had %d left." % [FOOD_GIFT_AMOUNT, food])
	else:
		_remember("Home kept its food", "The neighbors asked for food, and you chose to hold on to the home camp's stores.")
	return true

func can_bring_rain() -> bool:
	return dry_spell_active and dry_spell_intervention == DrySpellIntervention.NONE

func bring_rain() -> bool:
	if not can_bring_rain():
		return false
	dry_spell_intervention = DrySpellIntervention.FAR_RAIN
	_rain_calls += 1
	_far_patch_regrow_time = 0.0
	_record_rain_witnesses()
	_remember("Rain fell on the far patch", "The far berries could regrow for the rest of dry spell %d." % dry_spell_number)
	return true

func replenish_berries(tick: int) -> bool:
	if not can_replenish_berries():
		return false

	var restored: int = MAX_BERRIES - berries
	if dry_spell_active:
		dry_spell_intervention = DrySpellIntervention.NEAR_REFILL
	var witnesses: Array[Villager] = []
	var witness_names := PackedStringArray()
	for villager: Villager in villagers:
		if villager.position.distance_to(PATCH_POSITION) <= MIRACLE_WITNESS_RADIUS:
			witnesses.append(villager)
			witness_names.append(villager.display_name)

	berries = MAX_BERRIES
	_regrow_time = 0.0
	var miracle := BerryMiracle.new(tick, restored, witness_names)
	miracle_history.append(miracle)
	for witness: Villager in witnesses:
		witness.witnessed_miracles.append(miracle)
		witness.change_patch_confidence(FIRSTHAND_WEIGHT)
	var observed: String = "No villager saw it happen."
	if not witness_names.is_empty():
		observed = "Witnesses: %s." % ", ".join(witness_names)
	_remember("Berries returned by a miracle", "The nearby patch gained %d berries. %s" % [restored, observed])
	_record_patch_habits()
	return true

func advance(step: float) -> void:
	var was_dry: bool = dry_spell_active
	elapsed_seconds += step
	if elapsed_seconds >= next_dry_spell_start:
		_start_dry_spell()
	var dry: bool = dry_spell_active
	if was_dry and not dry:
		_record_dry_spell_end()
	if not dry and berry_regrowth_enabled and berries < MAX_BERRIES:
		_regrow_time += step
		if _regrow_time >= REGROW_SECONDS:
			berries += 1
			_regrow_time -= REGROW_SECONDS
	if (not dry or rain_active) and far_patch_berries < FAR_PATCH_CAPACITY:
		_far_patch_regrow_time += step
		if _far_patch_regrow_time >= FAR_PATCH_REGROW_SECONDS:
			far_patch_berries += 1
			_far_patch_regrow_time -= FAR_PATCH_REGROW_SECONDS
	if garden_planted:
		garden_growth_seconds = minf(GARDEN_GROW_SECONDS, garden_growth_seconds + step)

	var gardener: Villager = _pick_gardener()
	for villager: Villager in villagers:
		villager.previous_position = villager.position
		villager.hunger = minf(1.0, villager.hunger + 0.035 * step)
		if dry and food == 0 and villager.hunger >= HUNGRY_THRESHOLD:
			villager.dry_spell_hungry_seconds += step
			if food_sharing_decision == FoodSharingDecision.SHARED and food_decision_spell == dry_spell_number and not home_hungry_after_sharing.has(villager.display_name):
				home_hungry_after_sharing.append(villager.display_name)
				_remember("%s went hungry after the gift" % villager.display_name, "Home ran out of stored food later in the same dry spell.")
		var activity: Activity = _choose_activity(villager, gardener)
		if dry and (activity == Activity.FORAGING_FAR or (activity == Activity.RETURNING and villager.carrying_from_far_patch)):
			villager.dry_spell_far_route_seconds += step
		if activity != villager.activity:
			villager.work_time = 0.0
		villager.activity = activity
		var destination: Vector2 = villager.seat
		match activity:
			Activity.FORAGING, Activity.CHECKING_PATCH:
				destination = villager.patch_spot
			Activity.FORAGING_FAR:
				destination = villager.far_patch_spot
			Activity.PLANTING_GARDEN, Activity.TENDING_GARDEN:
				destination = GARDEN_POSITION
		villager.position = villager.position.move_toward(destination, WALK_SPEED * step)
		var at_destination: bool = villager.position.is_equal_approx(destination)

		if activity == Activity.RESTING and at_destination:
			villager.fatigue = maxf(0.0, villager.fatigue - 0.11 * step)
		else:
			villager.fatigue = minf(1.0, villager.fatigue + 0.022 * step)

		if not at_destination:
			continue

		match activity:
			Activity.FORAGING, Activity.CHECKING_PATCH, Activity.FORAGING_FAR:
				villager.work_time += step
				if villager.work_time >= GATHER_SECONDS:
					_finish_gathering(villager)
			Activity.PLANTING_GARDEN, Activity.TENDING_GARDEN:
				villager.work_time += step
				if villager.work_time >= GARDEN_WORK_SECONDS:
					_finish_garden_work(villager)
			Activity.RETURNING:
				food += 1
				villager.carrying_food = false
				if dry:
					if villager.carrying_from_far_patch:
						dry_spell_far_deliveries += 1
					else:
						dry_spell_near_deliveries += 1
			Activity.RETURNING_EMPTY:
				villager.activity = Activity.IDLE
			Activity.EATING:
				if food > 0:
					if food == _neighbor_donated_food:
						_neighbor_donated_food -= 1
						villager.remembers_neighbor_gift = true
						_remember("%s ate food from the neighbors" % villager.display_name, "They remembered which camp helped with the meal.")
					food -= 1
					villager.hunger = maxf(0.0, villager.hunger - 0.62)

	# Observe the final food count after every delivery and meal this tick.
	var at_camp: Array[Villager] = []
	for villager: Villager in villagers:
		if villager.position.distance_to(FIRE_POSITION) <= CAMP_FOOD_VIEW_RADIUS:
			villager.last_seen_camp_food = food
			at_camp.append(villager)
		else:
			villager.story_time = 0.0
	_share_campfire_stories(at_camp, step)
	_record_patch_habits()
	if rain_active:
		_record_rain_witnesses()
	neighbor.advance(step, dry)
	if dry and not neighbor_request_pending and food_sharing_decision == FoodSharingDecision.UNDECIDED and neighbor.food <= NEIGHBOR_REQUEST_THRESHOLD:
		neighbor_request_pending = true
		_remember("The neighbors asked for food", "They had %d stored food left during dry spell %d." % [neighbor.food, dry_spell_number])
	_update_neighbor_aid(dry)
	if was_dry and not dry and dry_spell_number == SCENARIO_DRY_SPELLS:
		_complete_scenario()

func _complete_scenario() -> void:
	var hungry_home := PackedStringArray()
	var hungry_neighbors := PackedStringArray()
	for villager: Villager in villagers:
		if villager.dry_spell_hungry_seconds >= SCENARIO_HUNGER_SECONDS:
			hungry_home.append(villager.display_name)
	for resident in neighbor.residents:
		if resident.dry_spell_hungry_seconds >= SCENARIO_HUNGER_SECONDS:
			hungry_neighbors.append(resident.display_name)

	var cultivation: String = "The camp still relied on wild berries."
	if not garden_first_harvester.is_empty():
		cultivation = "%s planted the garden. %s harvested its first crop. It supplied %d food." % [
			garden_planter, garden_first_harvester, garden_food_harvested,
		]
	elif garden_planted:
		cultivation = "%s planted a garden. Its first crop had yet to be harvested." % garden_planter

	var sharing: String = "Home sent no food to its neighbors."
	match food_sharing_decision:
		FoodSharingDecision.SHARED:
			sharing = "Home sent %d food to its neighbors." % FOOD_GIFT_AMOUNT
		FoodSharingDecision.KEPT:
			sharing = "Home kept its stores when the neighbors asked for food."
	if neighbor_aid_decision == NeighborAidDecision.SHARED:
		sharing += " %s later sent %d food to home." % [neighbor_aid_volunteer, NEIGHBOR_GIFT_AMOUNT]

	scenario_summary = PackedStringArray([
		"Food in store at the end: %d at home, %d with the neighbors." % [food, neighbor.food],
		"Went hungry without food for at least %d seconds during dry spells:\nHome: %s. Neighbors: %s." % [
			int(SCENARIO_HUNGER_SECONDS),
			", ".join(hungry_home) if not hungry_home.is_empty() else "no one",
			", ".join(hungry_neighbors) if not hungry_neighbors.is_empty() else "no one",
		],
		cultivation,
		sharing,
		"Divine help: %d berry refills and %d calls for rain." % [miracle_history.size(), _rain_calls],
	])
	_remember("Three Dry Spells complete", "\n\n".join(scenario_summary))
	scenario_recap_pending = true

func _record_patch_habits() -> void:
	var early_checkers := PackedStringArray()
	for villager: Villager in villagers:
		var name: String = villager.display_name
		var checks_early: bool = villager.checks_patch_early()
		if checks_early:
			early_checkers.append(name)
		if checks_early == _early_checkers.has(name):
			continue
		if checks_early:
			_remember("%s began checking the patch early" % name, "They trusted the nearby patch enough to try it before the camp's usual gathering trips.")
		else:
			_remember("%s stopped checking the patch early" % name, "They returned to the usual gathering routine.")
	if _early_checkers.size() > 1 and early_checkers.size() == 1 and _early_checkers.has(early_checkers[0]):
		_remember("%s stuck with the habit" % early_checkers[0], "They still checked the nearby patch early after the other villagers stopped.")
	_early_checkers = early_checkers

func _update_neighbor_aid(dry: bool) -> void:
	if food_sharing_decision == FoodSharingDecision.UNDECIDED or dry_spell_number <= food_decision_spell:
		return
	if neighbor_aid_decision == NeighborAidDecision.SHARED:
		return
	if not dry:
		if neighbor_aid_decision == NeighborAidDecision.WAITING:
			neighbor_aid_decision = NeighborAidDecision.KEPT
			_remember("The neighbors kept their reserve", "They needed their stored food for their own camp through dry spell %d." % neighbor_aid_spell)
		return
	if food > HOME_REQUEST_THRESHOLD:
		if neighbor_aid_decision == NeighborAidDecision.WAITING:
			neighbor_aid_decision = NeighborAidDecision.HOME_RECOVERED
		return

	var volunteer := neighbor.aid_volunteer()
	neighbor_aid_spell = dry_spell_number
	neighbor_aid_volunteer = volunteer.display_name
	neighbor_aid_reciprocated = volunteer.remembers_home_gift
	neighbor_aid_reserve = neighbor.food_reserve_for_aid(neighbor_aid_reciprocated)
	if neighbor.offer_food(NEIGHBOR_GIFT_AMOUNT, neighbor_aid_reserve):
		neighbor_aid_decision = NeighborAidDecision.SHARED
		neighbor_aid_sent_at = elapsed_seconds
		food += NEIGHBOR_GIFT_AMOUNT
		_neighbor_donated_food += NEIGHBOR_GIFT_AMOUNT
		var reason: String = "They had enough for their own camp and could spare some."
		if neighbor_aid_reciprocated:
			reason = "%s remembered eating food from home during an earlier dry spell." % neighbor_aid_volunteer
		_remember("%s sent food to the home camp" % neighbor_aid_volunteer, reason)
	else:
		neighbor_aid_decision = NeighborAidDecision.WAITING

func _start_dry_spell() -> void:
	dry_spell_number += 1
	dry_spell_ends_at = next_dry_spell_start + DRY_SPELL_DURATION
	next_dry_spell_start = dry_spell_ends_at + DRY_SPELL_RECOVERY
	dry_spell_intervention = DrySpellIntervention.NONE
	dry_spell_near_deliveries = 0
	dry_spell_far_deliveries = 0
	rain_witnesses.clear()
	neighbor_request_pending = false
	_remember("Dry spell %d began" % dry_spell_number, "Wild berries stopped regrowing at both camps.")

func _record_dry_spell_end() -> void:
	var detail: String = "Home received %d food from the nearby patch and %d from the far patch." % [
		dry_spell_near_deliveries, dry_spell_far_deliveries,
	]
	if not rain_witnesses.is_empty():
		detail += " Far patch rain was seen by %s." % ", ".join(rain_witnesses)
	_remember("Dry spell %d ended" % dry_spell_number, detail)

func _record_rain_witnesses() -> void:
	for villager: Villager in villagers:
		if villager.position.distance_to(FAR_PATCH_POSITION) <= MIRACLE_WITNESS_RADIUS and not rain_witnesses.has(villager.display_name):
			rain_witnesses.append(villager.display_name)

func _finish_gathering(villager: Villager) -> void:
	var is_early_check: bool = villager.activity == Activity.CHECKING_PATCH
	villager.work_time = 0.0
	if villager.activity == Activity.FORAGING_FAR:
		if far_patch_berries > 0:
			far_patch_berries -= 1
			villager.carrying_food = true
			villager.carrying_from_far_patch = true
		else:
			villager.activity = Activity.RETURNING_EMPTY
		return
	if berries > 0:
		berries -= 1
		villager.carrying_food = true
		villager.carrying_from_far_patch = false
		if is_early_check:
			villager.fruitful_checks += 1
			villager.change_patch_confidence(FIRSTHAND_WEIGHT)
	elif is_early_check:
		villager.empty_checks += 1
		villager.change_patch_confidence(-FIRSTHAND_WEIGHT)
		villager.activity = Activity.RETURNING_EMPTY

func _pick_gardener() -> Villager:
	if garden_planted and not garden_ready:
		return null
	if not garden_planted and (dry_spell_number == 0 or dry_spell_active or food < GARDEN_MIN_FOOD_TO_PLANT):
		return null

	var closest: Villager = null
	var shortest_distance: float = INF
	for villager: Villager in villagers:
		if _committed_activity(villager) != Activity.IDLE:
			continue
		if not garden_planted and villager.planting_reason().is_empty():
			continue
		if villager.activity == Activity.PLANTING_GARDEN or villager.activity == Activity.TENDING_GARDEN:
			return villager
		var distance: float = villager.position.distance_squared_to(GARDEN_POSITION)
		if distance < shortest_distance:
			closest = villager
			shortest_distance = distance
	return closest

func _finish_garden_work(villager: Villager) -> void:
	if villager.activity == Activity.PLANTING_GARDEN:
		if food >= GARDEN_MIN_FOOD_TO_PLANT:
			food -= 1
			garden_planter = villager.display_name
			garden_planting_reason = villager.planting_reason()
			_remember("%s planted a berry" % garden_planter, "They %s and spent one stored berry to try growing food near camp." % garden_planting_reason)
	elif garden_ready:
		if garden_first_harvester.is_empty():
			garden_first_harvester = villager.display_name
			_remember("Home discovered cultivation", "%s harvested the first crop from %s's garden and added %d food to the home stores." % [
				garden_first_harvester, garden_planter, GARDEN_YIELD,
			])
		garden_last_harvester = villager.display_name
		garden_last_harvest_at = elapsed_seconds
		food += GARDEN_YIELD
		garden_food_harvested += GARDEN_YIELD
		garden_growth_seconds = 0.0
	villager.work_time = 0.0
	villager.activity = Activity.IDLE

func _share_campfire_stories(at_camp: Array[Villager], step: float) -> void:
	for storyteller: Villager in at_camp:
		var has_story: bool = not storyteller.witnessed_miracles.is_empty() or storyteller.empty_checks > 0
		if at_camp.size() < 2 or not has_story:
			storyteller.story_time = 0.0
			continue
		storyteller.story_time += step
		if storyteller.story_time >= STORY_SECONDS:
			storyteller.story_time = 0.0
			if not _tell_miracle_story(storyteller, at_camp):
				_tell_empty_check_story(storyteller, at_camp)

func _tell_miracle_story(storyteller: Villager, listeners: Array[Villager]) -> bool:
	for miracle: BerryMiracle in storyteller.witnessed_miracles:
		for listener: Villager in listeners:
			# This also excludes the storyteller, who witnessed the miracle.
			if listener.witnessed_miracles.has(miracle) or listener.heard_miracles.has(miracle):
				continue
			listener.heard_miracles[miracle] = storyteller.display_name
			if listener.heard_miracles.size() == 1:
				_remember("%s heard their first miracle story" % listener.display_name, "%s told them by the fire about the berries coming back." % storyteller.display_name)
			listener.last_storyteller = storyteller.display_name
			listener.change_patch_confidence(STORY_WEIGHT)
			return true
	return false

func _tell_empty_check_story(storyteller: Villager, listeners: Array[Villager]) -> void:
	for listener: Villager in listeners:
		if listener == storyteller:
			continue
		var reports_heard: int = listener.heard_empty_checks.get(storyteller.display_name, 0)
		if reports_heard >= storyteller.empty_checks:
			continue
		listener.heard_empty_checks[storyteller.display_name] = reports_heard + 1
		listener.last_warning_from = storyteller.display_name
		listener.warnings_heard += 1
		if listener.warnings_heard == 1:
			_remember("%s heard about an empty trip" % listener.display_name, "%s warned them that the nearby patch had come up empty." % storyteller.display_name)
		listener.change_patch_confidence(-STORY_WEIGHT)
		return

func _committed_activity(villager: Villager) -> Activity:
	if villager.carrying_food:
		return Activity.RETURNING
	if villager.activity == Activity.RETURNING_EMPTY:
		return Activity.RETURNING_EMPTY
	if villager.hunger >= HUNGRY_THRESHOLD and food > 0:
		return Activity.EATING
	if villager.fatigue >= 0.6 or (villager.activity == Activity.RESTING and villager.fatigue > 0.12):
		return Activity.RESTING
	if villager.activity == Activity.CHECKING_PATCH or villager.activity == Activity.FORAGING_FAR:
		return villager.activity
	return Activity.IDLE

func _choose_activity(villager: Villager, gardener: Villager) -> Activity:
	var committed: Activity = _committed_activity(villager)
	if committed != Activity.IDLE:
		return committed
	if villager == gardener:
		return Activity.TENDING_GARDEN if garden_planted else Activity.PLANTING_GARDEN
	if food < PANTRY_TARGET and berries > 0:
		return Activity.FORAGING
	if villager.checks_patch_early() and food < EARLY_CHECK_PANTRY_TARGET:
		return Activity.CHECKING_PATCH
	if food < PANTRY_TARGET and far_patch_berries > 0:
		return Activity.FORAGING_FAR
	return Activity.IDLE

func activity_text(villager: Villager) -> String:
	match villager.activity:
		Activity.FORAGING: return "Near patch · shorter walk"
		Activity.FORAGING_FAR: return "Far patch · near patch was empty"
		Activity.RETURNING: return "Bringing food back"
		Activity.EATING: return "Eating at camp"
		Activity.RESTING: return "Resting at camp"
		Activity.CHECKING_PATCH: return "Near patch · early check habit"
		Activity.RETURNING_EMPTY: return "Returning empty handed"
		Activity.PLANTING_GARDEN: return "Planting a berry"
		Activity.TENDING_GARDEN: return "Tending the garden"
	return "Waiting for berries" if berries == 0 and far_patch_berries == 0 and food < PANTRY_TARGET else "At camp"
