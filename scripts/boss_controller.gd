extends Node2D

enum BossState {
	IDLE,
	TELEGRAPH,
	ATTACK,
	RECOVERY,
	VULNERABLE,
	PUZZLE,
	DEFEATED
}

signal state_changed(new_state: BossState, phase_number: int)
signal phase_hud_updated(badge_text: String, timer_text: String, progress_value: float, progress_max: float, banner_text: String, banner_color: Color)
signal vulnerable_seal_changed(is_active: bool)
signal puzzle_requested(phase_index: int, phase_data: Dictionary)
signal puzzle_timed_out(phase_index: int)
signal phase_cleared(new_udheng_progress: int, phase_data: Dictionary)
signal boss_defeated()

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/objects/boss_projectile.tscn")
const TELEGRAPH_LANE_SCENE: PackedScene = preload("res://scenes/objects/boss_telegraph_lane.tscn")
const TELEGRAPH_CIRCLE_SCENE: PackedScene = preload("res://scenes/objects/boss_telegraph_circle.tscn")

const TELEGRAPH_DURATION_EARLY: float = 1.2
const TELEGRAPH_DURATION_LATE: float = 1.0
const RECOVERY_DURATION: float = 1.0
const PUZZLE_TIME_LIMIT: float = 25.0

const DODGE_AREA_MIN: Vector2 = Vector2(1038.0, 536.0)
const DODGE_AREA_MAX: Vector2 = Vector2(1618.0, 980.0)
const ARENA_PROJECTILE_BOUNDS: Rect2 = Rect2(920.0, 420.0, 1180.0, 680.0)

const PHASE_CONFIGS: Array[Dictionary] = [
	{
		"phase": 1,
		"title": "Fase 1/4 — Jurus Udheng! Susun: Ha - Na - Ca - Ra - Ka",
		"sequence": ["Ha", "Na", "Ca", "Ra", "Ka"],
		"cloth_width": 164.0,
		"boss_x": 1735.0,
		"telegraph_duration": TELEGRAPH_DURATION_EARLY,
		"attack_label": "3 Proyektil Lurus",
		"lane_width": 50.0,
		"projectile_speed": 330.0
	},
	{
		"phase": 2,
		"title": "Fase 2/4 — Dorong Dewata Cengkar! Susun: Da - Ta - Sa - Wa - La",
		"sequence": ["Da", "Ta", "Sa", "Wa", "La"],
		"cloth_width": 320.0,
		"boss_x": 1795.0,
		"telegraph_duration": TELEGRAPH_DURATION_EARLY,
		"attack_label": "3 Gelombang Garis",
		"lane_width": 52.0,
		"projectile_speed": 360.0
	},
	{
		"phase": 3,
		"title": "Fase 3/4 — Desak ke Tebing Karang! Susun: Pa - Dha - Ja - Ya - Nya",
		"sequence": ["Pa", "Dha", "Ja", "Ya", "Nya"],
		"cloth_width": 476.0,
		"boss_x": 1852.0,
		"telegraph_duration": TELEGRAPH_DURATION_LATE,
		"attack_label": "Proyektil Menyebar + Kejut Lantai",
		"lane_width": 56.0,
		"projectile_speed": 370.0
	},
	{
		"phase": 4,
		"title": "Fase 4/4 (FINALE) — Akhiri Tirani! Susun: Ma - Ga - Ba - Tha - Nga",
		"sequence": ["Ma", "Ga", "Ba", "Tha", "Nga"],
		"cloth_width": 640.0,
		"boss_x": 1875.0,
		"telegraph_duration": TELEGRAPH_DURATION_LATE,
		"attack_label": "4 Gelombang Berirama",
		"lane_width": 58.0,
		"projectile_speed": 390.0
	}
]

var state: BossState = BossState.IDLE
var udheng_progress: int = 0
var puzzle_time_remaining: float = PUZZLE_TIME_LIMIT

var _player_ref: Node2D = null
var _projectiles_root: Node2D = null
var _boss_emote: Node2D = null
var _state_timer: float = 0.0
var _state_timer_max: float = 1.0
var _attack_sub_step: int = 0
var _attack_sub_total: int = 0
var _attack_sub_timer: float = 0.0
var _waiting_push_anim: bool = false
var _puzzle_timer_locked: bool = false
var _preview_nodes: Array[Node] = []
var _telegraph_dirs: Array[Vector2] = []
var _telegraph_circles: Array[Vector2] = []


func configure(player_node: Node2D, projectiles_container: Node2D) -> void:
	_player_ref = player_node
	_projectiles_root = projectiles_container
	_boss_emote = get_node_or_null("BossEmote") as Node2D


func get_active_phase_index() -> int:
	return clampi(udheng_progress, 0, PHASE_CONFIGS.size() - 1)


func get_active_phase_data() -> Dictionary:
	return PHASE_CONFIGS[get_active_phase_index()]


func get_state_name() -> String:
	return BossState.keys()[state]


func reset_to_idle(preserve_progress: int = 0) -> void:
	udheng_progress = clampi(preserve_progress, 0, PHASE_CONFIGS.size() - 1)
	_waiting_push_anim = false
	_puzzle_timer_locked = false
	clear_all_hazards()
	if _boss_emote != null:
		_boss_emote.call("hide_emote")
	_set_state(BossState.IDLE)
	vulnerable_seal_changed.emit(false)


func start_battle(initial_udheng_progress: int = 0) -> void:
	udheng_progress = clampi(initial_udheng_progress, 0, PHASE_CONFIGS.size() - 1)
	_waiting_push_anim = false
	_enter_telegraph_state()


func retry_current_phase() -> void:
	# WAJIB (GDD Revisi 4 Bab 10): pertahankan udheng_progress / fase aktif, JANGAN reset ke Fase 1
	udheng_progress = clampi(udheng_progress, 0, PHASE_CONFIGS.size() - 1)
	_waiting_push_anim = false
	_puzzle_timer_locked = false
	clear_all_hazards()
	vulnerable_seal_changed.emit(false)
	_enter_telegraph_state()


func halt_for_game_over() -> void:
	_waiting_push_anim = false
	_puzzle_timer_locked = false
	clear_all_hazards()
	if _boss_emote != null:
		_boss_emote.call("hide_emote")
	vulnerable_seal_changed.emit(false)
	_set_state(BossState.IDLE)


func enter_puzzle_state() -> bool:
	if state != BossState.VULNERABLE:
		return false

	# Hentikan penuh seluruh timer serangan dan bersihkan proyektil saat AksaraPanel terbuka
	clear_all_hazards()
	vulnerable_seal_changed.emit(false)
	if _boss_emote != null:
		_boss_emote.call("hide_emote")

	puzzle_time_remaining = PUZZLE_TIME_LIMIT
	_waiting_push_anim = false
	_puzzle_timer_locked = false
	_set_state(BossState.PUZZLE)

	var phase_data: Dictionary = get_active_phase_data()
	var phase_num: int = int(phase_data["phase"])
	phase_hud_updated.emit(
		"Prabu Dewata Cengkar — Fase %d/4 (PUZZLE)" % phase_num,
		"Waktu Susun Aksara: %.1f dtk" % puzzle_time_remaining,
		puzzle_time_remaining,
		PUZZLE_TIME_LIMIT,
		"SEGEL UDHENG AKTIF! Susun 5 Aksara Fase %d dalam 25 detik! (Salah tidak kurangi HP)" % phase_num,
		Color(0.56, 1.0, 0.68, 1.0)
	)
	puzzle_requested.emit(get_active_phase_index(), phase_data)
	return true


func on_puzzle_wrong() -> void:
	# GDD Revisi 4 Bab 6.3 & 10: Salah menjawab TIDAK mengurangi HP dan tetap memberi kesempatan
	# di dalam jendela 25 detik sambil memicu Petunjuk Bertahap di AksaraPanel.
	if state != BossState.PUZZLE:
		return
	_play_boss_cast_pulse()


func lock_puzzle_timer_on_solve() -> void:
	if state == BossState.PUZZLE:
		_puzzle_timer_locked = true


func on_puzzle_solved() -> void:
	if state != BossState.PUZZLE or _waiting_push_anim:
		return

	_waiting_push_anim = true
	_puzzle_timer_locked = true
	var cleared_data: Dictionary = get_active_phase_data()
	udheng_progress = mini(PHASE_CONFIGS.size(), udheng_progress + 1)
	if GameManager != null:
		GameManager.level3_udheng_progress = udheng_progress
	if SaveManager != null and GameManager != null and GameManager.hp > 0:
		SaveManager.save_game()

	phase_cleared.emit(udheng_progress, cleared_data)


func continue_after_push_anim() -> void:
	if not _waiting_push_anim:
		return
	_waiting_push_anim = false
	if udheng_progress >= PHASE_CONFIGS.size():
		_enter_defeated_state()
	else:
		_enter_telegraph_state()


func clear_all_hazards() -> void:
	_clear_telegraph_previews()
	if _projectiles_root == null:
		return
	for child: Node in _projectiles_root.get_children():
		if child.has_method("cancel_attack"):
			child.call("cancel_attack")
		else:
			child.queue_free()


func _process(delta: float) -> void:
	match state:
		BossState.TELEGRAPH:
			_process_telegraph(delta)
		BossState.ATTACK:
			_process_attack(delta)
		BossState.RECOVERY:
			_process_recovery(delta)
		BossState.PUZZLE:
			_process_puzzle(delta)
		_:
			pass


func _set_state(new_state: BossState) -> void:
	state = new_state
	var phase_num: int = mini(PHASE_CONFIGS.size(), udheng_progress + 1)
	state_changed.emit(state, phase_num)


func _enter_telegraph_state() -> void:
	clear_all_hazards()
	vulnerable_seal_changed.emit(false)
	if _boss_emote != null:
		_boss_emote.call("hide_emote")

	var phase_data: Dictionary = get_active_phase_data()
	var phase_num: int = int(phase_data["phase"])
	var telegraph_dur: float = float(phase_data["telegraph_duration"])
	_state_timer = telegraph_dur
	_state_timer_max = telegraph_dur
	_set_state(BossState.TELEGRAPH)

	_prepare_and_show_telegraph(phase_num)
	AudioManager.play_warning_sfx()
	_play_boss_cast_pulse()

	phase_hud_updated.emit(
		"Prabu Dewata Cengkar — Fase %d/4 (Udheng %d/4)" % [phase_num, udheng_progress],
		"Telegraph Merah: %.1f dtk (%s)" % [_state_timer, str(phase_data["attack_label"])],
		_state_timer,
		_state_timer_max,
		"FASE %d — WASPADA TELEGRAPH MERAH! (%s) Gunakan DASH!" % [phase_num, str(phase_data["attack_label"])],
		Color(1.0, 0.78, 0.36, 1.0)
	)


func _process_telegraph(delta: float) -> void:
	_state_timer = maxf(0.0, _state_timer - delta)
	var phase_data: Dictionary = get_active_phase_data()
	var phase_num: int = int(phase_data["phase"])
	phase_hud_updated.emit(
		"Prabu Dewata Cengkar — Fase %d/4 (Udheng %d/4)" % [phase_num, udheng_progress],
		"Telegraph Merah: %.1f dtk (%s)" % [_state_timer, str(phase_data["attack_label"])],
		_state_timer,
		_state_timer_max,
		"FASE %d — WASPADA TELEGRAPH MERAH! (%s) Gunakan DASH!" % [phase_num, str(phase_data["attack_label"])],
		Color(1.0, 0.78, 0.36, 1.0)
	)
	if _state_timer <= 0.0:
		_clear_telegraph_previews()
		_enter_attack_state()


func _enter_attack_state() -> void:
	var phase_data: Dictionary = get_active_phase_data()
	var phase_num: int = int(phase_data["phase"])
	_set_state(BossState.ATTACK)
	_attack_sub_step = 0

	match phase_num:
		1:
			# Fase 1 (Ha-Ka): 3 proyektil lurus
			_attack_sub_total = 3
			_attack_sub_timer = 0.0
		2:
			# Fase 2 (Da-La): 3 gelombang garis
			_attack_sub_total = 3
			_attack_sub_timer = 0.0
		3:
			# Fase 3 (Pa-Nya): proyektil menyebar + kejut lantai (circle AoE)
			_attack_sub_total = 2
			_attack_sub_timer = 0.0
		_:
			# Fase 4 (Ma-Nga): 4 gelombang berirama
			_attack_sub_total = 4
			_attack_sub_timer = 0.0

	phase_hud_updated.emit(
		"Prabu Dewata Cengkar — Fase %d/4 (SERANGAN!)" % phase_num,
		"Menghindar: %s" % str(phase_data["attack_label"]),
		1.0,
		float(_attack_sub_total),
		"SERANGAN FASE %d (%s) — Hindari dengan WASD / D-Pad + DASH!" % [phase_num, str(phase_data["attack_label"])],
		Color(1.0, 0.46, 0.36, 1.0)
	)


func _process_attack(delta: float) -> void:
	_attack_sub_timer -= delta
	if _attack_sub_timer > 0.0:
		return

	var phase_data: Dictionary = get_active_phase_data()
	var phase_num: int = int(phase_data["phase"])

	if _attack_sub_step < _attack_sub_total:
		_attack_sub_step += 1
		var wait_after: float = _execute_attack_wave(phase_num, _attack_sub_step, phase_data)
		_attack_sub_timer = wait_after
		phase_hud_updated.emit(
			"Prabu Dewata Cengkar — Fase %d/4 (SERANGAN!)" % phase_num,
			"Gelombang %d/%d: %s" % [_attack_sub_step, _attack_sub_total, str(phase_data["attack_label"])],
			float(_attack_sub_step),
			float(_attack_sub_total),
			"SERANGAN FASE %d — Gelombang %d/%d (%s)!" % [phase_num, _attack_sub_step, _attack_sub_total, str(phase_data["attack_label"])],
			Color(1.0, 0.48, 0.36, 1.0)
		)
	else:
		_enter_recovery_state()


func _enter_recovery_state() -> void:
	_clear_telegraph_previews()
	_state_timer = RECOVERY_DURATION
	_state_timer_max = RECOVERY_DURATION
	_set_state(BossState.RECOVERY)

	if _boss_emote != null:
		_boss_emote.call("show_emote", "...", RECOVERY_DURATION + 0.15)
	_play_boss_fatigue_anim()

	var phase_num: int = int(get_active_phase_data()["phase"])
	phase_hud_updated.emit(
		"Prabu Dewata Cengkar — Fase %d/4 (PEMULIHAN)" % phase_num,
		"Raja Kelelahan: %.1f dtk" % _state_timer,
		_state_timer,
		_state_timer_max,
		"Prabu Dewata Cengkar kelelahan! Bersiap menuju Segel Udheng...",
		Color(0.84, 0.94, 0.64, 1.0)
	)


func _process_recovery(delta: float) -> void:
	_state_timer = maxf(0.0, _state_timer - delta)
	var phase_num: int = int(get_active_phase_data()["phase"])
	phase_hud_updated.emit(
		"Prabu Dewata Cengkar — Fase %d/4 (PEMULIHAN)" % phase_num,
		"Raja Kelelahan: %.1f dtk" % _state_timer,
		_state_timer,
		_state_timer_max,
		"Prabu Dewata Cengkar kelelahan! Bersiap menuju Segel Udheng...",
		Color(0.84, 0.94, 0.64, 1.0)
	)
	if _state_timer <= 0.0:
		_enter_vulnerable_state()


func _enter_vulnerable_state() -> void:
	_set_state(BossState.VULNERABLE)
	vulnerable_seal_changed.emit(true)
	AudioManager.play_sfx("pickup")

	var phase_num: int = int(get_active_phase_data()["phase"])
	phase_hud_updated.emit(
		"Prabu Dewata Cengkar — Fase %d/4 (SEGEL MENYALA!)" % phase_num,
		"Segel Menyala! Dekati & Tekan AKSI / E",
		1.0,
		1.0,
		"Segel Menyala! Dekati & Tekan AKSI / E",
		Color(0.46, 1.0, 0.64, 1.0)
	)


func _process_puzzle(delta: float) -> void:
	if _waiting_push_anim or _puzzle_timer_locked:
		return
	puzzle_time_remaining = maxf(0.0, puzzle_time_remaining - delta)
	var phase_num: int = int(get_active_phase_data()["phase"])
	var banner_col: Color = Color(1.0, 0.44, 0.38, 1.0) if puzzle_time_remaining <= 6.0 else Color(0.56, 1.0, 0.68, 1.0)
	phase_hud_updated.emit(
		"Prabu Dewata Cengkar — Fase %d/4 (PUZZLE)" % phase_num,
		"Waktu Susun Aksara: %.1f dtk" % puzzle_time_remaining,
		puzzle_time_remaining,
		PUZZLE_TIME_LIMIT,
		"SEGEL UDHENG AKTIF! Susun 5 Aksara Fase %d dalam 25 detik! (Salah tidak kurangi HP)" % phase_num,
		banner_col
	)
	if puzzle_time_remaining <= 0.0:
		AudioManager.play_sfx("wrong")
		puzzle_timed_out.emit(get_active_phase_index())
		_enter_telegraph_state()


func _enter_defeated_state() -> void:
	clear_all_hazards()
	vulnerable_seal_changed.emit(false)
	if _boss_emote != null:
		_boss_emote.call("hide_emote")
	_set_state(BossState.DEFEATED)
	boss_defeated.emit()


# --- Telegraph Previews & Phase Attack Execution ---

func _get_spawn_origin() -> Vector2:
	return global_position + Vector2(-36.0, 6.0)


func _get_dir_to_player() -> Vector2:
	if _player_ref == null or not is_instance_valid(_player_ref):
		return Vector2.LEFT
	var d: Vector2 = _player_ref.global_position - _get_spawn_origin()
	return d.normalized() if not d.is_zero_approx() else Vector2.LEFT


func _prepare_and_show_telegraph(phase_num: int) -> void:
	_clear_telegraph_previews()
	_telegraph_dirs.clear()
	_telegraph_circles.clear()

	var origin: Vector2 = _get_spawn_origin()
	var base_dir: Vector2 = _get_dir_to_player()

	match phase_num:
		1:
			# Preview 3 straight lanes aimed toward player
			_telegraph_dirs = [base_dir.rotated(deg_to_rad(-10.0)), base_dir, base_dir.rotated(deg_to_rad(10.0))]
			for dir_vec: Vector2 in _telegraph_dirs:
				_spawn_preview_lane(origin, dir_vec, 760.0, 44.0)
		2:
			# Preview 3 horizontal/fan sweeping flame lanes
			_telegraph_dirs = [base_dir.rotated(deg_to_rad(-18.0)), base_dir, base_dir.rotated(deg_to_rad(18.0))]
			for dir_vec: Vector2 in _telegraph_dirs:
				_spawn_preview_lane(origin, dir_vec, 780.0, 52.0)
		3:
			# Preview spread fan + 3 circle AoE shockwaves
			_telegraph_dirs = [
				base_dir.rotated(deg_to_rad(-24.0)),
				base_dir.rotated(deg_to_rad(-12.0)),
				base_dir,
				base_dir.rotated(deg_to_rad(12.0)),
				base_dir.rotated(deg_to_rad(24.0))
			]
			for dir_vec: Vector2 in _telegraph_dirs:
				_spawn_preview_lane(origin, dir_vec, 780.0, 34.0)
			_telegraph_circles = _pick_fair_circle_centers(3, 68.0)
			for c_pos: Vector2 in _telegraph_circles:
				_spawn_preview_circle(c_pos, 68.0)
		_:
			# Fase 4: Preview rhythmic lanes + floor shockwaves
			_telegraph_dirs = [base_dir.rotated(deg_to_rad(-20.0)), base_dir, base_dir.rotated(deg_to_rad(20.0))]
			for dir_vec: Vector2 in _telegraph_dirs:
				_spawn_preview_lane(origin, dir_vec, 820.0, 54.0)
			_telegraph_circles = _pick_fair_circle_centers(3, 70.0)
			for c_pos: Vector2 in _telegraph_circles:
				_spawn_preview_circle(c_pos, 70.0)


func _execute_attack_wave(phase_num: int, step_idx: int, phase_data: Dictionary) -> float:
	if _projectiles_root == null:
		return 0.4
	var origin: Vector2 = _get_spawn_origin()
	var base_dir: Vector2 = _get_dir_to_player()
	var speed: float = float(phase_data["projectile_speed"])
	var lane_w: float = float(phase_data["lane_width"])
	_play_boss_cast_pulse()

	match phase_num:
		1:
			# Fase 1 (Ha-Ka): 3 proyektil lurus beruntun
			var shot_dir: Vector2 = _telegraph_dirs[step_idx - 1] if step_idx - 1 < _telegraph_dirs.size() else base_dir
			_spawn_projectile(origin, shot_dir, speed)
			AudioManager.play_sfx("dash")
			return 0.42 if step_idx < 3 else 0.72
		2:
			# Fase 2 (Da-La): 3 gelombang garis
			var lane_dir: Vector2 = _telegraph_dirs[step_idx - 1] if step_idx - 1 < _telegraph_dirs.size() else base_dir
			_spawn_telegraph_lane(origin, lane_dir, 780.0, lane_w, 0.42, 0.25, true)
			return 0.65 if step_idx < 3 else 0.85
		3:
			# Fase 3 (Pa-Nya): gelombang 1 proyektil menyebar, gelombang 2 kejut lantai (circle AoE)
			if step_idx == 1:
				var spread: Array[float] = [-24.0, -12.0, 0.0, 12.0, 24.0]
				for deg_val: float in spread:
					_spawn_projectile(origin, base_dir.rotated(deg_to_rad(deg_val)), speed)
				AudioManager.play_sfx("dash")
				return 0.6
			else:
				var centers: Array[Vector2] = _telegraph_circles if not _telegraph_circles.is_empty() else _pick_fair_circle_centers(3, 68.0)
				for i: int in range(centers.size()):
					_spawn_telegraph_circle(centers[i], 68.0, 0.5, 0.26, i == 0)
				return 0.95
		_:
			# Fase 4 (Ma-Nga): 4 gelombang berirama
			if step_idx == 1:
				_spawn_telegraph_lane(origin, base_dir.rotated(deg_to_rad(-16.0)), 800.0, lane_w, 0.42, 0.24, true)
				_spawn_telegraph_lane(origin, base_dir.rotated(deg_to_rad(16.0)), 800.0, lane_w, 0.42, 0.24, false)
				return 0.68
			elif step_idx == 2:
				var c_list: Array[Vector2] = _pick_fair_circle_centers(3, 70.0)
				for i: int in range(c_list.size()):
					_spawn_telegraph_circle(c_list[i], 70.0, 0.48, 0.25, i == 0)
				return 0.78
			elif step_idx == 3:
				for deg_val: float in [-22.0, -7.0, 7.0, 22.0]:
					_spawn_projectile(origin, base_dir.rotated(deg_to_rad(deg_val)), speed)
				AudioManager.play_sfx("dash")
				return 0.62
			else:
				for i: int in range(3):
					var ang: float = deg_to_rad(-21.0 + float(i) * 21.0)
					_spawn_telegraph_lane(origin, base_dir.rotated(ang), 820.0, lane_w, 0.45, 0.25, i == 0)
				return 0.9


func _spawn_projectile(origin: Vector2, dir_vec: Vector2, speed: float) -> void:
	if _projectiles_root == null:
		return
	var proj: Area2D = PROJECTILE_SCENE.instantiate() as Area2D
	_projectiles_root.add_child(proj)
	proj.call("launch", origin, dir_vec, speed, ARENA_PROJECTILE_BOUNDS)


func _spawn_telegraph_lane(
	origin: Vector2,
	dir_vec: Vector2,
	length: float,
	width: float,
	warn_dur: float,
	active_dur: float,
	play_snd: bool
) -> void:
	if _projectiles_root == null:
		return
	var lane: Area2D = TELEGRAPH_LANE_SCENE.instantiate() as Area2D
	_projectiles_root.add_child(lane)
	lane.call("setup", origin, dir_vec, length, width, warn_dur, active_dur, play_snd)


func _spawn_telegraph_circle(center_pos: Vector2, radius: float, warn_dur: float, active_dur: float, play_snd: bool) -> void:
	if _projectiles_root == null:
		return
	var circle: Area2D = TELEGRAPH_CIRCLE_SCENE.instantiate() as Area2D
	_projectiles_root.add_child(circle)
	circle.call("setup", center_pos, radius, warn_dur, active_dur, play_snd)


func _spawn_preview_lane(origin: Vector2, dir_vec: Vector2, length: float, width: float) -> void:
	if _projectiles_root == null:
		return
	var holder: Node2D = Node2D.new()
	holder.global_position = origin
	holder.rotation = dir_vec.angle()
	holder.z_index = -1

	var rect: ColorRect = ColorRect.new()
	rect.position = Vector2(0.0, -width * 0.5)
	rect.size = Vector2(length, width)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(0.96, 0.16, 0.14, 0.26)
	holder.add_child(rect)

	var border_top: ColorRect = ColorRect.new()
	border_top.position = Vector2(0.0, -width * 0.5)
	border_top.size = Vector2(length, 3.0)
	border_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border_top.color = Color(1.0, 0.42, 0.28, 0.85)
	holder.add_child(border_top)

	var border_bot: ColorRect = ColorRect.new()
	border_bot.position = Vector2(0.0, width * 0.5 - 3.0)
	border_bot.size = Vector2(length, 3.0)
	border_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border_bot.color = Color(1.0, 0.42, 0.28, 0.85)
	holder.add_child(border_bot)

	_projectiles_root.add_child(holder)
	_preview_nodes.append(holder)


func _spawn_preview_circle(center_pos: Vector2, radius: float) -> void:
	if _projectiles_root == null:
		return
	var poly: Polygon2D = Polygon2D.new()
	poly.global_position = center_pos
	poly.z_index = -1
	poly.color = Color(0.96, 0.16, 0.14, 0.28)
	var pts: PackedVector2Array = PackedVector2Array()
	var segs: int = 24
	pts.resize(segs)
	for i: int in range(segs):
		var a: float = TAU * float(i) / float(segs)
		pts[i] = Vector2(cos(a) * radius, sin(a) * radius)
	poly.polygon = pts
	_projectiles_root.add_child(poly)
	_preview_nodes.append(poly)


func _clear_telegraph_previews() -> void:
	for n: Node in _preview_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_preview_nodes.clear()


func _pick_fair_circle_centers(count: int, radius: float) -> Array[Vector2]:
	var centers: Array[Vector2] = []
	var player_pos: Vector2 = _player_ref.global_position if (_player_ref != null and is_instance_valid(_player_ref)) else Vector2(1280.0, 760.0)
	var clamped_player: Vector2 = Vector2(
		clampf(player_pos.x, DODGE_AREA_MIN.x, DODGE_AREA_MAX.x),
		clampf(player_pos.y, DODGE_AREA_MIN.y, DODGE_AREA_MAX.y)
	)
	centers.append(clamped_player)

	var min_spacing: float = radius * 2.15
	for _idx: int in range(1, count):
		var chosen: Vector2 = Vector2(
			clampf(clamped_player.x + (160.0 if clamped_player.x < 1420.0 else -160.0), DODGE_AREA_MIN.x, DODGE_AREA_MAX.x),
			clampf(clamped_player.y, DODGE_AREA_MIN.y, DODGE_AREA_MAX.y)
		)
		for _attempt: int in range(18):
			var cand: Vector2 = Vector2(
				randf_range(DODGE_AREA_MIN.x, DODGE_AREA_MAX.x),
				randf_range(DODGE_AREA_MIN.y, DODGE_AREA_MAX.y)
			)
			var ok: bool = true
			for ex: Vector2 in centers:
				if cand.distance_to(ex) < min_spacing:
					ok = false
					break
			if ok:
				chosen = cand
				break
		centers.append(chosen)
	return centers


func _play_boss_cast_pulse() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector2(1.12, 0.94), 0.09)
	tw.tween_property(self, "scale", Vector2(1.0, 1.0), 0.14)


func _play_boss_fatigue_anim() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector2(1.06, 0.9), 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "scale", Vector2(0.97, 0.95), 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "scale", Vector2(1.0, 1.0), 0.25).set_trans(Tween.TRANS_SINE)
