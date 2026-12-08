extends Node3D
class_name RTSCamera

signal overview_requested

@export var move_speed: float = 22.0
@export var zoom_step: float = 2.0
@export var min_zoom: float = 12.0
@export var max_zoom: float = 38.0
@export var edge_padding: float = 12.0
@export var pan_bounds: Vector2 = Vector2(52.0, 52.0)
@export var look_sensitivity: float = 0.005
@export var allow_world_overview: bool = false

@onready var camera: Camera3D = $Camera3D

var _dragging: bool = false
var _looking: bool = false
var _pitch: float
var _zoom: float
var _previous_mouse_mode: Input.MouseMode

func _ready() -> void:
	_zoom = camera.position.length()
	_pitch = atan2(camera.position.y, camera.position.z)
	_update_camera()
	get_window().focus_exited.connect(_cancel_drag)

func checkpoint_state() -> Dictionary:
	return {"position": global_position, "yaw": rotation.y, "pitch": _pitch, "zoom": _zoom}

func restore_checkpoint(state: Dictionary) -> void:
	_cancel_drag()
	global_position = state["position"]
	rotation.y = state["yaw"]
	_pitch = state["pitch"]
	_zoom = state["zoom"]
	_update_camera()

func set_navigation_enabled(enabled: bool) -> void:
	if not enabled:
		_cancel_drag()
	set_process(enabled)
	set_process_input(enabled)
	set_process_unhandled_input(enabled)

func _process(delta: float) -> void:
	var direction := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.y += 1.0

	if direction.length_squared() > 0.0:
		var forward := Vector3(camera.global_basis.z.x, 0.0, camera.global_basis.z.z).normalized()
		var right := Vector3(camera.global_basis.x.x, 0.0, camera.global_basis.x.z).normalized()
		var movement := (right * direction.x + forward * direction.y).normalized()
		global_position += movement * move_speed * delta

	if not _dragging and not _looking and get_window().has_focus():
		_apply_edge_pan(delta)
	_clamp_to_terrain()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT and _looking:
			_stop_look()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = false
	elif event is InputEventMouseMotion and _looking:
		rotation.y = wrapf(rotation.y - event.screen_relative.x * look_sensitivity, -PI, PI)
		_pitch = clampf(_pitch - event.screen_relative.y * look_sensitivity, deg_to_rad(15.0), deg_to_rad(80.0))
		_update_camera()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_dragging = false
			_looking = true
			_previous_mouse_mode = Input.mouse_mode
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_MIDDLE and not _looking:
			_dragging = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(_zoom - zoom_step)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if allow_world_overview and is_equal_approx(_zoom, max_zoom):
				overview_requested.emit()
				get_viewport().set_input_as_handled()
			else:
				_set_zoom(_zoom + zoom_step)
	elif event is InputEventMouseMotion and _dragging:
		var right := Vector3(camera.global_basis.x.x, 0.0, camera.global_basis.x.z).normalized()
		var forward := Vector3(camera.global_basis.z.x, 0.0, camera.global_basis.z.z).normalized()
		global_position += (-right * event.relative.x - forward * event.relative.y) * 0.045

func _set_zoom(distance: float) -> void:
	_zoom = clampf(distance, min_zoom, max_zoom)
	_update_camera()

func _update_camera() -> void:
	camera.position = Vector3(0.0, sin(_pitch), cos(_pitch)) * _zoom
	camera.rotation.x = -_pitch

func _stop_look() -> void:
	_looking = false
	Input.mouse_mode = _previous_mouse_mode

func _cancel_drag() -> void:
	_dragging = false
	if _looking:
		_stop_look()

func _exit_tree() -> void:
	_cancel_drag()

func _apply_edge_pan(delta: float) -> void:
	var viewport := get_viewport()
	var mouse := viewport.get_mouse_position()
	var bounds := viewport.get_visible_rect()
	if not bounds.has_point(mouse):
		return
	var size := bounds.size
	var direction := Vector2.ZERO
	if mouse.x <= edge_padding:
		direction.x -= 1.0
	elif mouse.x >= size.x - edge_padding:
		direction.x += 1.0
	if mouse.y <= edge_padding:
		direction.y -= 1.0
	elif mouse.y >= size.y - edge_padding:
		direction.y += 1.0
	if direction.length_squared() > 0.0:
		var forward := Vector3(camera.global_basis.z.x, 0.0, camera.global_basis.z.z).normalized()
		var right := Vector3(camera.global_basis.x.x, 0.0, camera.global_basis.x.z).normalized()
		global_position += (right * direction.x + forward * direction.y).normalized() * move_speed * delta

func _clamp_to_terrain() -> void:
	global_position.x = clampf(global_position.x, -pan_bounds.x, pan_bounds.x)
	global_position.z = clampf(global_position.z, -pan_bounds.y, pan_bounds.y)
