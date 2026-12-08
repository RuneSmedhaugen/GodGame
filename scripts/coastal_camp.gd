extends RefCounted

signal observed(detail: String)
signal food_identified(person: String, food: int)

enum Activity { AT_CAMP, BERRIES, TIDE_POOL, RETURNING, TRADING }
enum NamedFood { BERRIES, SHORE_GREENS, DRIED_GREENS }

const SITE := Vector2(73.0, 37.0)
const BERRY_SITE := Vector2(62.0, 40.0)
const TIDE_POOL := Vector2(85.4, 38.0)
const TIDE_LOOKOUT := Vector2(82.0, 38.0)
const TIDE_PERIOD: float = 64.0
const LOW_TIDE_SECONDS: float = 26.0
const GREENS_CAPACITY: int = 4
const GREENS_FRESH_SECONDS: float = 62.0
const DRIED_GREENS_FRESH_SECONDS: float = 170.0
const DRYING_ROCK := SITE + Vector2(4.1, -2.4)
const DRYING_SECONDS: float = 15.0
const GATHER_SECONDS: float = 1.5
const WALK_SPEED: float = 3.0
const MEAL_HUNGER: float = 0.57

class Resident:
	var display_name: String
	var seat: Vector2
	var position: Vector2
	var previous_position: Vector2
	var hunger: float
	var activity: Activity = Activity.AT_CAMP
	var gather_seconds: float = 0.0
	var carrying_berries: bool = false
	var carried_greens: float = 0.0
	var tasted_greens: bool = false
	var saw_high_tide: bool = false
	var last_low_cycle: int = -1
	var knows_tide: bool = false
	var next_pool_check: float = 0.0
	var knows_drying: bool = false

	func _init(person_name: String, offset: Vector2, starting_hunger: float) -> void:
		display_name = person_name
		seat = SITE + offset
		position = seat
		previous_position = seat
		hunger = starting_hunger

class DryingBatch:
	enum Stage { COLLECTING, SPREADING, DRYING, CHECKING, RETURNING }
	var worker_index: int
	var trial: bool
	var stage: Stage = Stage.COLLECTING
	var fresh_left: float = 0.0
	var dry_left: float = 0.0
	var exposure: float = 0.0

	func _init(worker: int, comparison: bool) -> void:
		worker_index = worker
		trial = comparison

var residents: Array[Resident] = [
	Resident.new("Lio", Vector2(-1.4, 1.0), 0.25),
	Resident.new("Sela", Vector2(1.2, 1.25), 0.08),
]
var berries: int = 1
var stored_berries: int = 1
var berry_regrow: float = 0.0
var greens: int = GREENS_CAPACITY
var stored_greens: Array[float] = []
var greens_regrow: float = 0.0
var wood: int = 1
var kindling: int = 0
var driftwood_time: float = 0.0
var hearth_fuel: float = 14.0
var trade_resident: int = -1
var trade_returning: bool = false
var trade_greens: float = 0.0
var trade_wood: bool = false
var trade_kindling: bool = false
var trade_forest_pickup: bool = false
var next_trade: float = 0.0
var trade_wait: float = 0.0
var completed_trades: int = 0
var stored_dried_greens: Array[float] = []
var noticed_preservation_problem: bool = false
var drying_batch: DryingBatch
var trade_dried: bool = false
var trade_to_birch: bool = false
var trade_via_home: bool = false
var knows_birch_route: bool = false
var birch_trade_next: bool = true
var completed_dried_trades: int = 0
var completed_birch_trades: int = 0

var food: int:
	get:
		return stored_berries + stored_greens.size() + stored_dried_greens.size()

func tide_phase(seconds: float) -> float:
	return fposmod(seconds + 27.0, TIDE_PERIOD)

func exposed(seconds: float) -> bool:
	return tide_phase(seconds) < LOW_TIDE_SECONDS

func harvest_window(seconds: float) -> bool:
	return exposed(seconds) and tide_phase(seconds + GATHER_SECONDS) < LOW_TIDE_SECONDS

func advance(step: float, elapsed: float, raining: bool = false) -> void:
	_regrow(step, elapsed)
	if _age_stock(stored_greens, step) and not noticed_preservation_problem:
		noticed_preservation_problem = true
		observed.emit("Some of Tidepool Camp's shore greens spoiled before anyone could eat or trade them.")
	_age_stock(stored_dried_greens, step)
	for index: int in range(residents.size()):
		var resident: Resident = residents[index]
		if resident.activity == Activity.TRADING or _busy_drying(index):
			continue
		_tick_resident(resident, step, elapsed)
	_advance_drying(step, raining)

func _age_stock(portions: Array[float], step: float) -> bool:
	var spoiled: bool = false
	for index: int in range(portions.size() - 1, -1, -1):
		portions[index] -= step
		if portions[index] <= 0.0:
			portions.remove_at(index)
			spoiled = true
	return spoiled

func _busy_drying(index: int) -> bool:
	return drying_batch != null and drying_batch.worker_index == index and drying_batch.stage != DryingBatch.Stage.DRYING

func _regrow(step: float, elapsed: float) -> void:
	if berries == 0:
		berry_regrow += step
		if berry_regrow >= 38.0:
			berries = 1
			berry_regrow = 0.0
	if not exposed(elapsed) and greens < GREENS_CAPACITY:
		greens_regrow += step
		if greens_regrow >= 8.0:
			greens += 1
			greens_regrow -= 8.0
	if wood < 2:
		driftwood_time += step
		if driftwood_time >= 48.0:
			wood += 1
			driftwood_time -= 48.0
	hearth_fuel = maxf(0.0, hearth_fuel - step)
	if hearth_fuel == 0.0 and wood > 0:
		wood -= 1
		hearth_fuel = 23.0
	elif hearth_fuel == 0.0 and kindling > 0:
		kindling -= 1
		hearth_fuel = 12.0

func _tick_resident(resident: Resident, step: float, elapsed: float) -> void:
	resident.previous_position = resident.position
	resident.hunger = minf(1.0, resident.hunger + 0.020 * step)
	resident.carried_greens = maxf(0.0, resident.carried_greens - step)
	match resident.activity:
		Activity.BERRIES:
			if _walk(resident, BERRY_SITE, step):
				resident.carrying_berries = berries > 0
				berries -= int(resident.carrying_berries)
				if resident.carrying_berries:
					food_identified.emit(resident.display_name, NamedFood.BERRIES)
				resident.activity = Activity.RETURNING
		Activity.TIDE_POOL:
			var destination: Vector2 = TIDE_POOL if exposed(elapsed) else TIDE_LOOKOUT
			if _walk(resident, destination, step):
				_check_pool(resident, step, elapsed)
		Activity.RETURNING:
			if _walk(resident, SITE, step):
				stored_berries += int(resident.carrying_berries)
				if resident.carried_greens > 0.0:
					stored_greens.append(resident.carried_greens)
				resident.carrying_berries = false
				resident.carried_greens = 0.0
				resident.activity = Activity.AT_CAMP
		_:
			_decide_at_camp(resident, step, elapsed)

func _decide_at_camp(resident: Resident, step: float, elapsed: float) -> void:
	if resident.hunger >= MEAL_HUNGER and food > 0:
		if _walk(resident, SITE, step):
			if not stored_greens.is_empty():
				stored_greens.remove_at(stored_greens.find(stored_greens.min()))
			elif stored_berries > 0:
				stored_berries -= 1
			else:
				stored_dried_greens.remove_at(stored_dried_greens.find(stored_dried_greens.min()))
			resident.hunger = maxf(0.0, resident.hunger - MEAL_HUNGER)
		return
	if stored_berries == 0 and berries > 0 and food <= 1:
		resident.activity = Activity.BERRIES
		return
	var arrival: float = elapsed + resident.position.distance_to(TIDE_POOL) / WALK_SPEED
	if not noticed_preservation_problem and resident.tasted_greens and food == 0 and resident.hunger >= MEAL_HUNGER and not exposed(elapsed):
		noticed_preservation_problem = true
		observed.emit("%s went hungry with the pools underwater and wondered how to make the last harvest keep." % resident.display_name)
	var worth_checking: bool = harvest_window(arrival) if resident.knows_tide else food == 0 and resident.hunger >= 0.44
	if elapsed >= resident.next_pool_check and greens > 0 and food < 3 and worth_checking:
		resident.activity = Activity.TIDE_POOL
		return
	_walk(resident, resident.seat, step)

func _check_pool(resident: Resident, step: float, elapsed: float) -> void:
	if not exposed(elapsed):
		if not resident.saw_high_tide:
			observed.emit("%s found the shore greens underwater and turned back hungry." % resident.display_name)
		resident.saw_high_tide = true
		resident.next_pool_check = elapsed + 10.0
		resident.gather_seconds = 0.0
		resident.activity = Activity.RETURNING
		return
	resident.gather_seconds += step
	if resident.gather_seconds < GATHER_SECONDS:
		return
	resident.gather_seconds = 0.0
	resident.activity = Activity.RETURNING
	if greens == 0:
		return
	greens -= 1
	var cycle: int = floori((elapsed + 27.0) / TIDE_PERIOD)
	if not resident.tasted_greens:
		resident.tasted_greens = true
		food_identified.emit(resident.display_name, NamedFood.SHORE_GREENS)
		resident.hunger = maxf(0.0, resident.hunger - 0.29)
		observed.emit("%s tasted the greens exposed between the rocks and felt better." % resident.display_name)
	else:
		resident.carried_greens = GREENS_FRESH_SECONDS
	if not resident.knows_tide and (resident.saw_high_tide or (resident.last_low_cycle >= 0 and resident.last_low_cycle != cycle)):
		resident.knows_tide = true
		observed.emit("%s worked out that they could reach the greens when the sea pulled back. They began timing their trips to the tide." % resident.display_name)
	resident.last_low_cycle = cycle

func _advance_drying(step: float, raining: bool) -> void:
	if drying_batch == null:
		if not raining:
			_start_drying()
		return
	var batch: DryingBatch = drying_batch
	var worker: Resident = residents[batch.worker_index]
	batch.fresh_left = maxf(0.0, batch.fresh_left - step)
	batch.dry_left = maxf(0.0, batch.dry_left - step)
	if batch.stage == DryingBatch.Stage.DRYING:
		if batch.exposure < DRYING_SECONDS and not raining:
			batch.exposure = minf(DRYING_SECONDS, batch.exposure + step)
			if batch.exposure == DRYING_SECONDS and batch.fresh_left > 0.0:
				batch.dry_left = DRIED_GREENS_FRESH_SECONDS
		if batch.exposure < DRYING_SECONDS and batch.fresh_left > 0.0:
			return
		if batch.dry_left <= 0.0:
			drying_batch = null
			observed.emit("%s's greens spoiled on the drying rock before they could be saved." % worker.display_name)
		elif (not batch.trial or batch.fresh_left <= 0.0) and worker.activity == Activity.AT_CAMP and worker.hunger < MEAL_HUNGER:
			batch.stage = DryingBatch.Stage.CHECKING
		return

	worker.previous_position = worker.position
	worker.hunger = minf(1.0, worker.hunger + 0.020 * step)
	var at_camp: bool = batch.stage in [DryingBatch.Stage.COLLECTING, DryingBatch.Stage.RETURNING]
	if not _walk(worker, SITE if at_camp else DRYING_ROCK, step):
		return
	match batch.stage:
		DryingBatch.Stage.COLLECTING:
			if food < 2 or stored_greens.is_empty() or stored_greens.max() < DRYING_SECONDS + 4.0:
				drying_batch = null
				return
			batch.fresh_left = stored_greens.max()
			stored_greens.remove_at(stored_greens.find(batch.fresh_left))
			batch.stage = DryingBatch.Stage.SPREADING
		DryingBatch.Stage.SPREADING:
			batch.stage = DryingBatch.Stage.DRYING
			if batch.trial:
				observed.emit("%s spread one sample thinly on a flat rock and left a fresh sample beside it for comparison." % worker.display_name)
		DryingBatch.Stage.CHECKING:
			if batch.dry_left <= 0.0:
				drying_batch = null
			elif batch.trial:
				worker.knows_drying = true
				food_identified.emit(worker.display_name, NamedFood.DRIED_GREENS)
				drying_batch = null
				observed.emit("%s found the fresh sample spoiled while the dried greens still kept. Tidepool Camp had learned to dry greens." % worker.display_name)
			else:
				batch.stage = DryingBatch.Stage.RETURNING
		DryingBatch.Stage.RETURNING:
			if batch.dry_left > 0.0:
				stored_dried_greens.append(batch.dry_left)
				observed.emit("%s brought dried greens to the food store for the next high tide or a longer trade trip." % worker.display_name)
			drying_batch = null

func _start_drying() -> void:
	if not noticed_preservation_problem or food < 2 or stored_greens.is_empty() or stored_greens.max() < DRYING_SECONDS + 4.0:
		return
	var skilled: bool = false
	for resident: Resident in residents:
		skilled = skilled or resident.knows_drying
	if skilled and stored_dried_greens.size() >= 2:
		return
	for index: int in range(residents.size()):
		var resident: Resident = residents[index]
		if not resident.knows_tide or resident.activity != Activity.AT_CAMP or resident.hunger >= 0.5:
			continue
		if skilled and not resident.knows_drying:
			continue
		drying_batch = DryingBatch.new(index, not skilled)
		return

func try_start_trade(elapsed: float, inland_store: Vector2, birch: Vector2) -> void:
	if trade_resident >= 0 or elapsed < next_trade or food < 2 or wood + kindling >= 2:
		return
	if knows_birch_route and birch_trade_next and stored_dried_greens.is_empty() and drying_batch != null and not drying_batch.trial:
		return
	var visitor: int = -1
	for index: int in range(residents.size()):
		var candidate: Resident = residents[index]
		if not _busy_drying(index) and candidate.knows_tide and candidate.activity == Activity.AT_CAMP and candidate.hunger < 0.48 and candidate.position.distance_to(SITE) <= 3.0:
			visitor = index
			break
	if visitor < 0:
		return
	var walk_seconds: float = residents[visitor].position.distance_to(inland_store) / WALK_SPEED
	var birch_seconds: float = walk_seconds + inland_store.distance_to(birch) / WALK_SPEED
	var dried_freshness: float = 0.0 if stored_dried_greens.is_empty() else stored_dried_greens.max()
	var to_birch: bool = knows_birch_route and birch_trade_next and dried_freshness > birch_seconds + 4.0
	var fresh_freshness: float = 0.0 if stored_greens.is_empty() else stored_greens.max()
	var use_dried: bool = to_birch or (fresh_freshness <= walk_seconds + 4.0 and dried_freshness > walk_seconds + 4.0)
	var portions: Array[float] = stored_dried_greens if use_dried else stored_greens
	var freshness: float = dried_freshness if use_dried else fresh_freshness
	if freshness <= walk_seconds + 4.0:
		return
	portions.remove_at(portions.find(freshness))
	trade_resident = visitor
	trade_greens = freshness
	trade_dried = use_dried
	trade_to_birch = to_birch
	trade_via_home = to_birch
	birch_trade_next = not to_birch
	residents[visitor].activity = Activity.TRADING
	var destination: String = "Birch Camp" if to_birch else "the home camp"
	var goods: String = "dried greens" if use_dried else "shore greens"
	observed.emit("%s set out for %s to offer %s for hearth fuel." % [residents[visitor].display_name, destination, goods])

func advance_trader(step: float, inland_store: Vector2, forest_wood: Vector2, birch: Vector2) -> bool:
	var visitor: Resident = residents[trade_resident]
	visitor.previous_position = visitor.position
	visitor.hunger = minf(1.0, visitor.hunger + 0.0125 * step)
	trade_greens = maxf(0.0, trade_greens - step)
	if trade_greens == 0.0 and not trade_returning:
		begin_trade_return()
		observed.emit("%s turned back when the greens for trade spoiled on the trail." % visitor.display_name)
	if trade_via_home:
		if _walk(visitor, inland_store, step):
			trade_via_home = false
		return false
	var destination: Vector2 = SITE if trade_returning else inland_store
	if trade_forest_pickup:
		destination = forest_wood
	elif trade_to_birch and not trade_returning:
		destination = birch
	return _walk(visitor, destination, step)

func begin_trade_return() -> void:
	trade_via_home = trade_to_birch and not trade_via_home
	trade_returning = true

func finish_trade(elapsed: float) -> void:
	var visitor: Resident = residents[trade_resident]
	if trade_wood or trade_kindling:
		wood += int(trade_wood)
		kindling += int(trade_kindling)
		completed_trades += 1
		completed_dried_trades += int(trade_dried)
		completed_birch_trades += int(trade_to_birch)
		var payment: String = "birch kindling" if trade_kindling else "dry wood"
		observed.emit("%s brought the traded %s back to Tidepool Camp's hearth." % [visitor.display_name, payment])
	elif trade_greens > 0.0:
		var portions: Array[float] = stored_dried_greens if trade_dried else stored_greens
		portions.append(trade_greens)
	visitor.activity = Activity.AT_CAMP
	trade_resident = -1
	trade_returning = false
	trade_greens = 0.0
	trade_wood = false
	trade_kindling = false
	trade_forest_pickup = false
	trade_dried = false
	trade_to_birch = false
	trade_via_home = false
	trade_wait = 0.0
	next_trade = elapsed + 22.0

func _walk(resident: Resident, destination: Vector2, step: float) -> bool:
	resident.position = resident.position.move_toward(destination, WALK_SPEED * step)
	return resident.position.is_equal_approx(destination)
