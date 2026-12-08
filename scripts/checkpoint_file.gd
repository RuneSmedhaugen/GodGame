extends RefCounted

const MAX_SAVE_BYTES: int = 16 * 1024 * 1024

static func write(path: String, snapshot: Dictionary) -> Error:
	var temporary_path: String = "%s.%d.tmp" % [path, OS.get_process_id()]
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_var(snapshot, false)
	file.flush()
	var result: Error = file.get_error()
	if result == OK and file.get_position() > MAX_SAVE_BYTES:
		result = ERR_OUT_OF_MEMORY
	file.close()
	var absolute_temp: String = ProjectSettings.globalize_path(temporary_path)
	if result == OK:
		result = DirAccess.rename_absolute(absolute_temp, ProjectSettings.globalize_path(path))
	if result != OK:
		DirAccess.remove_absolute(absolute_temp)
	return result

static func read(path: String, version: int) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "Could not open the checkpoint."}
	if file.get_length() > MAX_SAVE_BYTES:
		return {"error": "The checkpoint is too large to load."}
	var snapshot: Variant = file.get_var(false)
	if file.get_error() != OK or not snapshot is Dictionary:
		return {"error": "The checkpoint could not be read."}
	if snapshot.get("version") != version:
		return {"error": "This checkpoint uses a different save version."}
	if not _valid_clock(snapshot.get("clock")) or not _valid_camera(snapshot.get("camera")):
		return {"error": "The checkpoint is incomplete or damaged."}
	return snapshot

static func read_fields(source: Object, fields: Array[String]) -> Dictionary:
	var values := {}
	for field: String in fields:
		values[field] = source.get(field)
	return values

static func write_fields(target: Object, fields: Array[String], values: Variant) -> bool:
	if not values is Dictionary:
		return false
	for field: String in fields:
		var value: Variant = values.get(field)
		if typeof(value) != typeof(target.get(field)):
			return false
		if value is float and not is_finite(value):
			return false
		if value is Vector2 and not value.is_finite():
			return false
		target.set(field, value)
	return true

static func _valid_clock(state: Variant) -> bool:
	return state is Dictionary \
		and state.get("tick") is int and state["tick"] >= 0 \
		and state.get("pending_seconds") is float and is_finite(state["pending_seconds"]) and state["pending_seconds"] >= 0.0 \
		and state.get("starting_hour") is float and is_finite(state["starting_hour"]) \
		and state.get("day_length") is float and is_finite(state["day_length"]) and state["day_length"] > 0.0 \
		and state.get("speed_index") is int and state["speed_index"] >= 0 and state["speed_index"] < SimulationClock.SPEEDS.size() \
		and state.get("resume_speed_index") is int and state["resume_speed_index"] > 0 and state["resume_speed_index"] < SimulationClock.SPEEDS.size()

static func _valid_camera(state: Variant) -> bool:
	return state is Dictionary \
		and state.get("position") is Vector3 and state["position"].is_finite() \
		and state.get("yaw") is float and is_finite(state["yaw"]) \
		and state.get("pitch") is float and is_finite(state["pitch"]) \
		and state.get("zoom") is float and is_finite(state["zoom"]) and state["zoom"] > 0.0
