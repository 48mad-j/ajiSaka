extends Node

signal save_completed(success: bool)
signal save_loaded(success: bool, used_backup: bool)
signal save_recovery_notice(message: String)

const SAVE_PATH: String = "user://save_data.cfg"
const BACKUP_PATH: String = "user://save_data.bak"
const SCHEMA_VERSION: int = 4

var last_recovery_message: String = ""
var last_load_used_backup: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func save_game() -> bool:
	if GameManager == null or AksaraLearningManager == null or DialogueManager == null:
		save_completed.emit(false)
		return false

	# Backup existing valid save before overwriting
	if FileAccess.file_exists(SAVE_PATH):
		var existing_check: Dictionary = _validate_save_file(SAVE_PATH)
		if bool(existing_check["valid"]):
			_copy_file_bytes(SAVE_PATH, BACKUP_PATH)

	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("meta", "schema_version", SCHEMA_VERSION)
	cfg.set_value("meta", "saved_at_unix", int(Time.get_unix_time_from_system()))

	cfg.set_value("progress", "last_level", clampi(GameManager.current_level, 1, 3))
	cfg.set_value("progress", "checkpoint_id", GameManager.checkpoint_id)
	cfg.set_value("progress", "checkpoint_pos", GameManager.checkpoint_pos)
	cfg.set_value("progress", "level3_udheng_progress", GameManager.level3_udheng_progress)
	cfg.set_value("progress", "current_hp", clampi(GameManager.hp, 1, GameManager.max_hp))
	cfg.set_value("progress", "max_hp", GameManager.max_hp)
	cfg.set_value("progress", "score", GameManager.score)
	cfg.set_value("progress", "collected_lontar", Array(GameManager.collected_lontar))
	cfg.set_value("progress", "all_20_aksara_unlocked", GameManager.all_20_aksara_unlocked)
	cfg.set_value("progress", "total_game_overs", GameManager.total_game_overs)
	cfg.set_value("progress", "level_stats", GameManager.level_stats.duplicate(true))

	cfg.set_value("aksara", "aksara_data", AksaraLearningManager.to_save_dict())
	cfg.set_value("dialogue", "dialogue_flags", DialogueManager.to_save_dict())

	var score_components: Dictionary = AksaraLearningManager.get_score_breakdown()
	GameManager.saved_score_components = score_components.duplicate(true)
	cfg.set_value("score", "score_components", score_components)

	var err: Error = cfg.save(SAVE_PATH)
	var ok: bool = (err == OK)
	if ok and not FileAccess.file_exists(BACKUP_PATH):
		_copy_file_bytes(SAVE_PATH, BACKUP_PATH)
	save_completed.emit(ok)
	return ok


func has_valid_save() -> bool:
	var primary: Dictionary = _validate_save_file(SAVE_PATH)
	if bool(primary["valid"]):
		return true
	var backup: Dictionary = _validate_save_file(BACKUP_PATH)
	return bool(backup["valid"])


func load_game() -> bool:
	last_recovery_message = ""
	last_load_used_backup = false

	var primary: Dictionary = _validate_save_file(SAVE_PATH)
	if bool(primary["valid"]):
		var applied: bool = _apply_validated_config(primary["cfg"] as ConfigFile)
		if applied:
			save_loaded.emit(true, false)
			return true

	# Primary file missing, corrupt, or invalid schema -> try backup
	var backup: Dictionary = _validate_save_file(BACKUP_PATH)
	if bool(backup["valid"]):
		var applied_backup: bool = _apply_validated_config(backup["cfg"] as ConfigFile)
		if applied_backup:
			_copy_file_bytes(BACKUP_PATH, SAVE_PATH)
			last_load_used_backup = true
			last_recovery_message = "Berkas simpanan utama rusak/tidak cocok. Progres berhasil dipulihkan dari cadangan (backup)!"
			save_recovery_notice.emit(last_recovery_message)
			save_loaded.emit(true, true)
			return true

	# Both primary & backup unavailable/invalid -> safe reset without crash
	var had_corrupt_files: bool = FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH)
	_reset_to_safe_defaults()
	if had_corrupt_files:
		last_recovery_message = "Berkas simpanan tidak dapat dibaca atau versinya tidak cocok. Progres direset aman ke pengaturan awal."
		save_recovery_notice.emit(last_recovery_message)
	save_loaded.emit(false, false)
	return false


func consume_recovery_message() -> String:
	var msg: String = last_recovery_message
	last_recovery_message = ""
	return msg


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	if FileAccess.file_exists(BACKUP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP_PATH))
	last_recovery_message = ""
	last_load_used_backup = false


func _validate_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"valid": false, "cfg": null, "error": "missing"}

	var cfg: ConfigFile = ConfigFile.new()
	var parse_err: Error = cfg.load(path)
	if parse_err != OK:
		return {"valid": false, "cfg": null, "error": "parse_error"}

	if not cfg.has_section_key("meta", "schema_version"):
		return {"valid": false, "cfg": null, "error": "missing_schema_version"}
	var version_val: Variant = cfg.get_value("meta", "schema_version", -1)
	if not (version_val is int) or int(version_val) != SCHEMA_VERSION:
		return {"valid": false, "cfg": null, "error": "schema_version_mismatch"}

	# Required progress keys
	var required_progress_keys: PackedStringArray = [
		"last_level",
		"checkpoint_id",
		"current_hp",
		"collected_lontar"
	]
	for req_key: String in required_progress_keys:
		if not cfg.has_section_key("progress", req_key):
			return {"valid": false, "cfg": null, "error": "missing_progress_" + req_key}

	var lvl_val: Variant = cfg.get_value("progress", "last_level", 0)
	if not (lvl_val is int) or int(lvl_val) < 1 or int(lvl_val) > 3:
		return {"valid": false, "cfg": null, "error": "invalid_last_level"}

	var cp_id_val: Variant = cfg.get_value("progress", "checkpoint_id", null)
	if not (cp_id_val is String):
		return {"valid": false, "cfg": null, "error": "invalid_checkpoint_id"}

	var hp_val: Variant = cfg.get_value("progress", "current_hp", -1)
	if not (hp_val is int) or int(hp_val) < 0 or int(hp_val) > 10:
		return {"valid": false, "cfg": null, "error": "invalid_current_hp"}

	var lontar_val: Variant = cfg.get_value("progress", "collected_lontar", null)
	if not (lontar_val is Array):
		return {"valid": false, "cfg": null, "error": "invalid_collected_lontar"}

	# Required aksara_data
	if not cfg.has_section_key("aksara", "aksara_data"):
		return {"valid": false, "cfg": null, "error": "missing_aksara_data"}
	var aksara_val: Variant = cfg.get_value("aksara", "aksara_data", null)
	if not (aksara_val is Dictionary) or (aksara_val as Dictionary).is_empty():
		return {"valid": false, "cfg": null, "error": "invalid_aksara_data"}

	# Required dialogue_flags
	if not cfg.has_section_key("dialogue", "dialogue_flags"):
		return {"valid": false, "cfg": null, "error": "missing_dialogue_flags"}
	var flags_val: Variant = cfg.get_value("dialogue", "dialogue_flags", null)
	if not (flags_val is Dictionary):
		return {"valid": false, "cfg": null, "error": "invalid_dialogue_flags"}

	# Required score_components (A/P/E)
	if not cfg.has_section_key("score", "score_components"):
		return {"valid": false, "cfg": null, "error": "missing_score_components"}
	var score_comp_val: Variant = cfg.get_value("score", "score_components", null)
	if not (score_comp_val is Dictionary):
		return {"valid": false, "cfg": null, "error": "invalid_score_components"}
	var sc_dict: Dictionary = score_comp_val as Dictionary
	if not sc_dict.has("A") or not sc_dict.has("P") or not sc_dict.has("E"):
		return {"valid": false, "cfg": null, "error": "incomplete_score_components"}

	return {"valid": true, "cfg": cfg, "error": ""}


func _apply_validated_config(cfg: ConfigFile) -> bool:
	if cfg == null or GameManager == null or AksaraLearningManager == null or DialogueManager == null:
		return false

	var aksara_dict: Dictionary = cfg.get_value("aksara", "aksara_data", {}) as Dictionary
	if not AksaraLearningManager.load_from_save_dict(aksara_dict):
		return false

	var flags_dict: Dictionary = cfg.get_value("dialogue", "dialogue_flags", {}) as Dictionary
	DialogueManager.load_from_save_dict(flags_dict)

	GameManager.current_level = clampi(int(cfg.get_value("progress", "last_level", 1)), 1, 3)
	GameManager.is_tutorial_mode = (GameManager.current_level == 1)
	GameManager.max_hp = maxi(5, int(cfg.get_value("progress", "max_hp", 5)))
	var loaded_hp: int = int(cfg.get_value("progress", "current_hp", GameManager.max_hp))
	GameManager.hp = clampi(loaded_hp if loaded_hp > 0 else GameManager.max_hp, 1, GameManager.max_hp)
	GameManager.checkpoint_id = str(cfg.get_value("progress", "checkpoint_id", ""))
	var cp_pos_raw: Variant = cfg.get_value("progress", "checkpoint_pos", Vector2.ZERO)
	GameManager.checkpoint_pos = cp_pos_raw as Vector2 if cp_pos_raw is Vector2 else Vector2.ZERO
	GameManager.level3_udheng_progress = clampi(int(cfg.get_value("progress", "level3_udheng_progress", 0)), 0, 4)
	GameManager.score = maxi(0, int(cfg.get_value("progress", "score", 0)))
	GameManager.all_20_aksara_unlocked = bool(cfg.get_value("progress", "all_20_aksara_unlocked", false))
	GameManager.total_game_overs = maxi(0, int(cfg.get_value("progress", "total_game_overs", 0)))

	var lontar_raw: Array = cfg.get_value("progress", "collected_lontar", []) as Array
	GameManager.collected_lontar.clear()
	for item: Variant in lontar_raw:
		var aksara_str: String = str(item)
		if not aksara_str.is_empty() and not GameManager.collected_lontar.has(aksara_str):
			GameManager.collected_lontar.append(aksara_str)

	var stats_raw: Variant = cfg.get_value("progress", "level_stats", {})
	GameManager.level_stats = (stats_raw as Dictionary).duplicate(true) if stats_raw is Dictionary else {}

	var sc_raw: Dictionary = cfg.get_value("score", "score_components", {"A": 0.0, "P": 0.0, "E": 0.0, "S": 0.0}) as Dictionary
	GameManager.saved_score_components = sc_raw.duplicate(true)

	GameManager.hp_changed.emit(GameManager.hp)
	GameManager.score_changed.emit(GameManager.score)
	GameManager.collection_updated.emit()
	return true


func _reset_to_safe_defaults() -> void:
	if GameManager != null:
		GameManager.start_new_game()
	else:
		if AksaraLearningManager != null:
			AksaraLearningManager.reset_all()
		if DialogueManager != null:
			DialogueManager.reset_flags()


func _copy_file_bytes(src_path: String, dst_path: String) -> bool:
	var src_file: FileAccess = FileAccess.open(src_path, FileAccess.READ)
	if src_file == null:
		return false
	var bytes: PackedByteArray = src_file.get_buffer(src_file.get_length())
	src_file.close()

	var dst_file: FileAccess = FileAccess.open(dst_path, FileAccess.WRITE)
	if dst_file == null:
		return false
	dst_file.store_buffer(bytes)
	dst_file.close()
	return true
