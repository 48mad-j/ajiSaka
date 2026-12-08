extends Node

signal hp_changed(new_hp: int)
signal score_changed(new_score: int)
signal lontar_collected(aksara_name: String)
signal level_completed(stars: int)
signal all_aksara_unlocked()
signal game_over()
signal audio_settings_changed()
signal mobile_controls_changed(enabled: bool)
signal collection_updated()

const LEVEL_1_REQUIRED_LONTAR: int = 3
const AUDIO_SETTINGS_PATH: String = "user://audio_settings.cfg"
const DEFAULT_BGM_VOLUME: float = 0.8
const DEFAULT_SFX_VOLUME: float = 1.0
const BGM_FADE_DURATION: float = 0.5
const BGM_SILENT_DB: float = -40.0
const AUDIO_EXTENSIONS: PackedStringArray = ["ogg", "wav", "mp3"]
const BGM_SEARCH_DIRS: PackedStringArray = ["res://assets/audio/bgm", "res://assets/audio"]
const SFX_SEARCH_DIRS: PackedStringArray = ["res://assets/audio/sfx", "res://assets/audio"]
const AKSARA_AUDIO_DIRS: PackedStringArray = ["res://assets/audio/aksara", "res://assets/audio"]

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

var hp: int = 3
var max_hp: int = 3
var score: int = 0
var current_level: int = 1
var is_tutorial_mode: bool = true
var collected_lontar: Array[String] = []
var checkpoint_pos: Vector2 = Vector2.ZERO
var all_20_aksara_unlocked: bool = false
var level_stats: Dictionary = {}
var total_game_overs: int = 0

var bgm_volume: float = DEFAULT_BGM_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var is_muted: bool = false
var show_mobile_controls: bool = false

var bgm_player: AudioStreamPlayer = null
var sfx_player: AudioStreamPlayer = null
var aksara_voice_player: AudioStreamPlayer = null

var _sfx_pool: Array[AudioStreamPlayer] = []
var _bgm_cache: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _aksara_audio_cache: Dictionary = {}
var _warning_tone_stream: AudioStreamWAV = null
var _current_bgm_name: String = ""
var _bgm_fade_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_setup_audio_players()
	load_audio_settings()


func _ensure_audio_buses() -> void:
	if AudioServer.get_bus_index("BGM") == -1:
		var bgm_idx: int = AudioServer.bus_count
		AudioServer.add_bus(bgm_idx)
		AudioServer.set_bus_name(bgm_idx, "BGM")
		AudioServer.set_bus_send(bgm_idx, "Master")

	if AudioServer.get_bus_index("SFX") == -1:
		var sfx_idx: int = AudioServer.bus_count
		AudioServer.add_bus(sfx_idx)
		AudioServer.set_bus_name(sfx_idx, "SFX")
		AudioServer.set_bus_send(sfx_idx, "Master")


func _setup_audio_players() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "BgmPlayer"
	bgm_player.bus = &"BGM"
	bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	bgm_player.finished.connect(_on_bgm_finished)
	add_child(bgm_player)

	sfx_player = AudioStreamPlayer.new()
	sfx_player.name = "SfxPlayer"
	sfx_player.bus = &"SFX"
	sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sfx_player)
	_sfx_pool.append(sfx_player)

	for i: int in range(3):
		var extra_sfx: AudioStreamPlayer = AudioStreamPlayer.new()
		extra_sfx.name = "SfxPoolPlayer%d" % (i + 1)
		extra_sfx.bus = &"SFX"
		extra_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(extra_sfx)
		_sfx_pool.append(extra_sfx)

	aksara_voice_player = AudioStreamPlayer.new()
	aksara_voice_player.name = "AksaraVoicePlayer"
	aksara_voice_player.bus = &"SFX"
	aksara_voice_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(aksara_voice_player)


func resolve_audio_path(file_base_name: String, search_dirs: PackedStringArray) -> String:
	var trimmed: String = file_base_name.strip_edges()
	if trimmed.is_empty():
		return ""
	if trimmed.begins_with("res://") and ResourceLoader.exists(trimmed):
		return trimmed

	var clean_base: String = trimmed.get_basename() if trimmed.contains(".") else trimmed
	for dir_path: String in search_dirs:
		for ext: String in AUDIO_EXTENSIONS:
			var candidate: String = "%s/%s.%s" % [dir_path, clean_base, ext]
			if ResourceLoader.exists(candidate):
				return candidate
	return ""


func resolve_aksara_audio_path(aksara_name: String) -> String:
	var trimmed: String = aksara_name.strip_edges()
	if trimmed.is_empty():
		return ""

	var lower_name: String = trimmed.to_lower()
	var slug: String = str(AKSARA_FILE_INDEX.get(trimmed, ""))
	var candidate_bases: Array[String] = [lower_name, trimmed]
	if not slug.is_empty():
		candidate_bases.append("aksara_" + slug)
		candidate_bases.append(slug)
	candidate_bases.append("aksara_" + lower_name)

	for dir_path: String in AKSARA_AUDIO_DIRS:
		for base_name: String in candidate_bases:
			for ext: String in AUDIO_EXTENSIONS:
				var candidate: String = "%s/%s.%s" % [dir_path, base_name, ext]
				if ResourceLoader.exists(candidate):
					return candidate
	return ""


func _enable_stream_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD


func _get_bgm_stream(file_base_name: String) -> AudioStream:
	if _bgm_cache.has(file_base_name):
		return _bgm_cache[file_base_name] as AudioStream

	var path: String = resolve_audio_path(file_base_name, BGM_SEARCH_DIRS)
	if path.is_empty():
		_bgm_cache[file_base_name] = null
		return null

	var loaded: AudioStream = load(path) as AudioStream
	if loaded != null:
		_enable_stream_loop(loaded)
	_bgm_cache[file_base_name] = loaded
	return loaded


func _get_sfx_stream(file_base_name: String) -> AudioStream:
	if _sfx_cache.has(file_base_name):
		return _sfx_cache[file_base_name] as AudioStream

	var path: String = resolve_audio_path(file_base_name, SFX_SEARCH_DIRS)
	if path.is_empty():
		_sfx_cache[file_base_name] = null
		return null

	var loaded: AudioStream = load(path) as AudioStream
	_sfx_cache[file_base_name] = loaded
	return loaded


func _get_aksara_audio_stream(aksara_name: String) -> AudioStream:
	if _aksara_audio_cache.has(aksara_name):
		return _aksara_audio_cache[aksara_name] as AudioStream

	var path: String = resolve_aksara_audio_path(aksara_name)
	if path.is_empty():
		_aksara_audio_cache[aksara_name] = null
		return null

	var loaded: AudioStream = load(path) as AudioStream
	_aksara_audio_cache[aksara_name] = loaded
	return loaded


func play_bgm(file_base_name: String, fade_duration: float = BGM_FADE_DURATION) -> bool:
	if bgm_player == null or file_base_name.is_empty():
		return false

	if _current_bgm_name == file_base_name and bgm_player.playing:
		return true

	var next_stream: AudioStream = _get_bgm_stream(file_base_name)
	if next_stream == null:
		return false

	_enable_stream_loop(next_stream)
	_current_bgm_name = file_base_name

	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()

	var clamped_fade: float = maxf(0.0, fade_duration)
	if bgm_player.playing and clamped_fade > 0.0:
		_bgm_fade_tween = create_tween()
		_bgm_fade_tween.tween_property(bgm_player, "volume_db", BGM_SILENT_DB, clamped_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_bgm_fade_tween.tween_callback(func() -> void:
			bgm_player.stop()
			bgm_player.stream = next_stream
			bgm_player.volume_db = BGM_SILENT_DB
			bgm_player.play()
		)
		_bgm_fade_tween.tween_property(bgm_player, "volume_db", 0.0, clamped_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	elif clamped_fade > 0.0:
		bgm_player.stream = next_stream
		bgm_player.volume_db = BGM_SILENT_DB
		bgm_player.play()
		_bgm_fade_tween = create_tween()
		_bgm_fade_tween.tween_property(bgm_player, "volume_db", 0.0, clamped_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		bgm_player.stream = next_stream
		bgm_player.volume_db = 0.0
		bgm_player.play()

	return true


func stop_bgm(fade_duration: float = BGM_FADE_DURATION) -> void:
	if bgm_player == null:
		return
	_current_bgm_name = ""
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()

	if bgm_player.playing and fade_duration > 0.0:
		_bgm_fade_tween = create_tween()
		_bgm_fade_tween.tween_property(bgm_player, "volume_db", BGM_SILENT_DB, fade_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_bgm_fade_tween.tween_callback(func() -> void:
			bgm_player.stop()
			bgm_player.volume_db = 0.0
		)
	else:
		bgm_player.stop()
		bgm_player.volume_db = 0.0


func get_current_bgm_name() -> String:
	return _current_bgm_name


func _on_bgm_finished() -> void:
	if bgm_player == null or _current_bgm_name.is_empty():
		return
	if bgm_player.stream != null:
		bgm_player.play()


func play_sfx(file_base_name: String) -> bool:
	if sfx_player == null or file_base_name.is_empty():
		return false

	var stream: AudioStream = _get_sfx_stream(file_base_name)
	if stream == null:
		return false

	var chosen_player: AudioStreamPlayer = sfx_player
	for player: AudioStreamPlayer in _sfx_pool:
		if not player.playing:
			chosen_player = player
			break

	chosen_player.stream = stream
	chosen_player.play()
	return true


func play_aksara_voice(aksara_name: String) -> bool:
	if aksara_voice_player == null or aksara_name.is_empty():
		return false

	var stream: AudioStream = _get_aksara_audio_stream(aksara_name)
	if stream == null:
		return false

	aksara_voice_player.stream = stream
	aksara_voice_player.play()
	return true


func play_warning_sfx() -> void:
	if play_sfx("warning"):
		return
	if sfx_player == null:
		return
	if _warning_tone_stream == null:
		_warning_tone_stream = _create_soft_warning_tone()
	var chosen_player: AudioStreamPlayer = sfx_player
	for player: AudioStreamPlayer in _sfx_pool:
		if not player.playing:
			chosen_player = player
			break
	chosen_player.stream = _warning_tone_stream
	chosen_player.play()


func _create_soft_warning_tone() -> AudioStreamWAV:
	var sample_rate: int = 22050
	var duration: float = 0.13
	var sample_count: int = int(sample_rate * duration)
	var data: PackedByteArray = PackedByteArray()
	data.resize(sample_count * 2)
	var phase: float = 0.0
	for i: int in range(sample_count):
		var t: float = float(i) / float(maxi(1, sample_count))
		var freq: float = lerpf(580.0, 820.0, t)
		phase += TAU * freq / float(sample_rate)
		var env: float = sin(t * PI)
		var sample_f: float = sin(phase) * env * 0.14
		var sample_i: int = clampi(int(sample_f * 32767.0), -32768, 32767)
		data[i * 2] = sample_i & 0xFF
		data[i * 2 + 1] = (sample_i >> 8) & 0xFF
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav


func set_bgm_volume(linear_val: float) -> void:
	bgm_volume = clampf(linear_val, 0.0, 1.0)
	_apply_bus_volume("BGM", bgm_volume)
	audio_settings_changed.emit()


func set_sfx_volume(linear_val: float) -> void:
	sfx_volume = clampf(linear_val, 0.0, 1.0)
	_apply_bus_volume("SFX", sfx_volume)
	audio_settings_changed.emit()


func set_mute(muted: bool) -> void:
	is_muted = muted
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, is_muted)
	audio_settings_changed.emit()


func is_mobile_platform() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


func set_show_mobile_controls(enabled: bool) -> void:
	show_mobile_controls = enabled
	mobile_controls_changed.emit(show_mobile_controls)
	audio_settings_changed.emit()


func _apply_bus_volume(bus_name: String, linear_val: float) -> void:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		return
	if linear_val <= 0.0001:
		AudioServer.set_bus_mute(bus_idx, true)
		AudioServer.set_bus_volume_db(bus_idx, -80.0)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(linear_val))


func _apply_all_audio_bus_settings() -> void:
	_apply_bus_volume("BGM", bgm_volume)
	_apply_bus_volume("SFX", sfx_volume)
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, is_muted)


func save_audio_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "muted", is_muted)
	cfg.set_value("controls", "show_mobile_controls", show_mobile_controls)
	cfg.save(AUDIO_SETTINGS_PATH)


func load_audio_settings() -> void:
	var default_mobile: bool = is_mobile_platform()
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(AUDIO_SETTINGS_PATH) == OK:
		bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", DEFAULT_BGM_VOLUME)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 1.0)
		is_muted = bool(cfg.get_value("audio", "muted", false))
		show_mobile_controls = bool(cfg.get_value("controls", "show_mobile_controls", default_mobile))
	else:
		bgm_volume = DEFAULT_BGM_VOLUME
		sfx_volume = DEFAULT_SFX_VOLUME
		is_muted = false
		show_mobile_controls = default_mobile

	_apply_all_audio_bus_settings()
	mobile_controls_changed.emit(show_mobile_controls)
	audio_settings_changed.emit()


func get_aksara_texture_path(aksara_name: String, active: bool = false) -> String:
	if not AKSARA_FILE_INDEX.has(aksara_name):
		return "res://assets/sprites/aksara/tile_gold_blank.png" if active else "res://assets/sprites/aksara/tile_stone_blank.png"
	var slug: String = str(AKSARA_FILE_INDEX[aksara_name])
	var suffix: String = "_active" if active else ""
	return "res://assets/sprites/aksara/aksara_%s%s.png" % [slug, suffix]


func get_aksara_texture(aksara_name: String, active: bool = false) -> Texture2D:
	var path: String = get_aksara_texture_path(aksara_name, active)
	return load(path) as Texture2D


func start_new_game() -> void:
	current_level = 1
	is_tutorial_mode = true
	hp = max_hp
	score = 0
	collected_lontar.clear()
	checkpoint_pos = Vector2.ZERO
	all_20_aksara_unlocked = false
	level_stats.clear()
	total_game_overs = 0
	hp_changed.emit(hp)
	score_changed.emit(score)
	collection_updated.emit()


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


func start_level(level_number: int) -> void:
	current_level = level_number
	is_tutorial_mode = (level_number == 1)
	hp = max_hp
	checkpoint_pos = Vector2.ZERO
	if level_number == 1:
		collected_lontar.clear()
		all_20_aksara_unlocked = false
	hp_changed.emit(hp)
	score_changed.emit(score)


func set_checkpoint(pos: Vector2) -> void:
	checkpoint_pos = pos


func unlock_all_aksara() -> void:
	all_20_aksara_unlocked = true
	all_aksara_unlocked.emit()


func calculate_final_stars() -> int:
	var summary: Dictionary = get_total_collection_summary()
	var exp_total: int = int(summary["exploration_total"])
	var exp_ratio: float = 1.0 if exp_total <= 0 else float(summary["exploration_found"]) / float(exp_total)
	if total_game_overs == 0 and ((hp >= 3 and score >= 750) or (hp >= 2 and score >= 950) or (hp >= 2 and exp_ratio >= 0.6)):
		return 3
	if (hp >= 2 and score >= 450) or score >= 700 or exp_ratio >= 0.5:
		return 2
	return 1


func take_damage(amount: int) -> void:
	if is_tutorial_mode:
		return
	hp = maxi(0, hp - amount)
	hp_changed.emit(hp)
	if hp <= 0:
		total_game_overs += 1
		game_over.emit()


func reset_hp_for_retry() -> void:
	hp = max_hp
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
	return true


func has_all_lontar(required_count: int = LEVEL_1_REQUIRED_LONTAR) -> bool:
	return collected_lontar.size() >= required_count


func complete_level(stars: int) -> void:
	var clamped_stars: int = clampi(stars, 1, 3)
	level_completed.emit(clamped_stars)
