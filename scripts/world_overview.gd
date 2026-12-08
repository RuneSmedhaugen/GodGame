extends Control

const Atlas = preload("res://scripts/world_atlas.gd")
const FirstFlame = preload("res://scripts/first_flame_simulation.gd")
const ClearingView = preload("res://scripts/first_flame_view.gd")
const BACKGROUND := Color("#0d1b23")
const OCEAN := Color("#173443")
const INK := Color("#ece3c8")
const MUTED := Color("#a5bfbc")
const PIN := Color("#ffe7a0")

@onready var _camera: RTSCamera = %CameraRig
@onready var _local_hud: CanvasLayer = %HUD
@onready var _clock: SimulationClock = %SimulationClock
@onready var _back: Button = $Back
@onready var _clearing: ClearingView = %Clearing
@onready var _recipient: OptionButton = $Guidance/Resident
@onready var _destination: OptionButton = $Guidance/Destination
@onready var _whisper: Button = $Guidance/Whisper
@onready var _status: Label = $GuidanceStatus

var _selected: String = Atlas.STARTING_REGION_ID
var _selected_name: String = "Starting island"
var _map_rect := Rect2()
var _map_scale: float = 1.0
var _display_time: String = ""
var _trade_route_visible: bool = false
var _coastal_trade_visible: bool = false
var _dried_trade_visible: bool = false
var _ridge_visible: bool = false

func _ready() -> void:
	_camera.overview_requested.connect(open)
	_local_hud.get_node("Actions/WorldMap").pressed.connect(open)
	_back.pressed.connect(close)
	_clock.time_changed.connect(_on_clock_changed)
	for resident in _clearing.simulation.residents:
		_recipient.add_item(resident.display_name)
	for name_ in FirstFlame.SCOUT_NAMES:
		_destination.add_item(name_)
	_recipient.item_selected.connect(_on_selection_changed)
	_destination.item_selected.connect(_on_selection_changed)
	_whisper.pressed.connect(_send_whisper)
	_clearing.updated.connect(_refresh_guidance)
	resized.connect(queue_redraw)

func open() -> void:
	if visible:
		return
	_camera.set_navigation_enabled(false)
	_local_hud.hide()
	show()
	_refresh_guidance()
	_update_display_time()
	queue_redraw()

func close() -> void:
	if not visible:
		return
	hide()
	_local_hud.show()
	_camera.set_navigation_enabled(true)

func _on_clock_changed(_day: int, _hour: float) -> void:
	if visible:
		_update_display_time()

func _on_selection_changed(_index: int) -> void:
	_refresh_guidance()
	queue_redraw()

func _send_whisper() -> void:
	_clearing.simulation.suggest_scout_destination(_recipient.selected, _destination.selected)
	_refresh_guidance()

func _refresh_guidance() -> void:
	if not visible:
		return
	if _trade_route_visible != _clearing.simulation.regular_trade_route:
		_trade_route_visible = _clearing.simulation.regular_trade_route
		queue_redraw()
	var coastal_trade: bool = _clearing.simulation.coastal_camp.completed_trades > 0
	if _coastal_trade_visible != coastal_trade:
		_coastal_trade_visible = coastal_trade
		queue_redraw()
	var dried_trade: bool = _clearing.simulation.coastal_camp.completed_birch_trades > 0
	if _dried_trade_visible != dried_trade:
		_dried_trade_visible = dried_trade
		queue_redraw()
	var ridge_founded: bool = _clearing.simulation.ridge.founded()
	if _ridge_visible != ridge_founded:
		_ridge_visible = ridge_founded
		queue_redraw()
	var sim := _clearing.simulation
	var neighbor_name: String = sim.camp_name(FirstFlame.FoodNames.Camp.BIRCH) if sim.camp_present(FirstFlame.FoodNames.Camp.BIRCH) else FirstFlame.SCOUT_NAMES[FirstFlame.NEIGHBOR_SCOUT_INDEX]
	if _destination.get_item_text(FirstFlame.NEIGHBOR_SCOUT_INDEX) != neighbor_name:
		_destination.set_item_text(FirstFlame.NEIGHBOR_SCOUT_INDEX, neighbor_name)
	var resident := _clearing.simulation.residents[_recipient.selected]
	_whisper.disabled = resident.task in [FirstFlame.Task.RIDGE_SETTLER, FirstFlame.Task.VISITING_RIDGE] or resident.suggested_scout_site != -1 or resident.guided_scout_trip
	_status.text = resident.scouting_whisper_status
	if _status.text.is_empty():
		_status.text = "Suggest a destination on the starting island."

func _update_display_time() -> void:
	var time: String = "%s  ·  %s" % [_clock.get_clock_text(), _clock.get_speed_text()]
	if time != _display_time:
		_display_time = time
		queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.is_command_or_control_pressed():
		return
	if event.keycode == KEY_M:
		if visible:
			close()
		else:
			open()
	elif event.keycode == KEY_ESCAPE and visible:
		close()
	else:
		return
	get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		accept_event()
		close()
		return
	if event.button_index != MOUSE_BUTTON_LEFT or not _map_rect.has_point(event.position):
		return
	var point: Vector2 = (event.position - _map_rect.position) / _map_scale
	# Give the camp pin and the nearby scouting markers distinct hit areas.
	if (point - Atlas.VALLEY_POSITION).length() * _map_scale <= 5.0:
		accept_event()
		close()
		return
	var nearest: int = -1
	var nearest_distance: float = 9.0
	for index: int in range(FirstFlame.SCOUT_SITES.size()):
		var distance: float = point.distance_to(Atlas.from_local(FirstFlame.SCOUT_SITES[index])) * _map_scale
		if distance < nearest_distance:
			nearest = index
			nearest_distance = distance
	if nearest != -1:
		_destination.select(nearest)
		_on_selection_changed(nearest)
		accept_event()
		return
	if (point - Atlas.VALLEY_POSITION).length() * _map_scale <= 13.0:
		accept_event()
		close()
		return
	for region: Dictionary in Atlas.REGIONS:
		if Geometry2D.is_point_in_polygon(point, PackedVector2Array(region["coast"])):
			_selected = region["id"]
			_selected_name = region["name"]
			queue_redraw()
			accept_event()
			return

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	var available: Vector2 = Vector2(maxf(1.0, size.x - 64.0), maxf(1.0, size.y - 168.0))
	_map_scale = minf(available.x / Atlas.SIZE.x, available.y / Atlas.SIZE.y)
	var map_size: Vector2 = Atlas.SIZE * _map_scale
	_map_rect = Rect2(Vector2((size.x - map_size.x) * 0.5, 89.0 + (available.y - map_size.y) * 0.5), map_size)
	draw_rect(_map_rect, OCEAN)
	draw_set_transform(_map_rect.position, 0.0, Vector2.ONE * _map_scale)
	_draw_geography()
	draw_set_transform(Vector2.ZERO)
	draw_rect(_map_rect, Color("#5e7e7e"), false, 1.0)
	_text(Vector2(32, 44), "World map", 29, INK)
	_text(Vector2(32, 69), "Choose a scouting marker or scroll in to return", 17, MUTED)
	_text(Vector2(32, size.y - 41.0), _selected_name, 21, INK)
	var detail: String = "Camp and east beach" if _selected == Atlas.STARTING_REGION_ID else "Mapped coast · Local terrain to come"
	_text(Vector2(32, size.y - 17.0), detail, 16, MUTED)
	var text_width: float = ThemeDB.fallback_font.get_string_size(_display_time, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	_text(Vector2(size.x - text_width - 32.0, size.y - 21.0), _display_time, 17, MUTED)

func _draw_geography() -> void:
	var grid_color := Color("#294553")
	for x: int in range(100, int(Atlas.SIZE.x), 100):
		draw_line(Vector2(x, 0), Vector2(x, Atlas.SIZE.y), grid_color, 1.0)
	for y: int in range(80, int(Atlas.SIZE.y), 80):
		draw_line(Vector2(0, y), Vector2(Atlas.SIZE.x, y), grid_color, 1.0)
	for region: Dictionary in Atlas.REGIONS:
		var coast := PackedVector2Array(region["coast"])
		var is_selected: bool = region["id"] == _selected
		var ground: Color = region["color"]
		draw_colored_polygon(coast, ground.lightened(0.08) if is_selected else ground)
		coast.append(coast[0])
		draw_polyline(coast, PIN if is_selected else Color("#8da594"), 3.0 if is_selected else 1.8, true)
		var label_position: Vector2 = region["label"]
		var name: String = region["name"]
		var width: float = ThemeDB.fallback_font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		_text(label_position - Vector2(width * 0.5, 0), name, 23, INK)

	var camp: Vector2 = Atlas.VALLEY_POSITION
	var beach: Vector2 = Atlas.from_local(FirstFlame.COAST_SITE)
	if _trade_route_visible:
		draw_line(camp, Atlas.from_local(FirstFlame.NEIGHBOR_SITE), Color("#f0b975"), 2.7, true)
	draw_line(camp, beach, Color("#ddd1a3"), 1.7, true)
	if _coastal_trade_visible:
		var tidepool: Vector2 = Atlas.from_local(FirstFlame.CoastalCamp.SITE)
		draw_line(camp, tidepool, Color("#93d4b4"), 2.7, true)
		draw_circle(tidepool, 3.4, Color("#93d4b4"))
	if _dried_trade_visible:
		var birch: Vector2 = Atlas.from_local(FirstFlame.NEIGHBOR_SITE)
		var offset: Vector2 = (birch - camp).normalized().orthogonal() * 3.0
		draw_dashed_line(camp + offset, birch + offset, Color("#93d4b4"), 2.0, 4.0)
	draw_circle(beach, 3.4, Color("#efc88e"))
	draw_circle(camp, 13.0, Color("#fce7a133"), true, -1.0, true)
	draw_circle(camp, 6.0, PIN, true, -1.0, true)
	draw_arc(camp, 13.0, 0, TAU, 36, PIN, 1.4, true)
	for index: int in range(FirstFlame.SCOUT_SITES.size()):
		var point: Vector2 = Atlas.from_local(FirstFlame.SCOUT_SITES[index])
		var selected: bool = index == _destination.selected
		draw_circle(point, 5.0, Color("#f6e5a7") if selected else Color("#bfe8d4"))
		if selected:
			draw_arc(point, 8.5, 0.0, TAU, 22, PIN, 1.7, true)
		if index == FirstFlame.NEIGHBOR_SCOUT_INDEX and _clearing.simulation.neighbor_contact_reported:
			draw_rect(Rect2(point - Vector2(4, 4), Vector2(8, 8)), Color("#bfe8d4"))
	if _ridge_visible:
		var ridge: Vector2 = Atlas.from_local(FirstFlame.RidgeSettlement.SITE)
		draw_rect(Rect2(ridge - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color("#d3c5ee"))

func _text(at: Vector2, caption: String, font_size: int, tint: Color) -> void:
	draw_string(ThemeDB.fallback_font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)
