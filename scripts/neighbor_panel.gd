extends PanelContainer

const CampView = preload("res://scripts/camp_view.gd")
const CampSimulation = preload("res://scripts/camp_simulation.gd")
const NeighborCamp = preload("res://scripts/neighbor_camp.gd")

@onready var _camp: CampView = %Camp
@onready var _camera_rig: Node3D = %CameraRig
@onready var _supplies: Label = $Margin/Stack/Supplies
@onready var _residents: Label = $Margin/Stack/Residents
@onready var _status: Label = $Margin/Stack/Status
@onready var _aid_status: Label = $Margin/Stack/AidStatus
@onready var _decision: HBoxContainer = $Margin/Stack/Decision
@onready var _share: Button = $Margin/Stack/Decision/Share
@onready var _keep: Button = $Margin/Stack/Decision/Keep
@onready var _view_home: Button = $Margin/Stack/Views/Home
@onready var _view_neighbor: Button = $Margin/Stack/Views/Neighbor

func _ready() -> void:
	_share.text = "Send %d food" % CampSimulation.FOOD_GIFT_AMOUNT
	_share.pressed.connect(_camp.answer_food_request.bind(true))
	_keep.pressed.connect(_camp.answer_food_request.bind(false))
	_view_home.pressed.connect(_center_camera.bind(CampSimulation.FIRE_POSITION))
	_view_neighbor.pressed.connect(_center_camera.bind(NeighborCamp.FIRE_POSITION))
	_camp.updated.connect(_refresh)
	_refresh()

func _center_camera(location: Vector2) -> void:
	_camera_rig.global_position = Vector3(location.x, 0.0, location.y)

func _refresh() -> void:
	var sim: CampSimulation = _camp.simulation
	var neighbor: NeighborCamp = sim.neighbor
	_supplies.text = "Stored food: %d  ·  Berries: %d/%d" % [neighbor.food, neighbor.berries, NeighborCamp.BERRY_CAPACITY]
	var activities := PackedStringArray()
	var grateful := PackedStringArray()
	for resident in neighbor.residents:
		activities.append("%s · %s" % [resident.display_name, neighbor.activity_text(resident)])
		if resident.remembers_home_gift:
			grateful.append(resident.display_name)
	_residents.text = "\n".join(activities)
	_decision.visible = sim.can_answer_food_request()
	_share.disabled = sim.food < CampSimulation.FOOD_GIFT_AMOUNT

	match sim.food_sharing_decision:
		CampSimulation.FoodSharingDecision.SHARED:
			var recipients: String = ", ".join(grateful) if not grateful.is_empty() else "no one has eaten it yet"
			var hungry: String = ", ".join(sim.home_hungry_after_sharing) if not sim.home_hungry_after_sharing.is_empty() else "none recorded"
			_status.text = "Dry spell %d: sent %d food\nRemember who shared: %s\nWent hungry at home afterward: %s" % [
				sim.food_decision_spell, CampSimulation.FOOD_GIFT_AMOUNT, recipients, hungry,
			]
		CampSimulation.FoodSharingDecision.KEPT:
			_status.text = "Dry spell %d: kept the home camp's food." % sim.food_decision_spell
		_:
			_status.text = "Neighbors are managing their own food."
			if _decision.visible:
				_status.text = "The neighbors ran short and are asking for food. Home has %d stored." % sim.food
	_refresh_neighbor_aid(sim)

func _refresh_neighbor_aid(sim: CampSimulation) -> void:
	var result: String = ""
	match sim.neighbor_aid_decision:
		CampSimulation.NeighborAidDecision.WAITING:
			result = "Dry spell %d: home is low. %s is waiting until they can spare food and keep %d for their camp." % [
				sim.neighbor_aid_spell, sim.neighbor_aid_volunteer, sim.neighbor_aid_reserve,
			]
		CampSimulation.NeighborAidDecision.SHARED:
			var reason: String = "They had food to spare."
			if sim.neighbor_aid_reciprocated:
				reason = "%s remembered your gift." % sim.neighbor_aid_volunteer
			var recipients := PackedStringArray()
			for villager: CampSimulation.Villager in sim.villagers:
				if villager.remembers_neighbor_gift:
					recipients.append(villager.display_name)
			var remembers: String = ", ".join(recipients) if not recipients.is_empty() else "still in storage"
			result = "Dry spell %d: %s sent %d food. %s\nGift at home: %s" % [
				sim.neighbor_aid_spell, sim.neighbor_aid_volunteer, CampSimulation.NEIGHBOR_GIFT_AMOUNT, reason, remembers,
			]
		CampSimulation.NeighborAidDecision.KEPT:
			result = "Dry spell %d: the neighbors kept the food they needed for their own camp." % sim.neighbor_aid_spell
		CampSimulation.NeighborAidDecision.HOME_RECOVERED:
			result = "Dry spell %d: home restocked before the neighbors sent help." % sim.neighbor_aid_spell
	_aid_status.text = result
	_aid_status.visible = not result.is_empty()
