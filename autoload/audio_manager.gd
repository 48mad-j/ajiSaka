extends Node

signal audio_settings_changed()
signal mobile_controls_changed(enabled: bool)
signal aksara_voice_started(clip_id: String)
signal aksara_voice_finished(clip_id: String)

const AUDIO_SETTINGS_PATH: String = "user://audio_settings.cfg"
const DEFAULT_MASTER_VOLUME: float = 1.0
const DEFAULT_BGM_VOLUME: float = 0.8
const DEFAULT_SFX_VOLUME: float = 1.0
const BGM_FADE_DURATION: float = 0.5
const BGM_SILENT_DB: float = -40.0
const BGM_DUCK_DB: float = -11.5
const BGM_DUCK_IN_DURATION: float = 0.08
const BGM_DUCK_OUT_DURATION: float = 0.35
const DEFAULT_AKSARA_VOICE_GAIN_DB: float = 16.5
const HANACARAKA_VOICE_GAIN_DB: float = 14.5
const AUDIO_EXTENSIONS: PackedStringArray = ["ogg", "wav", "mp3"]
const BGM_SEARCH_DIRS: PackedStringArray = ["res://assets/audio/bgm", "res://assets/audio"]
const SFX_SEARCH_DIRS: PackedStringArray = ["res://assets/audio/sfx", "res://assets/audio"]
const AKSARA_AUDIO_DIRS: PackedStringArray = ["res://assets/audio/aksara", "res://assets/audio"]

# Pemetaan langsung nama aksara ke nama file aktual di res://assets/audio/aksara/
const AKSARA_DIRECT_FILE_MAP: Dictionary = {
	"Ha": "ha",
	"Na": "na",
	"Ca": "ca",
	"Ra": "ra",
	"Ka": "ka",
	"Da": "da",
	"Ta": "ta",
	"Sa": "sa",
	"Wa": "wa",
	"La": "la",
	"Pa": "pa",
	"Dha": "da2",
	"Ja": "ja",
	"Ya": "ya",
	"Nya": "nya",
	"Ma": "ma",
	"Ga": "ga",
	"Ba": "ba",
	"Tha": "ta2",
	"Nga": "nga"
}

# Kalibrasi penguatan volume (dB) terukur per aksara agar setara dan jernih di atas BGM
const AKSARA_VOICE_GAIN_DB: Dictionary = {
	"Ha": 15.5,
	"Na": 15.5,
	"Ca": 15.8,
	"Ra": 15.4,
	"Ka": 16.8,
	"Da": 16.2,
	"Ta": 17.0,
	"Sa": 17.5,
	"Wa": 16.4,
	"La": 16.8,
	"Pa": 16.4,
	"Dha": 16.2,
	"Ja": 15.2,
	"Ya": 16.8,
	"Nya": 19.6,
	"Ma": 17.4,
	"Ga": 14.8,
	"Ba": 16.5,
	"Tha": 15.8,
	"Nga": 16.5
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

var master_volume: float = DEFAULT_MASTER_VOLUME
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
var _current_voice_clip_id: String = ""
var _bgm_fade_tween: Tween = null
var _bgm_duck_tween: Tween = null
var _bgm_duck_db: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_setup_audio_players()
	load_audio_settings()


func _exit_tree() -> void:
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()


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

	var voice_idx: int = AudioServer.get_bus_index("Voice")
	if voice_idx == -1:
		voice_idx = AudioServer.bus_count
		AudioServer.add_bus(voice_idx)
		AudioServer.set_bus_name(voice_idx, "Voice")
		AudioServer.set_bus_send(voice_idx, "SFX")
	var has_limiter: bool = false
	for fx_i: int in range(AudioServer.get_bus_effect_count(voice_idx)):
		if AudioServer.get_bus_effect(voice_idx, fx_i) is AudioEffectHardLimiter:
			has_limiter = true
			break
	if not has_limiter:
		var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		limiter.pre_gain_db = 0.0
		limiter.ceiling_db = -0.6
		limiter.release = 0.08
		AudioServer.add_bus_effect(voice_idx, limiter)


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
	aksara_voice_player.bus = &"Voice"
	aksara_voice_player.volume_db = DEFAULT_AKSARA_VOICE_GAIN_DB
	aksara_voice_player.process_mode = Node.PROCESS_MODE_ALWAYS
	aksara_voice_player.finished.connect(_on_aksara_voice_finished)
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
	var canonical_key: String = _canonical_aksara_key(trimmed)
	var candidate_bases: Array[String] = []
	if not canonical_key.is_empty() and AKSARA_DIRECT_FILE_MAP.has(canonical_key):
		candidate_bases.append(str(AKSARA_DIRECT_FILE_MAP[canonical_key]))
	if lower_name == "hanacaraka":
		candidate_bases.append("hanacaraka")
	if not candidate_bases.has(lower_name):
		candidate_bases.append(lower_name)
	if not candidate_bases.has(trimmed):
		candidate_bases.append(trimmed)
	var slug: String = str(AKSARA_FILE_INDEX.get(canonical_key if not canonical_key.is_empty() else trimmed, ""))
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


func _canonical_aksara_key(raw_name: String) -> String:
	var lower: String = raw_name.strip_edges().to_lower()
	for k: Variant in AKSARA_DIRECT_FILE_MAP.keys():
		var k_str: String = str(k)
		if k_str.to_lower() == lower:
			return k_str
	return ""


func resolve_hanacaraka_audio_path() -> String:
	return resolve_audio_path("hanacaraka", AKSARA_AUDIO_DIRS)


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
	var cache_key: String = aksara_name.strip_edges().to_lower()
	if _aksara_audio_cache.has(cache_key):
		return _aksara_audio_cache[cache_key] as AudioStream

	var path: String = resolve_aksara_audio_path(aksara_name)
	if path.is_empty():
		_aksara_audio_cache[cache_key] = null
		return null

	var loaded: AudioStream = load(path) as AudioStream
	if loaded is AudioStreamMP3:
		(loaded as AudioStreamMP3).loop = false
	elif loaded is AudioStreamOggVorbis:
		(loaded as AudioStreamOggVorbis).loop = false
	_aksara_audio_cache[cache_key] = loaded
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
			if not is_instance_valid(bgm_player):
				return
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
			if not is_instance_valid(bgm_player):
				return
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

	var prev_clip: String = _current_voice_clip_id
	if aksara_voice_player.playing and not prev_clip.is_empty():
		aksara_voice_player.stop()
		_current_voice_clip_id = ""
		aksara_voice_finished.emit(prev_clip)

	var canonical_key: String = _canonical_aksara_key(aksara_name)
	var gain_db: float = DEFAULT_AKSARA_VOICE_GAIN_DB
	if aksara_name.strip_edges().to_lower() == "hanacaraka":
		gain_db = HANACARAKA_VOICE_GAIN_DB
	elif not canonical_key.is_empty() and AKSARA_VOICE_GAIN_DB.has(canonical_key):
		gain_db = float(AKSARA_VOICE_GAIN_DB[canonical_key])

	aksara_voice_player.stream = stream
	aksara_voice_player.volume_db = gain_db
	_current_voice_clip_id = canonical_key if not canonical_key.is_empty() else aksara_name.strip_edges().to_lower()
	_duck_bgm_for_voice(true)
	aksara_voice_player.play()
	aksara_voice_started.emit(_current_voice_clip_id)
	return true


func play_hanacaraka_song() -> bool:
	return play_aksara_voice("hanacaraka")


func is_hanacaraka_playing() -> bool:
	return aksara_voice_player != null and aksara_voice_player.playing and _current_voice_clip_id == "hanacaraka"


func is_aksara_voice_playing() -> bool:
	return aksara_voice_player != null and aksara_voice_player.playing


func stop_aksara_voice() -> void:
	if aksara_voice_player == null:
		return
	var prev_clip: String = _current_voice_clip_id
	if aksara_voice_player.playing:
		aksara_voice_player.stop()
	_current_voice_clip_id = ""
	_duck_bgm_for_voice(false)
	if not prev_clip.is_empty():
		aksara_voice_finished.emit(prev_clip)


func _on_aksara_voice_finished() -> void:
	var finished_clip: String = _current_voice_clip_id
	_current_voice_clip_id = ""
	_duck_bgm_for_voice(false)
	if not finished_clip.is_empty():
		aksara_voice_finished.emit(finished_clip)


func _duck_bgm_for_voice(should_duck: bool) -> void:
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
	var target_db: float = BGM_DUCK_DB if should_duck else 0.0
	var dur: float = BGM_DUCK_IN_DURATION if should_duck else BGM_DUCK_OUT_DURATION
	_bgm_duck_tween = create_tween()
	_bgm_duck_tween.tween_method(_set_bgm_duck_db, _bgm_duck_db, target_db, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_bgm_duck_db(val_db: float) -> void:
	_bgm_duck_db = val_db
	_apply_bgm_bus_volume()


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


func set_master_volume(linear_val: float) -> void:
	master_volume = clampf(linear_val, 0.0, 1.0)
	_apply_master_bus()
	audio_settings_changed.emit()


func set_bgm_volume(linear_val: float) -> void:
	bgm_volume = clampf(linear_val, 0.0, 1.0)
	_apply_bgm_bus_volume()
	audio_settings_changed.emit()


func set_sfx_volume(linear_val: float) -> void:
	sfx_volume = clampf(linear_val, 0.0, 1.0)
	_apply_bus_volume("SFX", sfx_volume)
	audio_settings_changed.emit()


func set_mute(muted: bool) -> void:
	is_muted = muted
	_apply_master_bus()
	audio_settings_changed.emit()


func is_desktop_platform() -> bool:
	return OS.has_feature("windows") or OS.has_feature("macos") or OS.has_feature("linuxbsd") or OS.has_feature("linux")


func is_mobile_platform() -> bool:
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		return true
	if is_desktop_platform():
		return false
	return DisplayServer.is_touchscreen_available()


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


func _apply_master_bus() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx == -1:
		return
	if is_muted or master_volume <= 0.0001:
		AudioServer.set_bus_mute(master_idx, true)
		AudioServer.set_bus_volume_db(master_idx, -80.0 if master_volume <= 0.0001 else linear_to_db(master_volume))
	else:
		AudioServer.set_bus_mute(master_idx, false)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(master_volume))


func _apply_bgm_bus_volume() -> void:
	var bus_idx: int = AudioServer.get_bus_index("BGM")
	if bus_idx == -1:
		return
	if bgm_volume <= 0.0001:
		AudioServer.set_bus_mute(bus_idx, true)
		AudioServer.set_bus_volume_db(bus_idx, -80.0)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(bgm_volume) + _bgm_duck_db)


func _apply_all_audio_bus_settings() -> void:
	_apply_bgm_bus_volume()
	_apply_bus_volume("SFX", sfx_volume)
	_apply_master_bus()


func save_audio_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "muted", is_muted)
	cfg.set_value("controls", "show_mobile_controls", show_mobile_controls)
	cfg.save(AUDIO_SETTINGS_PATH)


func load_audio_settings() -> void:
	var default_mobile: bool = is_mobile_platform()
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(AUDIO_SETTINGS_PATH) == OK:
		master_volume = clampf(float(cfg.get_value("audio", "master_volume", DEFAULT_MASTER_VOLUME)), 0.0, 1.0)
		bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", DEFAULT_BGM_VOLUME)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 1.0)
		is_muted = bool(cfg.get_value("audio", "muted", false))
		if default_mobile:
			show_mobile_controls = bool(cfg.get_value("controls", "show_mobile_controls", true))
		else:
			# Auto-hide touch controls on PC/Windows at startup (still toggleable live in SettingsPanel for PC testing)
			show_mobile_controls = false
	else:
		master_volume = DEFAULT_MASTER_VOLUME
		bgm_volume = DEFAULT_BGM_VOLUME
		sfx_volume = DEFAULT_SFX_VOLUME
		is_muted = false
		show_mobile_controls = default_mobile

	_apply_all_audio_bus_settings()
	mobile_controls_changed.emit(show_mobile_controls)
	audio_settings_changed.emit()
