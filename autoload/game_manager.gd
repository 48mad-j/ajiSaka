extends Node

enum GameState {
	PLAYING,
	PAUSED,
	CUTSCENE,
	GAMEOVER
}

signal state_changed(new_state: GameState)
signal hp_changed(new_hp: int)
signal damage_taken(amount: int, remaining_hp: int, source_pos: Vector2)
signal score_changed(new_score: int)
signal lontar_collected(aksara_name: String)
signal level_completed(stars: int)
signal all_aksara_unlocked()
signal game_over()
signal collection_updated()
signal audio_settings_changed()
signal mobile_controls_changed(enabled: bool)

const LEVEL_1_REQUIRED_LONTAR: int = 3
const GLOBAL_MAX_HP: int = 5
const LEVEL_SCENE_PATHS: Dictionary = {
	1: "res://scenes/levels/level_1_majethi.tscn",
	2: "res://scenes/levels/level_2_medangkamulan.tscn",
	3: "res://scenes/levels/level_3_udheng.tscn"
}

const AKSARA_FILE_INDEX: Dictionary = {
	"Ha": "01_ha",
	"Na": "02_na",
	"Ca": "03_ca",
	"Ra": "04_ra",
	"Ka": "05_ka",
	"Da": "06_da",
	"Ta": "07_ta",
	"Sa": "08_sa",
	"Wa": "09_wa",
	"La": "10_la",
	"Pa": "11_pa",
	"Dha": "12_dha",
	"Ja": "13_ja",
	"Ya": "14_ya",
	"Nya": "15_nya",
	"Ma": "16_ma",
	"Ga": "17_ga",
	"Ba": "18_ba",
	"Tha": "19_tha",
	"Nga": "20_nga"
}

var state: GameState = GameState.PLAYING
var hp: int = GLOBAL_MAX_HP
var max_hp: int = GLOBAL_MAX_HP
var score: int = 0
var current_level: int = 1
var is_tutorial_mode: bool = true
var collected_lontar: Array[String] = []
var checkpoint_id: String = ""
var checkpoint_pos: Vector2 = Vector2.ZERO
var level3_udheng_progress: int = 0
var all_20_aksara_unlocked: bool = false
var level_stats: Dictionary = {}
var total_game_overs: int = 0
var pending_load_from_save: bool = false
var saved_score_components: Dictionary = {"A": 0.0, "P": 0.0, "E": 0.0, "S": 0.0}
var _aksara_texture_cache: Dictionary = {}

# Backward-compatible audio property bridges forwarding to AudioManager
var bgm_volume: float:
	get:
		return AudioManager.bgm_volume if AudioManager != null else 0.8
	set(value):
		if AudioManager != null:
			AudioManager.set_bgm_volume(value)

var sfx_volume: float:
	get:
		return AudioManager.sfx_volume if AudioManager != null else 1.0
	set(value):
		if AudioManager != null:
			AudioManager.set_sfx_volume(value)

var is_muted: bool:
	get:
		return AudioManager.is_muted if AudioManager != null else false
	set(value):
		if AudioManager != null:
			AudioManager.set_mute(value)

var show_mobile_controls: bool:
	get:
		return AudioManager.show_mobile_controls if AudioManager != null else false
	set(value):
		if AudioManager != null:
			AudioManager.set_show_mobile_controls(value)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_tree() != null:
		get_tree().set_quit_on_go_back(false)
	if AudioManager != null:
		if not AudioManager.audio_settings_changed.is_connected(_on_audio_settings_changed):
			AudioManager.audio_settings_changed.connect(_on_audio_settings_changed)
		if not AudioManager.mobile_controls_changed.is_connected(_on_mobile_controls_changed):
			AudioManager.mobile_controls_changed.connect(_on_mobile_controls_changed)


func _exit_tree() -> void:
	if AudioManager != null:
		if AudioManager.audio_settings_changed.is_connected(_on_audio_settings_changed):
			AudioManager.audio_settings_changed.disconnect(_on_audio_settings_changed)
		if AudioManager.mobile_controls_changed.is_connected(_on_mobile_controls_changed):
			AudioManager.mobile_controls_changed.disconnect(_on_mobile_controls_changed)


func _on_audio_settings_changed() -> void:
	audio_settings_changed.emit()


func _on_mobile_controls_changed(enabled: bool) -> void:
	mobile_controls_changed.emit(enabled)


# --- Backward-compatible audio wrappers forwarding to AudioManager ---

func play_bgm(file_base_name: String, fade_duration: float = 0.5) -> bool:
	if AudioManager == null:
		return false
	return AudioManager.play_bgm(file_base_name, fade_duration)


func stop_bgm(fade_duration: float = 0.5) -> void:
	if AudioManager != null:
		AudioManager.stop_bgm(fade_duration)


func get_current_bgm_name() -> String:
	if AudioManager == null:
		return ""
	return AudioManager.get_current_bgm_name()


func play_sfx(file_base_name: String) -> bool:
	if AudioManager == null:
		return false
	return AudioManager.play_sfx(file_base_name)


func play_aksara_voice(aksara_name: String) -> bool:
	if AudioManager == null:
		return false
	return AudioManager.play_aksara_voice(aksara_name)


func play_hanacaraka_song() -> bool:
	if AudioManager == null:
		return false
	return AudioManager.play_hanacaraka_song()


func stop_aksara_voice() -> void:
	if AudioManager != null:
		AudioManager.stop_aksara_voice()


func play_warning_sfx() -> void:
	if AudioManager != null:
		AudioManager.play_warning_sfx()


func set_bgm_volume(linear_val: float) -> void:
	if AudioManager != null:
		AudioManager.set_bgm_volume(linear_val)


func set_sfx_volume(linear_val: float) -> void:
	if AudioManager != null:
		AudioManager.set_sfx_volume(linear_val)


func set_mute(muted: bool) -> void:
	if AudioManager != null:
		AudioManager.set_mute(muted)


func is_mobile_platform() -> bool:
	if AudioManager == null:
		return false
	return AudioManager.is_mobile_platform()


func set_show_mobile_controls(enabled: bool) -> void:
	if AudioManager != null:
		AudioManager.set_show_mobile_controls(enabled)


func save_audio_settings() -> void:
	if AudioManager != null:
		AudioManager.save_audio_settings()


func load_audio_settings() -> void:
	if AudioManager != null:
		AudioManager.load_audio_settings()


func resolve_audio_path(file_base_name: String, search_dirs: PackedStringArray) -> String:
	if AudioManager == null:
		return ""
	return AudioManager.resolve_audio_path(file_base_name, search_dirs)


func resolve_aksara_audio_path(aksara_name: String) -> String:
	if AudioManager == null:
		return ""
	return AudioManager.resolve_aksara_audio_path(aksara_name)


# --- Aksara Texture Helpers ---

func get_aksara_texture_path(aksara_name: String, active: bool = false) -> String:
	if not AKSARA_FILE_INDEX.has(aksara_name):
		return "res://assets/sprites/aksara/tile_gold_blank.png" if active else "res://assets/sprites/aksara/tile_stone_blank.png"
	var slug: String = str(AKSARA_FILE_INDEX[aksara_name])
	var suffix: String = "_active" if active else ""
	return "res://assets/sprites/aksara/aksara_%s%s.png" % [slug, suffix]


func get_aksara_texture(aksara_name: String, active: bool = false) -> Texture2D:
	var path: String = get_aksara_texture_path(aksara_name, active)
	if _aksara_texture_cache.has(path):
		return _aksara_texture_cache[path] as Texture2D
	var tex: Texture2D = load(path) as Texture2D
	_aksara_texture_cache[path] = tex
	return tex


# --- Game State & Level Flow ---

func set_state(new_state: GameState) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)


func get_level_scene_path(level_number: int) -> String:
	var clamped: int = clampi(level_number, 1, 3)
	return str(LEVEL_SCENE_PATHS.get(clamped, LEVEL_SCENE_PATHS[1]))


func transition_to_level(level_number: int) -> Error:
	var target_path: String = get_level_scene_path(level_number)
	if get_tree() == null:
		return ERR_UNAVAILABLE
	get_tree().paused = false
	set_state(GameState.PLAYING)
	return get_tree().change_scene_to_file(target_path)


func continue_saved_game() -> bool:
	if SaveManager == null or get_tree() == null:
		return false
	if not SaveManager.load_game():
		return false
	pending_load_from_save = true
	get_tree().paused = false
	set_state(GameState.PLAYING)
	var err: Error = get_tree().change_scene_to_file(get_level_scene_path(current_level))
	return err == OK


func consume_pending_load_from_save() -> bool:
	var val: bool = pending_load_from_save
	pending_load_from_save = false
	return val


func start_new_game() -> void:
	current_level = 1
	is_tutorial_mode = true
	max_hp = GLOBAL_MAX_HP
	hp = max_hp
	score = 0
	collected_lontar.clear()
	checkpoint_id = ""
	checkpoint_pos = Vector2.ZERO
	level3_udheng_progress = 0
	all_20_aksara_unlocked = false
	level_stats.clear()
	total_game_overs = 0
	pending_load_from_save = false
	saved_score_components = {"A": 0.0, "P": 0.0, "E": 0.0, "S": 0.0}
	if AksaraLearningManager != null:
		AksaraLearningManager.reset_all()
	if DialogueManager != null:
		DialogueManager.reset_flags()
	set_state(GameState.PLAYING)
	hp_changed.emit(hp)
	score_changed.emit(score)
	collection_updated.emit()


func start_level(level_number: int) -> void:
	current_level = clampi(level_number, 1, 3)
	is_tutorial_mode = (current_level == 1)
	max_hp = GLOBAL_MAX_HP
	hp = max_hp
	checkpoint_id = "level%d_start" % current_level
	checkpoint_pos = Vector2.ZERO
	if current_level == 1:
		collected_lontar.clear()
		all_20_aksara_unlocked = false
	set_state(GameState.PLAYING)
	hp_changed.emit(hp)
	score_changed.emit(score)


func set_checkpoint(pos: Vector2, id: String = "", auto_save: bool = true) -> void:
	checkpoint_pos = pos
	if not id.strip_edges().is_empty():
		checkpoint_id = id.strip_edges()
	elif checkpoint_id.is_empty():
		checkpoint_id = "level%d_checkpoint" % current_level
	if auto_save and SaveManager != null and hp > 0:
		SaveManager.save_game()


# --- Completionist & Collection Tracking ---

func _ensure_level_stats_entry(level_num: int) -> Dictionary:
	if not level_stats.has(level_num):
		level_stats[level_num] = {
			"lontar_total": LEVEL_1_REQUIRED_LONTAR,
			"clues_read": [],
			"clues_total": 0,
			"secrets_found": [],
			"secrets_total": 0
		}
	return level_stats[level_num] as Dictionary


func configure_level_collection(
	level_num: int,
	lontar_total: int,
	clues_total: int,
	secrets_total: int,
	reset_progress: bool = false
) -> void:
	var entry: Dictionary = _ensure_level_stats_entry(level_num)
	entry["lontar_total"] = maxi(0, lontar_total)
	entry["clues_total"] = maxi(0, clues_total)
	entry["secrets_total"] = maxi(0, secrets_total)
	if reset_progress:
		entry["clues_read"] = []
		entry["secrets_found"] = []
	collection_updated.emit()


func register_clue_read(clue_id: String) -> bool:
	var trimmed: String = clue_id.strip_edges()
	if trimmed.is_empty():
		return false
	var entry: Dictionary = _ensure_level_stats_entry(current_level)
	var clues_arr: Array = entry["clues_read"]
	if clues_arr.has(trimmed):
		return false
	clues_arr.append(trimmed)
	collection_updated.emit()
	return true


func register_secret_found(secret_id: String) -> bool:
	var trimmed: String = secret_id.strip_edges()
	if trimmed.is_empty():
		return false
	var entry: Dictionary = _ensure_level_stats_entry(current_level)
	var secrets_arr: Array = entry["secrets_found"]
	if secrets_arr.has(trimmed):
		return false
	secrets_arr.append(trimmed)
	collection_updated.emit()
	return true


func get_level_collection_summary(level_num: int = -1) -> Dictionary:
	var target_lvl: int = current_level if level_num <= 0 else level_num
	var entry: Dictionary = _ensure_level_stats_entry(target_lvl)
	var clues_found: int = (entry["clues_read"] as Array).size()
	var clues_total: int = int(entry["clues_total"])
	var secrets_found: int = (entry["secrets_found"] as Array).size()
	var secrets_total: int = int(entry["secrets_total"])
	var lontar_total: int = int(entry["lontar_total"])
	var lontar_found: int = mini(lontar_total, collected_lontar.size())
	return {
		"lontar_found": lontar_found,
		"lontar_total": lontar_total,
		"clues_found": clues_found,
		"clues_total": clues_total,
		"secrets_found": secrets_found,
		"secrets_total": secrets_total,
		"exploration_found": clues_found + secrets_found,
		"exploration_total": clues_total + secrets_total
	}


func get_total_collection_summary() -> Dictionary:
	var total_clues_found: int = 0
	var total_clues_max: int = 0
	var total_secrets_found: int = 0
	var total_secrets_max: int = 0
	for lvl_key: Variant in level_stats.keys():
		var entry: Dictionary = level_stats[lvl_key] as Dictionary
		total_clues_found += (entry["clues_read"] as Array).size()
		total_clues_max += int(entry["clues_total"])
		total_secrets_found += (entry["secrets_found"] as Array).size()
		total_secrets_max += int(entry["secrets_total"])
	return {
		"lontar_found": mini(LEVEL_1_REQUIRED_LONTAR, collected_lontar.size()),
		"lontar_total": LEVEL_1_REQUIRED_LONTAR,
		"clues_found": total_clues_found,
		"clues_total": total_clues_max,
		"secrets_found": total_secrets_found,
		"secrets_total": total_secrets_max,
		"exploration_found": total_clues_found + total_secrets_found,
		"exploration_total": total_clues_max + total_secrets_max
	}


func get_level_exploration_ratio(level_num: int = -1) -> float:
	var summary: Dictionary = get_level_collection_summary(level_num)
	var total_exp: int = int(summary["exploration_total"])
	if total_exp <= 0:
		return 1.0
	return clampf(float(summary["exploration_found"]) / float(total_exp), 0.0, 1.0)


func unlock_all_aksara() -> void:
	all_20_aksara_unlocked = true
	if AksaraLearningManager != null:
		for aksara_name: String in AksaraLearningManager.get_aksara_names():
			AksaraLearningManager.mark_recognized(aksara_name, false)
	all_aksara_unlocked.emit()


func calculate_final_stars() -> int:
	if AksaraLearningManager != null:
		var s_val: float = AksaraLearningManager.get_final_score()
		if s_val >= 85.0:
			return 3
		if s_val >= 65.0:
			return 2
		if s_val > 0.0:
			return 1
	var summary: Dictionary = get_total_collection_summary()
	var exp_total: int = int(summary["exploration_total"])
	var exp_ratio: float = 1.0 if exp_total <= 0 else float(summary["exploration_found"]) / float(exp_total)
	if total_game_overs == 0 and ((hp >= 4 and score >= 750) or (hp >= 3 and score >= 950) or (hp >= 3 and exp_ratio >= 0.6)):
		return 3
	if (hp >= 2 and score >= 450) or score >= 700 or exp_ratio >= 0.5:
		return 2
	return 1


# --- Global 5 HP System (Physical Hazards Only) ---

func take_damage(amount: int, source_pos: Vector2 = Vector2.ZERO) -> void:
	if amount <= 0 or hp <= 0:
		return
	hp = maxi(0, hp - amount)
	hp_changed.emit(hp)
	damage_taken.emit(amount, hp, source_pos)
	if hp <= 0:
		total_game_overs += 1
		set_state(GameState.GAMEOVER)
		game_over.emit()


func reset_hp_for_retry() -> void:
	max_hp = GLOBAL_MAX_HP
	hp = max_hp
	set_state(GameState.PLAYING)
	hp_changed.emit(hp)


func heal_hp(amount: int = 1) -> bool:
	if amount <= 0 or hp >= max_hp:
		return false
	hp = mini(max_hp, hp + amount)
	hp_changed.emit(hp)
	return true


func add_score(points: int) -> void:
	if points <= 0:
		return
	score += points
	score_changed.emit(score)


func collect_lontar(aksara_name: String) -> bool:
	if aksara_name.is_empty():
		return false
	if collected_lontar.has(aksara_name):
		return false
	collected_lontar.append(aksara_name)
	play_sfx("pickup")
	lontar_collected.emit(aksara_name)
	collection_updated.emit()
	if SaveManager != null and hp > 0:
		SaveManager.save_game()
	return true


func has_all_lontar(required_count: int = LEVEL_1_REQUIRED_LONTAR) -> bool:
	return collected_lontar.size() >= required_count


func complete_level(stars: int) -> void:
	var clamped_stars: int = clampi(stars, 1, 3)
	if SaveManager != null and hp > 0:
		SaveManager.save_game()
	level_completed.emit(clamped_stars)
