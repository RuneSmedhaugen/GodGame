extends Node3D

signal updated
signal checkpoint_loaded

const CampSimulation = preload("res://scripts/camp_simulation.gd")
const NeighborCamp = preload("res://scripts/neighbor_camp.gd")
const VILLAGER_COLORS: Array[Color] = [Color("#d59e58"), Color("#6b8fc7"), Color("#b97090")]
const NEIGHBOR_COLORS: Array[Color] = [Color("#64b497"), Color("#a594d4")]
const FOOD_MESSAGE_SECONDS: float = 8.0

var simulation := CampSimulation.new()
var _villager_models: Array[Node3D] = []
var _villager_labels: Array[Label3D] = []
var _berry_models: Array[MeshInstance3D] = []
var _far_berry_models: Array[MeshInstance3D] = []
var _camp_food_label: Label3D
var _berry_count_label: Label3D
var _far_berry_count_label: Label3D
var _miracle_light: OmniLight3D
var _miracle_pulse: Tween
var _far_patch_rain: CPUParticles3D
var _garden: Node3D
var _garden_sprouts: Node3D
var _garden_berries: Node3D
var _garden_label: Label3D
var _neighbor_food_label: Label3D
var _neighbor_berry_label: Label3D
var _neighbor_berry_models: Array[MeshInstance3D] = []
var _neighbor_models: Array[Node3D] = []
var _last_tick: int = 0

@onready var _clock: SimulationClock = %SimulationClock

func _ready() -> void:
	_camp_food_label = _place_label(_build_campfire(CampSimulation.FIRE_POSITION), 3.5)
	_build_berry_patches()
	_build_garden()
	for index: int in range(simulation.villagers.size()):
		_build_villager(simulation.villagers[index], VILLAGER_COLORS[index])
	_build_neighbor_camp()
	_refresh_world_labels()
	_clock.tick_advanced.connect(_on_tick)
	_clock.speed_changed.connect(_on_speed_changed)

func _process(_delta: float) -> void:
	for index: int in range(simulation.villagers.size()):
		var villager: CampSimulation.Villager = simulation.villagers[index]
		var model: Node3D = _villager_models[index]
		model.position = _on_ground(villager.previous_position.lerp(villager.position, _clock.tick_fraction))
		model.scale.y = 0.76 if villager.activity == CampSimulation.Activity.RESTING and villager.position.is_equal_approx(villager.seat) else 1.0
	for index: int in range(simulation.neighbor.residents.size()):
		var resident := simulation.neighbor.residents[index]
		_neighbor_models[index].position = _on_ground(resident.previous_position.lerp(resident.position, _clock.tick_fraction))

func restore_checkpoint(restored: CampSimulation, clock_state: Dictionary) -> void:
	simulation = restored
	_last_tick = clock_state["tick"]
	if _miracle_pulse != null and _miracle_pulse.is_running():
		_miracle_pulse.kill()
	_miracle_light.light_energy = 0.0
	_clock.restore_checkpoint(clock_state)
	_refresh_world_labels()
	checkpoint_loaded.emit()
	updated.emit()

func answer_food_request(share_food: bool) -> void:
	if simulation.answer_food_request(share_food):
		_refresh_world_labels()
		updated.emit()

func replenish_berries() -> void:
	if not simulation.replenish_berries(_last_tick):
		return
	if _miracle_pulse != null and _miracle_pulse.is_running():
		_miracle_pulse.kill()
	_miracle_light.light_energy = 3.0
	_miracle_pulse = create_tween()
	_miracle_pulse.tween_property(_miracle_light, "light_energy", 0.0, 0.85)
	_refresh_world_labels()
	updated.emit()

func bring_rain() -> void:
	if simulation.bring_rain():
		_refresh_world_labels()
		updated.emit()

func _on_speed_changed(speed: float) -> void:
	_far_patch_rain.speed_scale = speed

func _on_tick(tick: int, step_seconds: float) -> void:
	_last_tick = tick
	simulation.advance(step_seconds)
	_refresh_world_labels()
	updated.emit()

func _refresh_world_labels() -> void:
	var food_text: String = "Camp food: %d" % simulation.food
	if simulation.garden_food_harvested > 0 and simulation.elapsed_seconds - simulation.garden_last_harvest_at < FOOD_MESSAGE_SECONDS:
		food_text += "\n+%d from garden" % CampSimulation.GARDEN_YIELD
	if simulation.neighbor_aid_decision == CampSimulation.NeighborAidDecision.SHARED and simulation.elapsed_seconds - simulation.neighbor_aid_sent_at < FOOD_MESSAGE_SECONDS:
		food_text += "\n+%d from neighbors" % CampSimulation.NEIGHBOR_GIFT_AMOUNT
	_camp_food_label.text = food_text
	var neighbor_text: String = "Neighbor food: %d" % simulation.neighbor.food
	if simulation.can_answer_food_request():
		neighbor_text += "\nAsking for food"
	elif simulation.food_sharing_decision == CampSimulation.FoodSharingDecision.SHARED and simulation.elapsed_seconds - simulation.food_shared_at < FOOD_MESSAGE_SECONDS:
		neighbor_text += "\n+%d from home camp" % CampSimulation.FOOD_GIFT_AMOUNT
	_neighbor_food_label.text = neighbor_text
	_neighbor_berry_label.text = "Neighbor berries: %d/%d" % [simulation.neighbor.berries, NeighborCamp.BERRY_CAPACITY]
	for index: int in range(_neighbor_berry_models.size()):
		_neighbor_berry_models[index].visible = index < simulation.neighbor.berries
	_berry_count_label.text = "Near berries: %d/%d" % [simulation.berries, CampSimulation.MAX_BERRIES]
	_far_berry_count_label.text = "Far berries: %d/%d" % [simulation.far_patch_berries, CampSimulation.FAR_PATCH_CAPACITY]
	if simulation.rain_active:
		_far_berry_count_label.text += "\nRain"
	_far_patch_rain.emitting = simulation.rain_active
	_garden.visible = simulation.garden_planted
	if simulation.garden_planted:
		var growth: float = simulation.garden_growth_seconds / CampSimulation.GARDEN_GROW_SECONDS
		_garden_sprouts.scale = Vector3.ONE * lerpf(0.36, 1.0, growth)
		_garden_berries.visible = simulation.garden_ready
		_garden_label.text = "Garden · Ready" if simulation.garden_ready else "Garden · Growing"
	for index: int in range(_berry_models.size()):
		_berry_models[index].visible = index < simulation.berries
	for index: int in range(_far_berry_models.size()):
		_far_berry_models[index].visible = index < simulation.far_patch_berries
	for index: int in range(simulation.villagers.size()):
		var villager: CampSimulation.Villager = simulation.villagers[index]
		var name_label: Label3D = _villager_labels[index]
		match villager.activity:
			CampSimulation.Activity.CHECKING_PATCH:
				name_label.text = "%s\nEarly check" % villager.display_name
				name_label.modulate = Color("#ffd88a")
			CampSimulation.Activity.RETURNING_EMPTY:
				name_label.text = "%s\nEmpty handed" % villager.display_name
				name_label.modulate = Color("#ffc0a5")
			CampSimulation.Activity.FORAGING_FAR:
				name_label.text = "%s\nFar patch" % villager.display_name
				name_label.modulate = Color("#a9e3ff")
			CampSimulation.Activity.PLANTING_GARDEN, CampSimulation.Activity.TENDING_GARDEN:
				var task: String = "Planting" if villager.activity == CampSimulation.Activity.PLANTING_GARDEN else "Tending"
				name_label.text = "%s\n%s" % [villager.display_name, task]
				name_label.modulate = Color("#c5f0a0")
			_:
				name_label.text = villager.display_name
				name_label.modulate = Color.WHITE

func _build_campfire(location: Vector2) -> Node3D:
	var fire := Node3D.new()
	add_child(fire)
	fire.position = _on_ground(location)
	var stones := _ball(0.29, 0.32)
	for index: int in range(9):
		var angle: float = TAU * index / 9.0
		_place_mesh(fire, stones, Color("#89847b"), Vector3(cos(angle) * 0.92, 0.15, sin(angle) * 0.92))
	var log_mesh := BoxMesh.new()
	log_mesh.size = Vector3(1.48, 0.2, 0.23)
	_place_mesh(fire, log_mesh, Color("#68432b"), Vector3(0, 0.13, 0)).rotation.y = 0.5
	_place_mesh(fire, log_mesh, Color("#68432b"), Vector3(0, 0.23, 0)).rotation.y = -0.65
	var flame_mesh := CylinderMesh.new()
	flame_mesh.top_radius = 0.0
	flame_mesh.bottom_radius = 0.32
	flame_mesh.height = 0.88
	flame_mesh.radial_segments = 5
	var flame := _place_mesh(fire, flame_mesh, Color("#ff9f38"), Vector3(0, 0.65, 0))
	var material := flame.material_override as StandardMaterial3D
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var light := OmniLight3D.new()
	light.position.y = 0.9
	light.light_color = Color("#ff9f51")
	light.light_energy = 1.45
	light.omni_range = 6.5
	fire.add_child(light)
	return fire

func _build_neighbor_camp() -> void:
	_neighbor_food_label = _place_label(_build_campfire(NeighborCamp.FIRE_POSITION), 3.5)
	_neighbor_food_label.modulate = Color("#a6ead4")
	var patch := _build_berry_patch(NeighborCamp.PATCH_POSITION, NeighborCamp.BERRY_CAPACITY, Color("#e3a050"), _neighbor_berry_models)
	_neighbor_berry_label = _place_label(patch, 3.5)
	for index: int in range(simulation.neighbor.residents.size()):
		var resident := simulation.neighbor.residents[index]
		var model := _build_person(resident.position, NEIGHBOR_COLORS[index])
		_neighbor_models.append(model)
		_place_label(model, 2.13).text = resident.display_name

func _build_garden() -> void:
	_garden = Node3D.new()
	_garden.position = _on_ground(CampSimulation.GARDEN_POSITION)
	add_child(_garden)

	var soil := BoxMesh.new()
	soil.size = Vector3(2.5, 0.10, 1.7)
	_place_mesh(_garden, soil, Color("#644635"), Vector3(0.0, 0.035, 0.0))
	_garden_sprouts = Node3D.new()
	_garden.add_child(_garden_sprouts)
	_garden_berries = Node3D.new()
	_garden.add_child(_garden_berries)
	var bush := _ball(0.43, 0.62)
	var berry := _ball(0.14, 0.28)
	for x: float in [-0.65, 0.65]:
		_place_mesh(_garden_sprouts, bush, Color("#6ba04e"), Vector3(x, 0.37, 0.0))
		_place_mesh(_garden_berries, berry, Color("#e68b56"), Vector3(x, 0.65, 0.18))
	_garden_label = _place_label(_garden, 2.8)
	_garden_label.modulate = Color("#c5f0a0")

func _build_berry_patches() -> void:
	var patch := _build_berry_patch(CampSimulation.PATCH_POSITION, CampSimulation.MAX_BERRIES, Color("#d64058"), _berry_models)
	_berry_count_label = _place_label(patch, 3.5)
	_miracle_light = OmniLight3D.new()
	_miracle_light.position.y = 1.7
	_miracle_light.light_color = Color("#ffe296")
	_miracle_light.light_energy = 0.0
	_miracle_light.omni_range = 5.0
	patch.add_child(_miracle_light)

	var far_patch := _build_berry_patch(CampSimulation.FAR_PATCH_POSITION, CampSimulation.FAR_PATCH_CAPACITY, Color("#8c9dff"), _far_berry_models)
	_far_berry_count_label = _place_label(far_patch, 3.5)
	_far_berry_count_label.modulate = Color("#a9e3ff")
	_build_rain(far_patch)

func _build_rain(patch: Node3D) -> void:
	var streak := BoxMesh.new()
	streak.size = Vector3(0.045, 0.48, 0.045)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#a9e3ff")
	streak.material = material

	_far_patch_rain = CPUParticles3D.new()
	_far_patch_rain.emitting = false
	_far_patch_rain.position.y = 4.0
	_far_patch_rain.mesh = streak
	_far_patch_rain.amount = 72
	_far_patch_rain.lifetime = 0.6
	_far_patch_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_far_patch_rain.emission_box_extents = Vector3(2.4, 0.1, 2.4)
	_far_patch_rain.direction = Vector3.DOWN
	_far_patch_rain.spread = 4.0
	_far_patch_rain.initial_velocity_min = 4.0
	_far_patch_rain.initial_velocity_max = 5.0
	patch.add_child(_far_patch_rain)

func _build_berry_patch(location: Vector2, capacity: int, berry_color: Color, berry_models: Array[MeshInstance3D]) -> Node3D:
	var patch := Node3D.new()
	add_child(patch)
	patch.position = _on_ground(location)
	var bush_mesh := _ball(0.9, 1.1)
	var berry_mesh := _ball(0.14, 0.28)
	var bush_positions: Array[Vector3] = [Vector3(0.65, 0.55, 0), Vector3(-0.65, 0.55, 0.65), Vector3(-0.5, 0.55, -0.7)]
	for bush_position: Vector3 in bush_positions:
		_place_mesh(patch, bush_mesh, Color("#2c6835"), bush_position)
	for index: int in range(capacity):
		var angle: float = TAU * index / capacity
		var position_on_bush := Vector3(cos(angle) * 0.51, 0.48, sin(angle) * 0.51)
		berry_models.append(_place_mesh(patch, berry_mesh, berry_color, bush_positions[index % bush_positions.size()] + position_on_bush))
	return patch

func _build_villager(villager: CampSimulation.Villager, tunic_color: Color) -> void:
	var model := _build_person(villager.position, tunic_color)
	_villager_models.append(model)
	_villager_labels.append(_place_label(model, 2.13))

func _build_person(location: Vector2, tunic_color: Color) -> Node3D:
	var model := Node3D.new()
	add_child(model)
	model.position = _on_ground(location)
	var body := CapsuleMesh.new()
	body.radius = 0.31
	body.height = 1.03
	_place_mesh(model, body, tunic_color, Vector3(0, 0.64, 0))
	_place_mesh(model, _ball(0.25, 0.5), Color("#b67d56"), Vector3(0, 1.28, 0))
	return model

func _place_label(parent: Node3D, height: float) -> Label3D:
	var label := Label3D.new()
	label.position.y = height
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.outline_size = 10
	label.pixel_size = 0.014
	parent.add_child(label)
	return label

func _place_mesh(parent: Node3D, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance

func _ball(radius: float, height: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh

func _on_ground(point: Vector2) -> Vector3:
	return Vector3(point.x, 0.0, point.y)
