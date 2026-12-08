extends Node3D

signal updated
signal checkpoint_loaded

const FirstFlame = preload("res://scripts/first_flame_simulation.gd")
const PERSON_COLORS: Array[Color] = [Color("#d59e58"), Color("#6b8fc7"), Color("#b97090")]

class FoodPatchView:
	var label: Label3D
	var portions: Array[Node3D] = []
	var blessing_light: OmniLight3D
	var blessing_fade: Tween

class FoodStoreView:
	var site: Node3D
	var label: Label3D
	var ground: StandardMaterial3D
	var portions: Array[MeshInstance3D] = []

var simulation := FirstFlame.new()

enum TargetKind { PERSON, BIRCH_PERSON, COAST_PERSON, CAMP, LOG, FORAGE, BIRCH_BERRIES, COAST_BERRIES, RIDGE_BERRIES, TIDE_POOL, DRYING_ROCK, ROOTS, STONES, WOOD, PANTRY, CAMP_OBJECT }

class Target:
	var kind: TargetKind
	var index: int
	var position: Vector3
	var radius: float
	var camp: int = -1
	var owner_index: int = -1

	func _init(target_kind: TargetKind, target_index: int, point: Vector3, size: float) -> void:
		kind = target_kind
		index = target_index
		position = point
		radius = size
var _people: Array[Node3D] = []
var _people_labels: Array[Label3D] = []
var _scraper_models: Array[Node3D] = []
var _birch_scraper_models: Array[Node3D] = []
var _birch_tuber: MeshInstance3D
var _birch_whole_sample: MeshInstance3D
var _birch_peeled_sample: MeshInstance3D
var _birch_stored_tuber: MeshInstance3D
var _birch_carried_tubers: Array[MeshInstance3D] = []
var _speech_labels: Dictionary[String, Label3D] = {}
var _name_labels: Dictionary[Label3D, Vector2i] = {}
var _birch_entities: Array[Node3D] = []
var _coast_entities: Array[Node3D] = []
var _clearing_label: Label3D
var _home_carried_kindling: Array[MeshInstance3D] = []
var _home_carried_shore_greens: Array[MeshInstance3D] = []
var _home_kindling_pile: Array[MeshInstance3D] = []
var _trade_kindling_pile: Array[MeshInstance3D] = []
var _dry_pile: Array[MeshInstance3D] = []
var _damp_pile: Array[MeshInstance3D] = []
var _forest_pile: Array[MeshInstance3D] = []
var _food_patches: Array[FoodPatchView] = []
var _open_store: FoodStoreView
var _covered_store: FoodStoreView
var _stored_food_mesh: SphereMesh
var _flame: Node3D
var _embers: MeshInstance3D
var _firelight: OmniLight3D
var _fire_label: Label3D
var _rain: CPUParticles3D
var _bolt: MeshInstance3D
var _bolt_flash: Tween
var _stone_spark: MeshInstance3D
var _stone_flash: Tween
var _shell_label: Label3D
var _shell_pile: Array[MeshInstance3D] = []
var _neighbor_models: Array[Node3D] = []
var _neighbor_portions: Array[MeshInstance3D] = []
var _birch_kindling_pile: Array[MeshInstance3D] = []
var _birch_carried_kindling: Array[MeshInstance3D] = []
var _neighbor_label: Label3D
var _neighbor_flame: MeshInstance3D
var _birch_practice_flame: MeshInstance3D
var _birch_open_sample: MeshInstance3D
var _birch_covered_sample: MeshInstance3D
var _birch_covered_food: MeshInstance3D
var _birch_dried_greens: MeshInstance3D
var _birch_open_store: FoodStoreView
var _tide_bands: Array[MeshInstance3D] = []
var _coastal_people: Array[Node3D] = []
var _coastal_greens: Array[MeshInstance3D] = []
var _coastal_carried_greens: Array[MeshInstance3D] = []
var _coastal_carried_wood: Array[MeshInstance3D] = []
var _coastal_camp_label: Label3D
var _tide_pool_label: Label3D
var _tide_pool_basin: MeshInstance3D
var _coastal_berry: MeshInstance3D
var _coastal_berry_label: Label3D
var _birch_berry_label: Label3D
var _coastal_fire: MeshInstance3D
var _ridge_camp: Node3D
var _ridge_label: Label3D
var _ridge_berry_label: Label3D
var _ridge_berries: Array[MeshInstance3D] = []
var _ridge_roots: Array[MeshInstance3D] = []
var _ridge_root_label: Label3D
var _home_whole_root: MeshInstance3D
var _home_trade_tuber: MeshInstance3D
var _home_root_plant: MeshInstance3D
var _carried_ridge_roots: Array[MeshInstance3D] = []
var _ridge_second_bed: MeshInstance3D
var _ridge_covered_food: Array[MeshInstance3D] = []
var _ridge_open_sample: MeshInstance3D
var _ridge_covered_sample: MeshInstance3D
var _drying_greens: MeshInstance3D
var _fresh_comparison: MeshInstance3D
var _dried_greens_store: Array[MeshInstance3D] = []

@onready var _clock: SimulationClock = %SimulationClock

func pick_target(camera: Camera3D, cursor: Vector2) -> Target:
	var people: Array[Target] = []
	for index: int in _people.size():
		people.append(Target.new(TargetKind.PERSON, index, _people[index].global_position + Vector3.UP * 0.85, 0.72))
		if _scraper_models[index].visible:
			people.append(scraper_target(index))
	for index: int in _neighbor_models.size():
		people.append(Target.new(TargetKind.BIRCH_PERSON, index, _neighbor_models[index].global_position + Vector3.UP * 0.85, 0.72))
		if _birch_scraper_models[index].visible:
			people.append(scraper_target(index, true))
	for index: int in _coastal_people.size():
		people.append(Target.new(TargetKind.COAST_PERSON, index, _coastal_people[index].global_position + Vector3.UP * 0.85, 0.72))
	var person := _closest_target(camera, cursor, people)
	if person != null:
		return person
	var sites: Array[Target] = [
		_site_target(TargetKind.LOG, 0, FirstFlame.BRANCH, 1.65, 0.35),
		_site_target(TargetKind.STONES, 0, FirstFlame.STONE_SITE, 1.4),
		_site_target(TargetKind.STONES, 1, FirstFlame.SHELL_SITE, 0.9),
		_site_target(TargetKind.WOOD, 0, FirstFlame.DRY_STICKS, 1.3),
		_site_target(TargetKind.WOOD, 1, FirstFlame.DAMP_STICKS, 1.3),
		_site_target(TargetKind.WOOD, 2, FirstFlame.FOREST_STICKS, 1.5),
		_site_target(TargetKind.PANTRY, 0, FirstFlame.FOOD_STORE, 1.4),
		_site_target(TargetKind.PANTRY, 1, FirstFlame.OVERHANG_STORE, 1.85, 0.85),
		_site_target(TargetKind.ROOTS, 0, FirstFlame.HOME_ROOT_PATCH, 1.0),
		_site_target(TargetKind.CAMP, FirstFlame.FoodNames.Camp.HOME, Vector2.ZERO, 3.5, 0.0),
	]
	for index: int in simulation.food_sources.size():
		var source := simulation.food_sources[index]
		if source.capacity > 0:
			sites.append(_site_target(TargetKind.FORAGE, index, source.position, 1.85, 0.65))
	if simulation.camp_present(FirstFlame.FoodNames.Camp.BIRCH):
		sites.append(_site_target(TargetKind.CAMP, FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.NEIGHBOR_SITE, 3.6))
		sites.append(_site_target(TargetKind.BIRCH_BERRIES, 0, FirstFlame.NEIGHBOR_PATCH, 1.8))
		sites.append(_camp_object(FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.Topic.OPEN_PILE, FirstFlame.BIRCH_OPEN_STORE, 1.2))
		sites.append(_camp_object(FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.Topic.ROCK_SHELTER, FirstFlame.BIRCH_COVERED_STORE, 1.8))
		sites.append(_camp_object(FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.Topic.BRANCHES, FirstFlame.BIRCH_DEADFALL, 1.5))
		sites.append(_camp_object(FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.Topic.FIRE, FirstFlame.NEIGHBOR_SITE, 0.7, 0.85))
		sites.append(_camp_object(FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.Topic.WOODLAND_TUBER, FirstFlame.BIRCH_TUBER_PATCH, 1.2))
	if simulation.camp_present(FirstFlame.FoodNames.Camp.TIDEPOOL):
		sites.append(_site_target(TargetKind.CAMP, FirstFlame.FoodNames.Camp.TIDEPOOL, FirstFlame.CoastalCamp.SITE, 3.5))
		sites.append(_site_target(TargetKind.COAST_BERRIES, 0, FirstFlame.CoastalCamp.BERRY_SITE, 1.6))
		sites.append(_site_target(TargetKind.DRYING_ROCK, 0, FirstFlame.CoastalCamp.DRYING_ROCK, 1.4))
		sites.append(_camp_object(FirstFlame.FoodNames.Camp.TIDEPOOL, FirstFlame.Topic.FIRE, FirstFlame.CoastalCamp.SITE, 0.7, 0.85))
	sites.append(_site_target(TargetKind.TIDE_POOL, 0, FirstFlame.CoastalCamp.TIDE_POOL, 1.7))
	if simulation.ridge.founded():
		sites.append(_site_target(TargetKind.CAMP, FirstFlame.FoodNames.Camp.RIDGE, FirstFlame.RidgeSettlement.SITE, 3.2))
		sites.append(_site_target(TargetKind.RIDGE_BERRIES, 0, FirstFlame.RidgeSettlement.PATCH, 1.8))
		sites.append(_site_target(TargetKind.ROOTS, 1, FirstFlame.RidgeSettlement.ROOT_PATCH, 1.8))
		sites.append(_site_target(TargetKind.STONES, 2, FirstFlame.RidgeSettlement.LOOSE_STONE, 1.2))
		sites.append(_site_target(TargetKind.WOOD, 3, FirstFlame.RidgeSettlement.FIBER_PATCH, 1.2))
		sites.append(_site_target(TargetKind.WOOD, 4, FirstFlame.RidgeSettlement.HANDLE_SITE, 1.1))
		sites.append(_camp_object(FirstFlame.FoodNames.Camp.RIDGE, FirstFlame.Topic.ROCK_SHELTER, FirstFlame.RidgeSettlement.COVER, 1.4))
		sites.append(_camp_object(FirstFlame.FoodNames.Camp.RIDGE, FirstFlame.Topic.SLEEPING_MAT, FirstFlame.RidgeSettlement.SITE + Vector2(1.0, 1.4), 0.8))
		sites.append(_camp_object(FirstFlame.FoodNames.Camp.RIDGE, FirstFlame.Topic.OPEN_PILE, FirstFlame.RidgeSettlement.SITE, 0.8, 0.15))
	return _closest_target(camera, cursor, sites)

func scraper_target(index: int, birch: bool = false) -> Target:
	var model: Node3D = _birch_scraper_models[index] if birch else _scraper_models[index]
	var target := Target.new(TargetKind.CAMP_OBJECT, FirstFlame.Topic.HANDLED_SCRAPER, model.global_position, 0.25)
	target.camp = FirstFlame.FoodNames.Camp.BIRCH if birch else simulation.resident_camp(index)
	target.owner_index = index
	return target

func _camp_object(camp: int, topic: int, point: Vector2, radius: float, height: float = 0.5) -> Target:
	var target := _site_target(TargetKind.CAMP_OBJECT, topic, point, radius, height)
	target.camp = camp
	return target

func _site_target(kind: TargetKind, index: int, point: Vector2, radius: float, height: float = 0.5) -> Target:
	return Target.new(kind, index, _on_ground(point) + Vector3.UP * height, radius)

func _closest_target(camera: Camera3D, cursor: Vector2, targets: Array[Target]) -> Target:
	var best: Target
	var best_distance: float = INF
	for target: Target in targets:
		if camera.is_position_behind(target.position):
			continue
		var center: Vector2 = camera.unproject_position(target.position)
		var edge: Vector3 = target.position + camera.global_basis.x * target.radius
		var radius: float = clampf(center.distance_to(camera.unproject_position(edge)), 7.0, 90.0)
		var distance: float = center.distance_to(cursor)
		if distance <= radius and distance < best_distance:
			best = target
			best_distance = distance
	return best

func _ready() -> void:
	_build_forest_edge()
	_build_coast()
	_build_branch()
	_clearing_label = _label(self, "", 3.0, Color("#d3ebe0"))
	_build_stone_site()
	_build_shell_site()
	_build_stick_pile(FirstFlame.DRY_STICKS, simulation.dry_sticks, Color("#bf955d"), FirstFlame.Topic.DRY_STICKS, _dry_pile)
	_build_stick_pile(FirstFlame.DAMP_STICKS, simulation.damp_sticks, Color("#64665a"), FirstFlame.Topic.DAMP_STICKS, _damp_pile)
	_build_stick_pile(FirstFlame.FOREST_STICKS, simulation.forest_sticks, Color("#bc9559"), FirstFlame.Topic.BRANCHES, _forest_pile)
	_build_food_patches()
	var root_patch := Node3D.new()
	add_child(root_patch)
	root_patch.position = _on_ground(FirstFlame.HOME_ROOT_PATCH)
	_home_root_plant = _mesh(root_patch, _round_mesh(0.23, 0.37), Color("#bd9568"), Vector3(0.0, 0.15, 0.0))
	_mesh(_home_root_plant, _round_mesh(0.25, 0.41), Color("#51734b"), Vector3(0.0, 0.25, 0.0))
	_build_people()
	_build_neighbor_camp()
	_build_coastal_camp()
	_build_ridge_camp()
	_build_rain()
	_refresh()
	_clock.tick_advanced.connect(_on_tick)
	_clock.speed_changed.connect(_on_speed_changed)

func _process(_delta: float) -> void:
	for index: int in range(_people.size()):
		var resident := simulation.residents[index]
		var position_2d: Vector2 = resident.previous_position.lerp(resident.position, _clock.tick_fraction)
		_people[index].position = _on_ground(position_2d)
	for index: int in range(_neighbor_models.size()):
		var host := simulation.neighbor.residents[index]
		_neighbor_models[index].position = _on_ground(host.previous_position.lerp(host.position, _clock.tick_fraction))
	for index: int in range(_coastal_people.size()):
		var resident := simulation.coastal_camp.residents[index]
		_coastal_people[index].position = _on_ground(resident.previous_position.lerp(resident.position, _clock.tick_fraction))

func restore_checkpoint(restored: FirstFlame, clock_state: Dictionary) -> void:
	simulation = restored
	if _bolt_flash != null:
		_bolt_flash.kill()
	if _stone_flash != null:
		_stone_flash.kill()
	_bolt.hide()
	_stone_spark.hide()
	for patch: FoodPatchView in _food_patches:
		if patch.blessing_fade != null:
			patch.blessing_fade.kill()
		patch.blessing_light.light_energy = 0.0
	_clock.restore_checkpoint(clock_state)
	checkpoint_loaded.emit()
	_refresh()

func call_lightning() -> void:
	if simulation.call_lightning():
		_flash_lightning()
		_refresh()

func whisper(index: int) -> void:
	if simulation.whisper(index):
		updated.emit()

func renew_food(index: int) -> void:
	if not simulation.renew_food(index):
		return
	var patch: FoodPatchView = _food_patches[index]
	if patch.blessing_fade != null:
		patch.blessing_fade.kill()
	patch.blessing_light.light_energy = 3.1
	patch.blessing_fade = create_tween()
	patch.blessing_fade.tween_property(patch.blessing_light, "light_energy", 0.0, 0.85)
	_refresh()

func _on_tick(_tick: int, step: float) -> void:
	var old_strikes: int = simulation.lightning_strikes
	var old_sparks: int = simulation.stone_sparks
	simulation.advance(step)
	if simulation.lightning_strikes > old_strikes:
		_flash_lightning()
	if simulation.stone_sparks > old_sparks:
		_flash_stones()
	_refresh()

func _on_speed_changed(speed: float) -> void:
	_rain.speed_scale = speed

func _refresh() -> void:
	_birch_tuber.visible = simulation.neighbor.tuber_regrow_left <= 0.0
	var tuber_comparison := simulation.neighbor.tuber_comparison
	_birch_whole_sample.visible = tuber_comparison != null
	_birch_peeled_sample.visible = tuber_comparison != null
	_birch_stored_tuber.visible = simulation.neighbor.whole_tuber_left > 0.0
	if tuber_comparison != null:
		var peeled_material := _birch_peeled_sample.material_override as StandardMaterial3D
		peeled_material.albedo_color = Color("#635546") if tuber_comparison.peeled_left == 0.0 else Color("#dec494")
	for index: int in _birch_scraper_models.size():
		var host := simulation.neighbor.residents[index]
		_birch_scraper_models[index].visible = host.knows_scraper
		var journey := simulation.active_visit
		var carries_trade_tuber: bool = journey != null and journey.from_birch and journey.traveler_index == index and journey.whole_tuber_left > 0.0
		_birch_carried_tubers[index].visible = host.tuber_freshness > 0.0 or carries_trade_tuber
	for entity: Node3D in _birch_entities:
		entity.visible = simulation.camp_present(FirstFlame.FoodNames.Camp.BIRCH)
	for entity: Node3D in _coast_entities:
		entity.visible = simulation.camp_present(FirstFlame.FoodNames.Camp.TIDEPOOL)
	_clearing_label.text = _camp_caption(FirstFlame.FoodNames.Camp.HOME)
	for label: Label3D in _name_labels:
		var subject: Vector2i = _name_labels[label]
		label.text = simulation.topic_translation(subject.x, subject.y)
	for person: String in _speech_labels:
		var label: Label3D = _speech_labels[person]
		var bubble: Dictionary = simulation.speech_bubbles.get(person, {})
		label.visible = simulation.elapsed < bubble.get("until", 0.0)
		if label.visible:
			label.text = bubble["text"]
	_refresh_coastal_camp()
	_ridge_camp.visible = simulation.ridge.founded()
	if _ridge_camp.visible:
		_ridge_label.text = _camp_caption(FirstFlame.FoodNames.Camp.RIDGE, "%d people · %d food" % [1 + int(simulation.ridge.newcomer.arrived()), simulation.ridge.food])
		_ridge_berry_label.text = simulation.food_display_name(FirstFlame.FoodNames.Camp.RIDGE, FirstFlame.RED_BERRY_SOURCE_INDEX)
		_ridge_root_label.text = simulation.food_display_name(FirstFlame.FoodNames.Camp.RIDGE, simulation.ridge_root_source_index)
		_ridge_second_bed.visible = simulation.ridge.newcomer.arrived()
		for index: int in range(_ridge_covered_food.size()):
			_ridge_covered_food[index].visible = index < simulation.ridge.covered_food.size()
		var lesson := simulation.ridge.storage_instruction
		_ridge_open_sample.visible = lesson != null and lesson.stage >= FirstFlame.RidgeSettlement.StorageInstruction.Stage.LEAVE_COVER
		_ridge_covered_sample.visible = lesson != null and lesson.stage >= FirstFlame.RidgeSettlement.StorageInstruction.Stage.AGING
		if _ridge_open_sample.visible:
			var sample_material := _ridge_open_sample.material_override as StandardMaterial3D
			sample_material.albedo_color = Color("#806451") if lesson.open_left <= 0.0 else FirstFlame.RED_BERRY_COLOR
	for index: int in range(_ridge_berries.size()):
		_ridge_berries[index].visible = index < simulation.ridge.berries
	for index: int in range(_ridge_roots.size()):
		_ridge_roots[index].visible = index < simulation.ridge.roots
	_home_whole_root.visible = simulation.ridge.home_root_left > 0.0
	_home_trade_tuber.visible = simulation.home_birch_tuber_left > 0.0
	_home_root_plant.visible = simulation.elapsed >= simulation.next_home_root
	_neighbor_label.text = _camp_caption(FirstFlame.FoodNames.Camp.BIRCH, "%d food · %d wood" % [simulation.neighbor.food, simulation.birch_sticks])
	_neighbor_flame.visible = simulation.birch_fuel > 0.0
	_birch_practice_flame.visible = simulation.elapsed < simulation.birch_practice_flame_until
	var trial := simulation.birch_storage_trial
	_birch_open_sample.visible = trial != null and trial.stage >= FirstFlame.BirchStorageTrial.Stage.SHELTER
	_birch_covered_sample.visible = trial != null and trial.stage >= FirstFlame.BirchStorageTrial.Stage.WAITING
	var sample_stale: bool = trial != null and simulation.elapsed - trial.sampled_at >= FirstFlame.BIRCH_OPEN_FRESH_SECONDS
	var sample_material := _birch_open_sample.material_override as StandardMaterial3D
	sample_material.albedo_color = Color("#806451") if sample_stale else FirstFlame.RED_BERRY_COLOR
	_birch_covered_food.visible = simulation.neighbor.covered_food_freshness > 0.0
	_birch_dried_greens.visible = simulation.neighbor.dried_greens_freshness > 0.0
	_birch_open_store.label.text = _topic_caption(FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.Topic.OPEN_PILE, "%d food" % (simulation.neighbor.food - int(_birch_covered_food.visible) - int(_birch_dried_greens.visible)))
	for index: int in range(_neighbor_portions.size()):
		_neighbor_portions[index].visible = index < simulation.neighbor.berries
	for index: int in range(_birch_kindling_pile.size()):
		_birch_kindling_pile[index].visible = index < simulation.birch_kindling_stock
	var kindling_work := simulation.birch_kindling_work
	var visit := simulation.active_visit
	for index: int in range(_birch_carried_kindling.size()):
		var gathering: bool = kindling_work != null and kindling_work.worker_index == index and kindling_work.stage != FirstFlame.BirchKindlingWork.Stage.SEARCHING
		var trading: bool = visit != null and visit.from_birch and visit.traveler_index == index and (visit.carries_kindling or visit.tuber_payment_wood)
		_birch_carried_kindling[index].visible = gathering or trading
	for index: int in range(_home_kindling_pile.size()):
		_home_kindling_pile[index].visible = index < simulation.home_kindling
		_trade_kindling_pile[index].visible = index < simulation.home_unpacked_kindling
	_flame.visible = simulation.fire == FirstFlame.Fire.BURNING
	_embers.visible = simulation.fire == FirstFlame.Fire.EMBERS
	_rain.emitting = simulation.raining
	var burn: float = simulation.fuel / FirstFlame.MAX_FUEL
	_flame.scale = Vector3(1.0, lerpf(0.38, 1.25, burn), 1.0)
	_firelight.light_energy = lerpf(0.8, 2.4, burn) if _flame.visible else (0.3 if _embers.visible else 0.0)
	var fire_topic: int = FirstFlame.Topic.LOG if simulation.fire == FirstFlame.Fire.COLD else FirstFlame.Topic.FIRE
	_fire_label.text = simulation.topic_translation(FirstFlame.FoodNames.Camp.HOME, fire_topic)
	for index: int in range(_dry_pile.size()):
		_dry_pile[index].visible = index < simulation.dry_sticks
	for index: int in range(_damp_pile.size()):
		_damp_pile[index].visible = index < simulation.damp_sticks
	for index: int in range(_forest_pile.size()):
		_forest_pile[index].visible = index < simulation.forest_sticks
	_refresh_food_store(_open_store, FirstFlame.FoodStorage.OPEN_GROUND)
	_refresh_food_store(_covered_store, FirstFlame.FoodStorage.OVERHANG)
	_shell_label.visible = simulation.coast_reported
	_shell_label.text = _topic_caption(FirstFlame.FoodNames.Camp.HOME, simulation.coconut_source_index, "%d whole" % simulation.unopened_coconuts)
	for index: int in range(_shell_pile.size()):
		_shell_pile[index].visible = index < simulation.unopened_coconuts
	for index: int in range(_food_patches.size()):
		var patch: FoodPatchView = _food_patches[index]
		var source := simulation.food_sources[index]
		var name_: String = simulation.food_display_name(FirstFlame.FoodNames.Camp.HOME, index)
		var stock: String = "%d/%d" % [source.portions, source.capacity]
		patch.label.text = stock if name_.is_empty() else "%s · %s" % [name_, stock]
		if source.leaf_shape != FirstFlame.LeafShape.NONE:
			patch.label.text += "\n" + source.leaf_description()
		for portion: int in range(patch.portions.size()):
			patch.portions[portion].visible = portion < source.portions
	for index: int in range(_people.size()):
		var resident := simulation.residents[index]
		var carrying_root: bool = resident.task == FirstFlame.Task.PREPARING_HOME_ROOT
		_scraper_models[index].visible = simulation.resident_has_proven_scraper(index)
		if resident.task == FirstFlame.Task.RIDGE_SETTLER:
			carrying_root = simulation._ridge_member(index).root_left > 0.0
		_carried_ridge_roots[index].visible = carrying_root
		var sick: bool = resident.task == FirstFlame.Task.RECOVERING
		_home_carried_kindling[index].visible = resident.carrying_ignition_kindling or resident.task == FirstFlame.Task.STORING_KINDLING
		_home_carried_shore_greens[index].visible = resident.carried_shore_greens > 0.0
		_people[index].scale.y = 0.75 if sick else 1.0
		var label: Label3D = _people_labels[index]
		label.text = resident.display_name
		label.modulate = Color.WHITE
		if sick:
			label.text += "\nRecovering"
			label.modulate = Color("#ffc6a2")
		elif resident.task == FirstFlame.Task.FOLLOWING_FORAGER:
			label.text += "\nLearning"
			label.modulate = Color("#cbe8ab")
		elif resident.task == FirstFlame.Task.SHOWING_DRY_STORAGE or resident.task == FirstFlame.Task.JOINING_STORAGE_LESSON:
			if resident.task == FirstFlame.Task.SHOWING_DRY_STORAGE:
				label.text += "\nLeading storage lesson"
			elif resident.storage_lesson_progress > 0.0:
				label.text += "\nTalking about storage"
			else:
				label.text += "\nFollowing the guide"
			label.modulate = Color("#cbe8ab")
		elif resident.task == FirstFlame.Task.TRYING_TO_IGNITE:
			label.text += "\nTrying birch kindling" if resident.carrying_ignition_kindling else "\nTrying a spark"
			label.modulate = Color("#f3ca8c")
		elif resident.task == FirstFlame.Task.RIDGE_SETTLER:
			label.text += "\n" + simulation.ridge_activity(index)
			label.modulate = Color("#d3c5ee")
		elif resident.task == FirstFlame.Task.SCOUTING or resident.task == FirstFlame.Task.FETCHING_COCONUTS:
			label.text += "\nScouting"
			label.modulate = Color("#b4e1ea")
		elif resident.carried_coconuts > 0:
			label.text += "\nCarrying coconuts"
			label.modulate = Color("#f3ca8c")
		elif resident.carried_shore_greens > 0.0:
			label.text += "\nCarrying shore greens"
			label.modulate = Color("#b9e1bc")
	updated.emit()

func _refresh_coastal_camp() -> void:
	var camp := simulation.coastal_camp
	var tide_low: bool = camp.exposed(simulation.elapsed)
	var phase: float = camp.tide_phase(simulation.elapsed)
	var offset: float = -3.38 + 1.7 * cos(TAU * (phase - 13.0) / FirstFlame.CoastalCamp.TIDE_PERIOD)
	for band: MeshInstance3D in _tide_bands:
		band.position.x = offset
	_coastal_camp_label.text = _camp_caption(FirstFlame.FoodNames.Camp.TIDEPOOL, "%d food · %d fuel" % [camp.food, camp.wood + camp.kindling])
	var batch := camp.drying_batch
	var on_rock: bool = batch != null and batch.stage in [FirstFlame.CoastalCamp.DryingBatch.Stage.DRYING, FirstFlame.CoastalCamp.DryingBatch.Stage.CHECKING]
	_drying_greens.visible = on_rock
	_fresh_comparison.visible = on_rock and batch.trial
	if on_rock:
		var drying_material := _drying_greens.material_override as StandardMaterial3D
		drying_material.albedo_color = Color("#967d56") if batch.dry_left > 0.0 else Color("#71955f")
		var comparison_material := _fresh_comparison.material_override as StandardMaterial3D
		comparison_material.albedo_color = Color("#695f44") if batch.fresh_left <= 0.0 else Color("#71955f")
	for index: int in range(_dried_greens_store.size()):
		_dried_greens_store[index].visible = index < camp.stored_dried_greens.size()
	_tide_pool_label.text = _topic_caption(FirstFlame.FoodNames.Camp.TIDEPOOL, FirstFlame.Topic.TIDE_POOL, "Exposed" if tide_low else "Covered")
	_tide_pool_basin.visible = tide_low
	_coastal_fire.visible = camp.hearth_fuel > 0.0
	_coastal_berry.visible = camp.berries > 0
	_coastal_berry_label.text = simulation.food_display_name(FirstFlame.FoodNames.Camp.TIDEPOOL, FirstFlame.RED_BERRY_SOURCE_INDEX)
	_birch_berry_label.text = simulation.food_display_name(FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.RED_BERRY_SOURCE_INDEX)
	var shore_word: String = simulation.topic_translation(FirstFlame.FoodNames.Camp.TIDEPOOL, simulation.shore_greens_source_index)
	if not shore_word.is_empty():
		_tide_pool_label.text += "\n" + shore_word
	for index: int in range(_coastal_greens.size()):
		_coastal_greens[index].visible = tide_low and index < camp.greens
	for index: int in range(_coastal_people.size()):
		var resident := camp.residents[index]
		var trader: bool = camp.trade_resident == index
		var carrying_batch: bool = batch != null and batch.worker_index == index and batch.stage in [FirstFlame.CoastalCamp.DryingBatch.Stage.SPREADING, FirstFlame.CoastalCamp.DryingBatch.Stage.RETURNING]
		_coastal_carried_greens[index].visible = resident.carried_greens > 0.0 or carrying_batch or (trader and camp.trade_greens > 0.0)
		_coastal_carried_wood[index].visible = trader and (camp.trade_wood or camp.trade_kindling)

func _refresh_food_store(store: FoodStoreView, storage: FirstFlame.FoodStorage) -> void:
	var indices := PackedInt32Array()
	for index: int in range(simulation.food_pile.size()):
		if simulation.food_pile[index].storage == storage:
			indices.append(index)
	var usable: int = simulation.usable_food_at(storage)
	var spoiled: int = indices.size() - usable
	var under_cover: bool = storage == FirstFlame.FoodStorage.OVERHANG
	var topic: int = FirstFlame.Topic.ROCK_SHELTER if under_cover else FirstFlame.Topic.OPEN_PILE
	store.label.text = _topic_caption(FirstFlame.FoodNames.Camp.HOME, topic, "%d stored" % usable)
	if spoiled > 0:
		store.label.text += " · %d spoiled" % spoiled
	var damp: bool = not under_cover and simulation.damp_ground_seconds > 0.0
	if damp:
		store.label.text += "\nDamp ground"
	store.ground.albedo_color = Color("#554538") if damp else Color("#9c8058")

	while store.portions.size() < indices.size():
		var index: int = store.portions.size()
		var column: int = index % 3
		var row: int = floori(float(index) / 3.0)
		var spot := Vector3(column * 0.28 - 0.28, 0.13, row * 0.26 - 0.16)
		store.portions.append(_mesh(store.site, _stored_food_mesh, Color.WHITE, spot))
	for index: int in range(store.portions.size()):
		var item: MeshInstance3D = store.portions[index]
		item.visible = index < indices.size()
		if not item.visible:
			continue
		var portion := simulation.food_pile[indices[index]]
		var color: Color = simulation.food_sources[portion.source_index].color
		if portion.freshness_left <= 0.0:
			color = Color("#594f50")
		elif portion.freshness_left <= FirstFlame.GOING_SOFT_SECONDS:
			color = color.lerp(Color("#8c7358"), 0.55)
		var material := item.material_override as StandardMaterial3D
		material.albedo_color = color

func _build_branch() -> void:
	var site := Node3D.new()
	site.position = _on_ground(FirstFlame.BRANCH)
	add_child(site)
	var bark := BoxMesh.new()
	bark.size = Vector3(1.9, 0.26, 0.3)
	_mesh(site, bark, Color("#5e402e"), Vector3(0.0, 0.13, 0.0)).rotation.y = 0.28
	var kindling_spot := Node3D.new()
	kindling_spot.position = _on_ground(FirstFlame.HOME_KINDLING_STORE)
	add_child(kindling_spot)
	var bundle := _round_mesh(0.22, 0.24)
	for index: int in range(FirstFlame.HOME_KINDLING_CAPACITY):
		var x: float = (index - 0.5) * 0.50
		_home_kindling_pile.append(_mesh(kindling_spot, bundle, Color("#e3c790"), Vector3(x, 0.14, 0.0)))
	_fire_label = _label(site, "", 2.7, Color("#f3ca8c"))

	_flame = Node3D.new()
	site.add_child(_flame)
	_mesh(_flame, _cone(0.55, 1.45), Color("#ff963d"), Vector3(0.0, 0.83, 0.0), true)
	_mesh(_flame, _cone(0.32, 1.0), Color("#ffe39a"), Vector3(0.06, 0.68, 0.08), true)
	_embers = _mesh(site, _cone(0.56, 0.18), Color("#e66d39"), Vector3(0.0, 0.16, 0.0), true)
	_firelight = OmniLight3D.new()
	_firelight.position.y = 1.25
	_firelight.light_color = Color("#ffb369")
	_firelight.omni_range = 10.0
	site.add_child(_firelight)

	var streak := BoxMesh.new()
	streak.size = Vector3(0.16, 11.0, 0.16)
	_bolt = _mesh(site, streak, Color("#ddecff"), Vector3(0.6, 5.5, 0.0), true)
	_bolt.rotation.z = -0.1
	_bolt.visible = false

func _flash_lightning() -> void:
	if _bolt_flash != null:
		_bolt_flash.kill()
	_bolt.show()
	_bolt_flash = create_tween()
	_bolt_flash.tween_interval(0.18)
	_bolt_flash.tween_callback(_bolt.hide)

func _build_stone_site() -> void:
	var site := Node3D.new()
	site.position = _on_ground(FirstFlame.STONE_SITE)
	add_child(site)
	_name_labels[_label(site, "", 1.55, Color("#ebe1cd"))] = Vector2i(FirstFlame.FoodNames.Camp.HOME, FirstFlame.Topic.STONES)
	var stone := _round_mesh(0.48, 0.45)
	for index: int in range(6):
		var angle: float = TAU * index / 6.0
		var point := Vector3(cos(angle) * 0.78, 0.18, sin(angle) * 0.78)
		var tint := Color("#948678") if index % 2 == 0 else Color("#696568")
		_mesh(site, stone, tint, point).scale = Vector3(1.0, 0.9, 0.78)
	_stone_spark = _mesh(site, _round_mesh(0.16, 0.29), Color("#fff3ae"), Vector3(0.0, 1.1, 0.0), true)
	_stone_spark.hide()

func _build_shell_site() -> void:
	var site := Node3D.new()
	site.position = _on_ground(FirstFlame.SHELL_SITE)
	add_child(site)
	_shell_label = _label(site, "", 1.07, Color("#f3ca8c"))
	var coconut := _round_mesh(0.25, 0.43)
	for direction: float in [-1.0, 1.0]:
		_shell_pile.append(_mesh(site, coconut, Color("#845c43"), Vector3(direction * 0.31, 0.23, 0.0)))

func _flash_stones() -> void:
	if _stone_flash != null:
		_stone_flash.kill()
	_stone_spark.show()
	_stone_flash = create_tween()
	_stone_flash.tween_interval(0.32)
	_stone_flash.tween_callback(_stone_spark.hide)

func _build_stick_pile(location: Vector2, count: int, color: Color, topic: int, models: Array[MeshInstance3D]) -> void:
	var pile := Node3D.new()
	pile.position = _on_ground(location)
	add_child(pile)
	_name_labels[_label(pile, "", 1.15, Color.WHITE)] = Vector2i(FirstFlame.FoodNames.Camp.HOME, topic)
	var stick := BoxMesh.new()
	stick.size = Vector3(0.8, 0.11, 0.14)
	for index: int in range(count):
		var at := Vector3(float(index % 3) * 0.27 - 0.27, 0.08, float(index) * 0.18 - 0.45)
		var model := _mesh(pile, stick, color, at)
		model.rotation.y = 0.12 * index
		models.append(model)

func _build_people() -> void:
	for index: int in range(simulation.residents.size()):
		var resident := simulation.residents[index]
		var person := _make_person(resident.position, PERSON_COLORS[index])
		_people_labels.append(_label(person, resident.display_name, 2.04, Color.WHITE))
		_add_speech_label(person, resident.display_name)
		_people.append(person)
		_scraper_models.append(_make_carried_scraper(person))
		_carried_ridge_roots.append(_mesh(person, _round_mesh(0.14, 0.36), Color("#bd9568"), Vector3(-0.3, 0.8, 0.18)))
		_home_carried_kindling.append(_mesh(person, _round_mesh(0.23, 0.3), Color("#e3c790"), Vector3(0.28, 0.77, -0.28)))
		_home_carried_shore_greens.append(_mesh(person, _round_mesh(0.24, 0.25), Color("#6da574"), Vector3(0.28, 0.77, -0.28)))

func _make_carried_scraper(person: Node3D) -> Node3D:
	var tool := Node3D.new()
	person.add_child(tool)
	tool.position = Vector3(0.37, 0.57, 0.15)
	tool.rotation.z = -0.36
	var handle := BoxMesh.new()
	handle.size = Vector3(0.095, 0.36, 0.095)
	_mesh(tool, handle, Color("#905d39"), Vector3(0, -0.05, 0))
	_mesh(tool, _round_mesh(0.09, 0.12), Color("#b6b2a4"), Vector3(0, 0.13, 0.02)).scale.z = 0.5
	tool.hide()
	return tool

func _make_person(position_2d: Vector2, tint: Color) -> Node3D:
	var body := CapsuleMesh.new()
	body.radius = 0.3
	body.height = 1.06
	var head := SphereMesh.new()
	head.radius = 0.23
	head.height = 0.46
	var person := Node3D.new()
	add_child(person)
	person.position = _on_ground(position_2d)
	_mesh(person, body, tint, Vector3(0, 0.57, 0))
	_mesh(person, head, Color("#b98160"), Vector3(0, 1.28, 0))
	return person

func _build_neighbor_camp() -> void:
	var first_child: int = get_child_count()
	var camp := Node3D.new()
	add_child(camp)
	camp.position = _on_ground(FirstFlame.NEIGHBOR_SITE)
	var clearing := CylinderMesh.new()
	clearing.top_radius = 4.2
	clearing.bottom_radius = 4.2
	clearing.height = 0.04
	_mesh(camp, clearing, Color("#90865b"), Vector3(0, 0.024, 0))
	_neighbor_label = _label(camp, "", 2.8, Color("#c8ebe0"))
	_neighbor_flame = _mesh(camp, _cone(0.38, 0.82), Color("#ffae5d"), Vector3(0.0, 0.52, 0.0), true)
	_birch_practice_flame = _mesh(camp, _cone(0.23, 0.48), Color("#ffae5d"), Vector3(0.0, 0.3, 1.4), true)
	_birch_open_store = _build_food_store(FirstFlame.BIRCH_OPEN_STORE, 1.45)
	var tuber_mesh := _round_mesh(0.16, 0.29)
	_birch_whole_sample = _mesh(_birch_open_store.site, tuber_mesh, Color("#927052"), Vector3(-0.68, 0.15, 0.52))
	_birch_peeled_sample = _mesh(_birch_open_store.site, tuber_mesh, Color("#dec494"), Vector3(-0.27, 0.15, 0.52))
	_birch_stored_tuber = _mesh(_birch_open_store.site, tuber_mesh, Color("#927052"), Vector3(-0.68, 0.15, 0.52))
	var covered := _build_food_store(FirstFlame.BIRCH_COVERED_STORE, 2.6)
	_name_labels[covered.label] = Vector2i(FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.Topic.ROCK_SHELTER)
	_build_overhang(covered.site)
	var sample := _round_mesh(0.15, 0.24)
	_birch_open_sample = _mesh(_birch_open_store.site, sample, FirstFlame.RED_BERRY_COLOR, Vector3(0.27, 0.14, 0.18))
	_birch_covered_sample = _mesh(covered.site, sample, FirstFlame.RED_BERRY_COLOR, Vector3(-0.28, 0.14, 0.14))
	_birch_covered_food = _mesh(covered.site, _round_mesh(0.21, 0.32), FirstFlame.RED_BERRY_COLOR, Vector3(0.24, 0.18, 0.14))
	_birch_dried_greens = _mesh(covered.site, _round_mesh(0.23, 0.21), Color("#967d56"), Vector3(-0.24, 0.13, 0.46))
	var camp_stone := _round_mesh(0.32, 0.34)
	for index: int in range(7):
		var angle: float = TAU * index / 7.0
		_mesh(camp, camp_stone, Color("#766f64"), Vector3(cos(angle) * 0.8, 0.19, sin(angle) * 0.8))
	var patch := Node3D.new()
	add_child(patch)
	patch.position = _on_ground(FirstFlame.NEIGHBOR_PATCH)
	var berry := _round_mesh(0.23, 0.38)
	var bush := _round_mesh(0.94, 1.05)
	for index: int in range(FirstFlame.NeighborCamp.BERRY_CAPACITY):
		var x: float = (index - 0.5) * 1.25
		_mesh(patch, bush, Color("#4e7652"), Vector3(x, 0.52, 0))
		_neighbor_portions.append(_mesh(patch, berry, FirstFlame.RED_BERRY_COLOR, Vector3(x, 1.03, 0.2)))
	_birch_berry_label = _label(patch, "Birch Camp berries", 2.0, Color("#c8ebe0"))
	_build_birch_deadfall()
	var tuber_patch := Node3D.new()
	add_child(tuber_patch)
	tuber_patch.position = _on_ground(FirstFlame.BIRCH_TUBER_PATCH)
	_mesh(tuber_patch, _round_mesh(0.52, 0.12), Color("#725746"), Vector3(0, 0.04, 0))
	_birch_tuber = _mesh(tuber_patch, _round_mesh(0.22, 0.32), Color("#927052"), Vector3(0, 0.14, 0))
	_mesh(_birch_tuber, _round_mesh(0.28, 0.22), Color("#687a42"), Vector3(0, 0.2, 0))
	for index: int in range(first_child, get_child_count()):
		_birch_entities.append(get_child(index) as Node3D)
	for host in simulation.neighbor.residents:
		var person := _make_person(host.position, Color("#77a798"))
		_neighbor_models.append(person)
		_birch_scraper_models.append(_make_carried_scraper(person))
		_birch_carried_tubers.append(_mesh(person, _round_mesh(0.14, 0.26), Color("#927052"), Vector3(-0.3, 0.8, 0.18)))
		_birch_carried_kindling.append(_mesh(person, _round_mesh(0.23, 0.3), Color("#e3c790"), Vector3(0.28, 0.77, -0.28)))
		_label(person, host.display_name, 2.04, Color("#c8ebe0"))
		_add_speech_label(person, host.display_name)

func _build_birch_deadfall() -> void:
	var site := Node3D.new()
	add_child(site)
	site.position = _on_ground(FirstFlame.BIRCH_DEADFALL)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.34
	trunk.bottom_radius = 0.48
	trunk.height = 3.8
	var fallen_birch := _mesh(site, trunk, Color("#c6beaa"), Vector3(0, 0.48, -0.6))
	fallen_birch.rotation.z = PI * 0.5
	var seam := BoxMesh.new()
	seam.size = Vector3(0.28, 0.11, 0.44)
	for x: float in [-1.26, -0.53, 0.25, 1.2]:
		_mesh(site, seam, Color("#625b51"), Vector3(x, 0.85, -0.5))
	var bundle := _round_mesh(0.26, 0.27)
	for index: int in range(FirstFlame.BIRCH_KINDLING_CAPACITY):
		var x: float = (index - 0.5) * 0.78
		_birch_kindling_pile.append(_mesh(site, bundle, Color("#e3c790"), Vector3(x, 0.16, 0.25)))
	_name_labels[_label(site, "", 1.9, Color("#c8ebe0"))] = Vector2i(FirstFlame.FoodNames.Camp.BIRCH, FirstFlame.Topic.BRANCHES)

func _build_food_patches() -> void:
	_stored_food_mesh = _round_mesh(0.14, 0.23)
	_open_store = _build_food_store(FirstFlame.FOOD_STORE, 1.45)
	_home_whole_root = _mesh(_open_store.site, _round_mesh(0.16, 0.36), Color("#bd9568"), Vector3(-0.45, 0.17, 0.3))
	_home_whole_root.rotation.z = 1.18
	_home_trade_tuber = _mesh(_open_store.site, _round_mesh(0.16, 0.31), Color("#927052"), Vector3(-0.6, 0.16, 0.57))
	_covered_store = _build_food_store(FirstFlame.OVERHANG_STORE, 3.1)
	_build_overhang(_covered_store.site)
	var bundle := _round_mesh(0.22, 0.24)
	for index: int in range(FirstFlame.HOME_KINDLING_CAPACITY):
		var x: float = (index - 0.5) * 0.5
		_trade_kindling_pile.append(_mesh(_open_store.site, bundle, Color("#e3c790"), Vector3(x, 0.14, 0.98)))

	var berry := _round_mesh(0.2, 0.37)
	var coconut := _round_mesh(0.29, 0.49)
	var bush := _round_mesh(1.02, 1.08)
	var leaf := _round_mesh(0.35, 0.22)
	var cap := _round_mesh(0.32, 0.24)
	var stem := BoxMesh.new()
	stem.size = Vector3(0.17, 0.38, 0.17)
	for source in simulation.food_sources:
		var site := Node3D.new()
		site.position = _on_ground(source.position)
		add_child(site)
		if source.capacity == 0:
			site.hide()
		var patch := FoodPatchView.new()
		patch.label = _label(site, "", 2.55, source.color.lightened(0.3))
		patch.blessing_light = OmniLight3D.new()
		patch.blessing_light.position.y = 2.0
		patch.blessing_light.light_color = Color("#ffe1a3")
		patch.blessing_light.light_energy = 0.0
		patch.blessing_light.omni_range = 5.5
		site.add_child(patch.blessing_light)
		if not source.mushroom and not source.hard_shell:
			for x: float in [-1.0, 0.0, 1.0]:
				_mesh(site, bush, Color("#386347"), Vector3(x, 0.54, 0.0))
				var tip := Vector3(x, 1.06, 0.0)
				if source.leaf_shape == FirstFlame.LeafShape.ROUND:
					_mesh(site, leaf, Color("#78a85e"), tip).scale = Vector3(1.0, 0.7, 0.84)
				elif source.leaf_shape == FirstFlame.LeafShape.FORKED:
					var left := _mesh(site, leaf, Color("#78a85e"), tip + Vector3(-0.14, 0, 0))
					var right := _mesh(site, leaf, Color("#78a85e"), tip + Vector3(0.14, 0, 0))
					left.scale = Vector3(0.46, 0.7, 1.0)
					right.scale = left.scale
					left.rotation.y = -0.55
					right.rotation.y = 0.55
		for index: int in range(source.capacity):
			var angle: float = TAU * index / source.capacity
			var item := Node3D.new()
			site.add_child(item)
			patch.portions.append(item)
			if source.hard_shell:
				item.position = Vector3(cos(angle) * 1.7, 0.035, sin(angle) * 1.7)
				_mesh(item, coconut, source.color, Vector3(0.0, 0.24, 0.0))
			elif source.mushroom:
				item.position = Vector3(cos(angle) * 1.1, 0.0, sin(angle) * 1.1)
				_mesh(item, stem, Color("#d4c6a5"), Vector3(0.0, 0.19, 0.0))
				_mesh(item, cap, source.color, Vector3(0.0, 0.42, 0.0))
			else:
				item.position = Vector3(float(index % 3) - 1.0, 1.0, -0.36 if index < 3 else 0.36)
				_mesh(item, berry, source.color, Vector3.ZERO)
		_food_patches.append(patch)

func _build_food_store(location: Vector2, label_height: float) -> FoodStoreView:
	var store := FoodStoreView.new()
	store.site = Node3D.new()
	store.site.position = _on_ground(location)
	add_child(store.site)
	store.label = _label(store.site, "", label_height, Color("#f5dfaf"))

	var patch_ground := CylinderMesh.new()
	patch_ground.top_radius = 0.7
	patch_ground.bottom_radius = 0.7
	patch_ground.height = 0.035
	var ground := _mesh(store.site, patch_ground, Color("#9c8058"), Vector3(0, 0.027, 0))
	store.ground = ground.material_override as StandardMaterial3D
	return store

func _build_overhang(site: Node3D) -> void:
	var rock := _round_mesh(1.33, 1.85)
	var back := _mesh(site, rock, Color("#69615b"), Vector3(0.42, 0.86, -0.94))
	back.rotation.y = 0.35
	var side := _mesh(site, rock, Color("#817466"), Vector3(1.08, 0.69, -0.23))
	side.scale = Vector3(0.64, 0.88, 0.76)
	var ledge := _mesh(site, rock, Color("#897f70"), Vector3(0.36, 1.9, -0.13))
	ledge.scale = Vector3(1.15, 0.44, 0.83)
	ledge.rotation.y = 0.13

func _build_forest_edge() -> void:
	var ground := PlaneMesh.new()
	ground.size = Vector2(23.0, 19.0)
	_mesh(self, ground, Color("#7f7951"), Vector3(0, 0.014, -1.2))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.26
	trunk.height = 3.0
	trunk.radial_segments = 6
	var crown := _cone(1.58, 3.4)
	var centers: Array[Vector2] = [
		Vector2(-23, -25), Vector2(20, -24), Vector2(-41, 11), Vector2(31, 14),
		Vector2(0, -54), Vector2(-63, -42), Vector2(58, -44),
		Vector2(-54, 48), Vector2(55, 46), Vector2(0, 58),
	]
	var destinations: Array[Vector2] = [
		FirstFlame.FOREST_STICKS, FirstFlame.NEIGHBOR_SITE, FirstFlame.NEIGHBOR_PATCH,
		FirstFlame.CoastalCamp.BERRY_SITE, FirstFlame.CoastalCamp.SITE,
		FirstFlame.RidgeSettlement.SITE, FirstFlame.RidgeSettlement.PATCH, FirstFlame.RidgeSettlement.FIBER_PATCH,
	]
	for source in simulation.food_sources:
		destinations.append(source.position)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9328
	for center: Vector2 in centers:
		var trees: Array[Vector3] = []
		for row: int in range(8):
			for column: int in range(8):
				var point: Vector2 = center + Vector2(column - 3.5, row - 3.5) * 4.0
				point += Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.6, 1.6))
				if _on_forest_route(point, destinations):
					continue
				trees.append(Vector3(point.x, rng.randf_range(0.72, 1.6), point.y))
		_tree_batch(trees, trunk, Color("#604938"), 1.5, 1.0)
		_tree_batch(trees, crown, Color("#345641"), 3.55, 1.0)
		_tree_batch(trees, crown, Color("#43684c"), 4.6, 0.72)

func _on_forest_route(point: Vector2, destinations: Array[Vector2]) -> bool:
	if absf(point.x) < 12.0 and absf(point.y) < 11.0:
		return true
	if point.x > _shore_x(point.y) - 20.0:
		return true
	if point.distance_to(Geometry2D.get_closest_point_to_segment(point, FirstFlame.NEIGHBOR_SITE, FirstFlame.NEIGHBOR_PATCH)) < 3.0:
		return true
	for destination: Vector2 in destinations:
		if point.distance_to(destination) < 4.0:
			return true
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, FirstFlame.BRANCH, destination)
		if point.distance_to(closest) < 2.4:
			return true
	return false

func _tree_batch(trees: Array[Vector3], shape: Mesh, tint: Color, height: float, scale_factor: float) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = shape
	batch.instance_count = trees.size()
	for index: int in range(trees.size()):
		var tree: Vector3 = trees[index]
		var basis := Basis.from_scale(Vector3.ONE * (tree.y * scale_factor))
		batch.set_instance_transform(index, Transform3D(basis, Vector3(tree.x, height * tree.y, tree.z)))
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 1.0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.material_override = material
	add_child(instance)

func _build_coast() -> void:
	_shore_band(-23.0, 0.6, 0.023, Color("#d2b27d"))
	_shore_band(-3.25, 0.7, 0.032, Color("#ad916a"))
	_tide_bands.append(_shore_band(0.6, 120.0, 0.033, Color("#356c87")))
	_tide_bands.append(_shore_band(0.9, 12.0, 0.041, Color("#4f9f9e")))
	_tide_bands.append(_shore_band(0.7, 1.25, 0.052, Color("#b4d2bd")))
	_tide_bands.append(_shore_band(3.2, 3.65, 0.051, Color("#89bcb7")))

	var palms: Array[Vector2] = [
		Vector2(65, 12), Vector2(67, 20), Vector2(74, 20), Vector2(77, 27),
		Vector2(71, 31), Vector2(66, 38), Vector2(73, 42), Vector2(70, 53),
	]
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.19
	trunk.bottom_radius = 0.34
	trunk.height = 5.1
	trunk.radial_segments = 6
	var frond := _round_mesh(0.85, 0.2)
	for index: int in range(palms.size()):
		var palm := Node3D.new()
		palm.position = _on_ground(palms[index]) + Vector3(0, 0.04, 0)
		palm.rotation.z = 0.10 if index % 2 == 0 else -0.14
		palm.rotation.y = index * 0.76
		add_child(palm)
		_mesh(palm, trunk, Color("#755642"), Vector3(0, 2.55, 0))
		for blade: int in range(7):
			var angle: float = TAU * blade / 7.0
			var direction := Vector3(sin(angle), 0.0, cos(angle))
			var leaf := _mesh(palm, frond, Color("#56874b"), direction * 1.02 + Vector3(0, 5.03, 0))
			leaf.scale = Vector3(0.62, 1.0, 1.85)
			leaf.rotation.y = angle
			leaf.rotate_object_local(Vector3.RIGHT, 0.19)

	var ridge_rock := _round_mesh(1.35, 1.75)
	var ridge: Vector2 = FirstFlame.SCOUT_SITES[0]
	for index: int in range(4):
		var offset := Vector2(-1.7 - index * 1.35, -1.6 + index * 0.61)
		_mesh(self, ridge_rock, Color("#74675a"), _on_ground(ridge + offset) + Vector3(0, 0.62, 0))

func _build_coastal_camp() -> void:
	var site := Node3D.new()
	site.position = _on_ground(FirstFlame.CoastalCamp.SITE)
	add_child(site)
	_coastal_camp_label = _label(site, "", 2.9, Color("#d3ebe0"))
	var stone := _round_mesh(0.29, 0.25)
	for index: int in range(8):
		var angle: float = index * TAU / 8.0
		_mesh(site, stone, Color("#776b58"), Vector3(cos(angle) * 0.79, 0.13, sin(angle) * 0.79))
	_coastal_fire = _mesh(site, _cone(0.38, 0.82), Color("#ffae5d"), Vector3(0.0, 0.52, 0.0), true)
	var dried_bundle := _round_mesh(0.24, 0.2)
	for index: int in range(2):
		var x: float = (index - 0.5) * 0.54
		_dried_greens_store.append(_mesh(site, dried_bundle, Color("#967d56"), Vector3(x, 0.14, 1.2)))
	var rock := Node3D.new()
	rock.position = _on_ground(FirstFlame.CoastalCamp.DRYING_ROCK)
	add_child(rock)
	_mesh(rock, _round_mesh(0.94, 0.46), Color("#a18e76"), Vector3(0, 0.25, 0))
	_drying_greens = _mesh(rock, _round_mesh(0.31, 0.12), Color("#71955f"), Vector3(-0.32, 0.48, 0))
	_fresh_comparison = _mesh(rock, dried_bundle, Color("#71955f"), Vector3(0.36, 0.48, 0))
	_name_labels[_label(rock, "", 1.6, Color("#d3ebe0"))] = Vector2i(FirstFlame.FoodNames.Camp.TIDEPOOL, FirstFlame.Topic.DRYING_ROCK)
	var berry_site := Node3D.new()
	berry_site.position = _on_ground(FirstFlame.CoastalCamp.BERRY_SITE)
	add_child(berry_site)
	_mesh(berry_site, _round_mesh(0.92, 0.94), Color("#686c45"), Vector3(0, 0.45, 0))
	_coastal_berry = _mesh(berry_site, _round_mesh(0.22, 0.35), FirstFlame.RED_BERRY_COLOR, Vector3(0, 0.9, 0.15))
	_coastal_berry_label = _label(berry_site, "Coastal berries", 1.85, Color("#d3ebe0"))
	_coast_entities.assign([site, rock, berry_site])

	var pool := Node3D.new()
	pool.position = _on_ground(FirstFlame.CoastalCamp.TIDE_POOL)
	add_child(pool)
	_tide_pool_label = _label(pool, "", 1.9, Color("#d3ebe0"))
	var basin := CylinderMesh.new()
	basin.top_radius = 1.31
	basin.bottom_radius = 1.31
	basin.height = 0.018
	_tide_pool_basin = _mesh(pool, basin, Color("#67948b"), Vector3(0, 0.055, 0))
	for index: int in range(7):
		var angle: float = index * TAU / 7.0
		_mesh(pool, _round_mesh(0.41, 0.25), Color("#776f61"), Vector3(cos(angle) * 1.37, 0.12, sin(angle) * 1.37))
	var greens := _round_mesh(0.30, 0.22)
	for index: int in range(FirstFlame.CoastalCamp.GREENS_CAPACITY):
		var angle: float = index * TAU / FirstFlame.CoastalCamp.GREENS_CAPACITY
		_coastal_greens.append(_mesh(pool, greens, Color("#477a57"), Vector3(cos(angle) * 0.72, 0.16, sin(angle) * 0.72)))
	for resident in simulation.coastal_camp.residents:
		var person := _make_person(resident.position, Color("#6a969d"))
		_coastal_people.append(person)
		_label(person, resident.display_name, 2.04, Color("#d3ebe0"))
		_add_speech_label(person, resident.display_name)
		_coastal_carried_greens.append(_mesh(person, greens, Color("#6da574"), Vector3(0.3, 0.75, -0.31)))
		_coastal_carried_wood.append(_mesh(person, _round_mesh(0.15, 0.54), Color("#c6a075"), Vector3(0.3, 0.75, -0.31)))

func _build_ridge_camp() -> void:
	_ridge_camp = Node3D.new()
	_ridge_camp.position = _on_ground(FirstFlame.RidgeSettlement.SITE)
	add_child(_ridge_camp)
	var bedroll := BoxMesh.new()
	bedroll.size = Vector3(1.5, 0.12, 0.75)
	_mesh(_ridge_camp, bedroll, Color("#8b775b"), Vector3(0.72, 0.09, 0.45)).rotation.y = 0.26
	_ridge_second_bed = _mesh(_ridge_camp, bedroll, Color("#947f68"), Vector3(1.15, 0.09, 1.44))
	_ridge_second_bed.rotation.y = 0.26
	var shelf := Node3D.new()
	_ridge_camp.add_child(shelf)
	shelf.global_position = _on_ground(FirstFlame.RidgeSettlement.COVER)
	_build_overhang(shelf)
	var stored_berry := _round_mesh(0.19, 0.25)
	_ridge_open_sample = _mesh(_ridge_camp, stored_berry, FirstFlame.RED_BERRY_COLOR, Vector3(-0.57, 0.15, 0.34))
	_ridge_covered_sample = _mesh(shelf, stored_berry, FirstFlame.RED_BERRY_COLOR, Vector3(-0.53, 0.15, 0.38))
	var open_label := _label(_ridge_camp, "", 1.15, Color("#d3c5ee"))
	_name_labels[open_label] = Vector2i(FirstFlame.FoodNames.Camp.RIDGE, FirstFlame.Topic.OPEN_PILE)
	open_label.position.x = -0.57
	open_label.position.z = 0.34
	_name_labels[_label(shelf, "", 1.9, Color("#d3c5ee"))] = Vector2i(FirstFlame.FoodNames.Camp.RIDGE, FirstFlame.Topic.ROCK_SHELTER)
	for index: int in range(2):
		var x: float = (index - 0.5) * 0.42
		_ridge_covered_food.append(_mesh(shelf, stored_berry, FirstFlame.RED_BERRY_COLOR, Vector3(x, 0.15, 0.38)))
	var stone := _round_mesh(0.39, 0.3)
	for x: float in [-1.0, -0.43, 0.28]:
		_mesh(_ridge_camp, stone, Color("#756e67"), Vector3(x, 0.14, -0.65))
	_ridge_label = _label(_ridge_camp, "", 2.45, Color("#d3c5ee"))

	var patch := Node3D.new()
	patch.position = _on_ground(FirstFlame.RidgeSettlement.PATCH)
	add_child(patch)
	var bush := _round_mesh(0.85, 0.98)
	var berry := _round_mesh(0.19, 0.30)
	for index: int in range(FirstFlame.RidgeSettlement.BERRY_CAPACITY):
		var x: float = (index - 1.0) * 1.15
		_mesh(patch, bush, Color("#45684a"), Vector3(x, 0.49, 0.0))
		_ridge_berries.append(_mesh(patch, berry, FirstFlame.RED_BERRY_COLOR, Vector3(x, 0.96, 0.12)))
	_ridge_berry_label = _label(patch, "Ridge berries", 1.85, Color("#d3c5ee"))
	var root_patch := Node3D.new()
	add_child(root_patch)
	root_patch.position = _on_ground(FirstFlame.RidgeSettlement.ROOT_PATCH)
	var bulb := _round_mesh(0.23, 0.37)
	var leaves := _round_mesh(0.25, 0.41)
	for index: int in range(FirstFlame.RidgeSettlement.ROOT_CAPACITY):
		var x: float = (index - 1.0) * 0.73
		var plant := _mesh(root_patch, bulb, Color("#bd9568"), Vector3(x, 0.15, 0.0))
		_mesh(plant, leaves, Color("#51734b"), Vector3(0.0, 0.25, 0.0))
		_ridge_roots.append(plant)
	_ridge_root_label = _label(root_patch, "Tough roots", 1.55, Color("#d3c5ee"))
	var stems := Node3D.new()
	add_child(stems)
	stems.position = _on_ground(FirstFlame.RidgeSettlement.FIBER_PATCH)
	var stalk := _round_mesh(0.10, 0.86)
	for index: int in range(5):
		var x: float = (index - 2) * 0.27
		_mesh(stems, stalk, Color("#819b5d"), Vector3(x, 0.43, absf(x) * 0.35)).rotation.z = -x * 0.45
	_name_labels[_label(stems, "", 1.55, Color("#d3c5ee"))] = Vector2i(FirstFlame.FoodNames.Camp.RIDGE, FirstFlame.Topic.FIBERS)
	var fallen_branch := BoxMesh.new()
	fallen_branch.size = Vector3(1.4, 0.16, 0.22)
	var branch := _mesh(self, fallen_branch, Color("#896748"), _on_ground(FirstFlame.RidgeSettlement.HANDLE_SITE) + Vector3(0.0, 0.09, 0.0))
	branch.rotation.y = 0.42
	var stone_spot: Vector3 = _on_ground(FirstFlame.RidgeSettlement.LOOSE_STONE)
	for index: int in range(3):
		_mesh(self, _round_mesh(0.29, 0.17), Color("#777e85"), stone_spot + Vector3(0.43 * index, 0.09, -0.17 * index))

func _shore_x(z: float) -> float:
	return 82.0 + sin((z - 12.0) * 0.075) * 2.8 + sin(z * 0.037) * 3.0

func _shore_band(from_shore: float, to_shore: float, height: float, tint: Color) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in range(48):
		var start_z: float = -108.0 + index * 4.5
		var end_z: float = start_z + 4.5
		var start_x: float = _shore_x(start_z)
		var end_x: float = _shore_x(end_z)
		var a := Vector3(start_x + from_shore, height, start_z)
		var b := Vector3(start_x + to_shore, height, start_z)
		var c := Vector3(end_x + from_shore, height, end_z)
		var d := Vector3(end_x + to_shore, height, end_z)
		for point: Vector3 in [a, b, c, c, b, d]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(point)
	var band := _mesh(self, surface.commit(), tint, Vector3.ZERO)
	var material := band.material_override as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return band

func _build_rain() -> void:
	var streak := BoxMesh.new()
	streak.size = Vector3(0.038, 0.53, 0.038)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#b8cee6")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = material
	_rain = CPUParticles3D.new()
	_rain.emitting = false
	_rain.position = _on_ground(FirstFlame.BRANCH) + Vector3(0, 5.0, 0)
	_rain.mesh = streak
	_rain.amount = 160
	_rain.lifetime = 0.72
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(7.0, 0.1, 5.5)
	_rain.direction = Vector3.DOWN
	_rain.spread = 7.0
	_rain.initial_velocity_min = 4.5
	_rain.initial_velocity_max = 6.0
	add_child(_rain)

func _mesh(parent: Node3D, shape: Mesh, color: Color, at: Vector3, unshaded: bool = false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	instance.mesh = shape
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance

func _cone(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 7
	return mesh

func _round_mesh(radius: float, height: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh

func _camp_caption(camp: int, detail: String = "") -> String:
	if not simulation.food_names.languages.speaking[camp]:
		return detail
	var name_: String = simulation.camp_name(camp)
	return name_ if detail.is_empty() else "%s · %s" % [name_, detail]

func _topic_caption(camp: int, topic: int, detail: String) -> String:
	var name_: String = simulation.topic_translation(camp, topic)
	return detail if name_.is_empty() else "%s · %s" % [name_, detail]

func _add_speech_label(person: Node3D, name_: String) -> void:
	var label := _label(person, "", 3.45, Color("#fff3cf"))
	label.font_size = 35
	label.outline_size = 12
	label.hide()
	_speech_labels[name_] = label

func _label(parent: Node3D, caption: String, height: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.position.y = height
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	label.font_size = 48
	label.outline_size = 10
	label.pixel_size = 0.012
	parent.add_child(label)
	return label

func _on_ground(point: Vector2) -> Vector3:
	return Vector3(point.x, 0.0, point.y)
