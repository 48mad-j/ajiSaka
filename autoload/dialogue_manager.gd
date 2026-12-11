extends Node

signal flag_changed(flag_name: String, value: Variant)
signal flags_reset()

var dialogue_flags: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func set_flag(flag_name: String, val: Variant = true) -> void:
	var key: String = flag_name.strip_edges()
	if key.is_empty():
		return
	var prev_exists: bool = dialogue_flags.has(key)
	var prev_val: Variant = dialogue_flags.get(key, null)
	dialogue_flags[key] = val
	if not prev_exists or prev_val != val:
		flag_changed.emit(key, val)


func get_flag(flag_name: String, default_val: Variant = false) -> Variant:
	var key: String = flag_name.strip_edges()
	if key.is_empty():
		return default_val
	return dialogue_flags.get(key, default_val)


func has_flag(flag_name: String) -> bool:
	var key: String = flag_name.strip_edges()
	return not key.is_empty() and dialogue_flags.has(key)


func clear_flag(flag_name: String) -> void:
	var key: String = flag_name.strip_edges()
	if dialogue_flags.erase(key):
		flag_changed.emit(key, false)


func reset_flags() -> void:
	dialogue_flags.clear()
	flags_reset.emit()


func get_all_flags() -> Dictionary:
	return dialogue_flags.duplicate(true)


func to_save_dict() -> Dictionary:
	return dialogue_flags.duplicate(true)


func load_from_save_dict(data: Dictionary) -> void:
	dialogue_flags = data.duplicate(true)
	for flag_key: Variant in dialogue_flags.keys():
		flag_changed.emit(str(flag_key), dialogue_flags[flag_key])
