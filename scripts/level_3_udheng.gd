extends Node2D

enum BossPhase {
	EXPLORE_ZONE1,
	BOSS_INTRO,
	DODGE,
	COUNTER,
	PUSH_ANIM,
	FINISHED,
	GAME_OVER
}

const REFLECTION_QUIZ_SCENE_PATH: String = "res://scenes/ui/reflection_quiz.tscn"
const TILESET_ISTANA_TEX: Texture2D = preload("res://assets/tilesets/tileset_istana.png")
const TELEGRAPH_LANE_SCENE: PackedScene = preload("res://scenes/objects/boss_telegraph_lane.tscn")
const TELEGRAPH_CIRCLE_SCENE: PackedScene = preload("res://scenes/objects/boss_telegraph_circle.tscn")

const TELEGRAPH_WARN_DURATION: float = 0.7
const TELEGRAPH_ACTIVE_DURATION: float = 0.25
const WAVE_GAP_DURATION: float = 0.4
const BOSS_FATIGUE_DURATION: float = 0.8
const COUNTER_TIME_LIMIT: float = 20.0
const STAGE_BASE_SCORE: int = 150
const COMBO_BONUS_STEP: int = 25

const DODGE_AREA_MIN: Vector2 = Vector2(1038.0, 536.0)
const DODGE_AREA_MAX: Vector2 = Vector2(1618.0, 980.0)

const BOSS_ROUNDS: Array[Dictionary] = [
	{
		"title": "Ronde 1/4 — Jurus Udheng! Susun: Ha - Na - Ca - Ra - Ka",
		"sequence": ["Ha", "Na", "Ca", "Ra", "Ka"],
		"cloth_width": 164.0,
		"boss_x": 1735.0,
		"lane_width": 50.0,
		"circle_count": 2,
		"circle_radius": 64.0
	},
	{
		"title": "Ronde 2/4 — Dorong Dewata Cengkar! Susun: Da - Ta - Sa - Wa - La",
		"sequence": ["Da", "Ta", "Sa", "Wa", "La"],
		"cloth_width": 320.0,
		"boss_x": 1795.0,
		"lane_width": 52.0,
		"circle_count": 3,
		"circle_radius": 66.0
	},
	{
		"title": "Ronde 3/4 — Desak ke Tebing Karang! Susun: Pa - Dha - Ja - Ya - Nya",
		"sequence": ["Pa", "Dha", "Ja", "Ya", "Nya"],
		"cloth_width": 476.0,
		"boss_x": 1852.0,
		"lane_width": 56.0,
		"circle_count": 3,
		"circle_radius": 70.0
	},
	{
		"title": "Ronde 4/4 (FINALE) — Akhiri Tirani! Susun: Ma - Ga - Ba - Tha - Nga",
		"sequence": ["Ma", "Ga", "Ba", "Tha", "Nga"],
		"cloth_width": 640.0,
		"boss_x": 1875.0,
		"lane_width": 58.0,
		"circle_count": 4,
		"circle_radius": 72.0
	}
]

const INITIAL_CLOTH_WIDTH: float = 18.0
const INITIAL_BOSS_POS: Vector2 = Vector2(1675.0, 602.0)
const PLAYER_CAST_POS: Vector2 = Vector2(1096.0, 610.0)
const PLAYER_DODGE_START_POS: Vector2 = Vector2(1180.0, 760.0)
const PALACE_MODULATE_COLOR: Color = Color(0.768627, 0.713726, 0.788235, 1.0)

@onready var world_modulate: CanvasModulate = $WorldModulate
@onready var arena_tilemap: TileMapLayer = $ArenaTileMapLayer
@onready var aji_saka: CharacterBody2D = $AjiSaka
@onready var start_checkpoint: Area2D = $Zone1Palace/StartCheckpoint
@onready var checkpoint_pendopo: Area2D = $Zone1Palace/CheckpointPendopo
@onready var palace_guards_root: Node2D = $Zone1Palace/PalaceGuards
@onready var heal_item_palace: Area2D = $Zone1Palace/HealItemPalace
@onready var clue_sign_palace: Area2D = $Zone1Palace/ClueSignPalace

@onready var boss_back_gate: StaticBody2D = $Zone2BossArena/BossBackGate
@onready var boss_back_gate_collision: CollisionShape2D = $Zone2BossArena/BossBackGate/CollisionShape2D
@onready var boss_trigger: Area2D = $Zone2BossArena/BossTrigger
@onready var udheng_cloth: TextureRect = $Zone2BossArena/UdhengCloth
@onready var boss_node: Node2D = $Zone2BossArena/BossDewataCengkar
@onready var boss_emote: Node2D = $Zone2BossArena/BossDewataCengkar/BossEmote
@onready var splash_effect: Polygon2D = $Zone2BossArena/SplashEffect
@onready var grid_cells_root: Node2D = $Zone2BossArena/RoyalUdhengCarpet/UdhengGrid
@onready var dodge_zone_border: ColorRect = $Zone2BossArena/DodgeZoneBorder
@onready var waves_root: Node2D = $Zone2BossArena/SouthSeaLayer/Waves
@onready var projectiles_root: Node2D = $Projectiles

@onready var hud: CanvasLayer = $HUD
@onready var phase_banner_panel: PanelContainer = $BossUILayer/PhaseBannerPanel
@onready var phase_banner_label: Label = $BossUILayer/PhaseBannerPanel/PhaseBannerLabel
@onready var boss_timer_panel: PanelContainer = $BossUILayer/BossTimerPanel
@onready var stage_badge_label: Label = $BossUILayer/BossTimerPanel/HBoxContainer/VBoxContainer/HeaderRow/StageBadgeLabel
@onready var timer_label: Label = $BossUILayer/BossTimerPanel/HBoxContainer/VBoxContainer/HeaderRow/TimerLabel
@onready var timer_progress: ProgressBar = $BossUILayer/BossTimerPanel/HBoxContainer/VBoxContainer/TimerProgressBar
@onready var boss_intro_panel: Control = $BossUILayer/BossIntroPanel
@onready var boss_intro_button: Button = $BossUILayer/BossIntroPanel/CenterContainer/PanelContainer/VBoxContainer/ContinueButton
@onready var aksara_panel: Control = $BossUILayer/AksaraPanel
@onready var game_over_panel: CanvasLayer = $GameOverPanel

var _phase: BossPhase = BossPhase.EXPLORE_ZONE1
var _boss_started: bool = false
var _current_round_index: int = 0
var _current_wave_number: int = 0
var _phase_time_remaining: float = COUNTER_TIME_LIMIT
var _phase_time_max: float = COUNTER_TIME_LIMIT
var _combo_count: int = 0
var _phase_token: int = 0
var _wave_time: float = 0.0
var _wave_base_positions: Array[Vector2] = []
var _active_prompts: Dictionary = {}
var _active_tween: Tween = null


func _ready() -> void:
	_build_palace_and_arena_tilemap()
	GameManager.start_level(3)
	GameManager.configure_level_collection(3, 3, 1, 1, true)
	GameManager.play_bgm("gamelan_bgm")
	if world_modulate != null:
		world_modulate.color = PALACE_MODULATE_COLOR

	if aji_saka.has_method("set_camera_limits"):
		aji_saka.call("set_camera_limits", 0, 0, 2200, 1400)
	if aji_saka.has_method("set_facing_direction"):
		aji_saka.call("set_facing_direction", Vector2.RIGHT)

	start_checkpoint.call("activate", true)
	hud.refresh_all()

	boss_back_gate.visible = false
	boss_back_gate_collision.disabled = true
	boss_timer_panel.visible = false
	phase_banner_panel.visible = false
	boss_intro_panel.visible = false
	dodge_zone_border.visible = false

	aksara_panel.call("configure_boss_dock_mode")
	aksara_panel.visible = false

	_cache_wave_positions()
	_connect_signals()

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_boss_ui_safe_margins):
		vp.size_changed.connect(_apply_boss_ui_safe_margins)
	_apply_boss_ui_safe_margins()

	_phase = BossPhase.EXPLORE_ZONE1
	_boss_started = false
	aji_saka.set_movement_enabled(true)
	hud.call("set_objective", "Menuju Alun-Alun Istana (Hadapi Dewata Cengkar)", boss_trigger)
	hud.show_notification("Istana Medangkamulan: Lewati prajurit pendopo dengan semak/Dash (Shift), lalu hadapi Dewata Cengkar!", 4.8)


func _cache_wave_positions() -> void:
	_wave_base_positions.clear()
	for wave: Node in waves_root.get_children():
		if wave is Control:
			_wave_base_positions.append((wave as Control).position)
		elif wave is Node2D:
			_wave_base_positions.append((wave as Node2D).position)


func _apply_boss_ui_safe_margins() -> void:
	var extra_right: float = 0.0
	var extra_top: float = 0.0
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		var win_size: Vector2i = DisplayServer.window_get_size()
		var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
		var vp_rect: Rect2 = get_viewport().get_visible_rect()
		if win_size.x > 0 and win_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0 and vp_rect.size.x > 0.0 and vp_rect.size.y > 0.0:
			var scale_x: float = vp_rect.size.x / float(win_size.x)
			var scale_y: float = vp_rect.size.y / float(win_size.y)
			extra_right = clampf(float(win_size.x - safe_rect.end.x) * scale_x, 0.0, 72.0)
			extra_top = clampf(float(safe_rect.position.y) * scale_y, 0.0, 48.0)

	var right_m: float = maxf(32.0, extra_right + 12.0)
	var top_m: float = maxf(28.0, extra_top + 10.0)
	var timer_right_edge: float = right_m + 136.0
	if boss_timer_panel != null:
		boss_timer_panel.offset_right = -timer_right_edge
		boss_timer_panel.offset_left = -(timer_right_edge + 540.0)
		boss_timer_panel.offset_top = top_m
		boss_timer_panel.offset_bottom = top_m + 90.0
	if phase_banner_panel != null:
		phase_banner_panel.offset_top = top_m + 96.0
		phase_banner_panel.offset_bottom = top_m + 138.0


func _connect_signals() -> void:
	GameManager.game_over.connect(_on_game_over)

	start_checkpoint.connect("checkpoint_activated", _on_checkpoint_activated)
	checkpoint_pendopo.connect("checkpoint_activated", _on_checkpoint_activated)

	for guard: Node in palace_guards_root.get_children():
		if guard.has_signal("player_caught"):
			guard.connect("player_caught", _on_palace_guard_caught)

	if heal_item_palace != null:
		heal_item_palace.connect("item_collected", _on_heal_item_collected)

	clue_sign_palace.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(clue_sign_palace.get_instance_id()))
	clue_sign_palace.connect("clue_opened", _on_clue_opened)

	boss_trigger.body_entered.connect(_on_boss_trigger_body_entered)
	boss_intro_button.pressed.connect(_on_boss_intro_continue_pressed)

	aksara_panel.connect("puzzle_solved", _on_counter_solved)
	aksara_panel.connect("puzzle_wrong", _on_counter_wrong)

	hud.connect("info_popup_opened", _on_info_popup_opened)
	hud.connect("info_popup_closed", _on_info_popup_closed)

	game_over_panel.connect("retry_requested", _on_retry_requested)


func _build_palace_and_arena_tilemap() -> void:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(64, 64)
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = TILESET_ISTANA_TEX
	atlas.texture_region_size = Vector2i(64, 64)
	for tx: int in range(4):
		for ty: int in range(4):
			atlas.create_tile(Vector2i(tx, ty))
	ts.add_source(atlas, 0)
	arena_tilemap.tile_set = ts
	arena_tilemap.z_index = -6

	# 43x22 tiles = 2752x1408 (extra east ocean columns prevent edge gaps on 20:9/21:9 expand)
	for x: int in range(43):
		for y: int in range(22):
			var tile: Vector2i = Vector2i(0, 1)

			if x <= 14:
				# Zone 1: Palace courtyard & Pendopo hallway
				if x == 0 or y == 0 or y >= 21:
					tile = Vector2i(3, 2)
				elif y >= 10 and y <= 11 and x >= 1 and x <= 14:
					tile = Vector2i(2, 0)
				elif (x == 1 or x == 14) and (y < 9 or y > 12):
					tile = Vector2i(3, 2)
				elif y >= 5 and y <= 16:
					tile = Vector2i(1, 3) if ((x + y) % 2 == 0) else Vector2i(0, 1)
				else:
					tile = Vector2i(0, 0) if ((x + y) % 2 == 0) else Vector2i(1, 0)
			else:
				# Zone 2: 4-Layer Boss Arena & South Sea
				if x >= 30:
					# Layer 4: South Sea ocean tiles
					tile = Vector2i(3, 1) if ((x + y) % 2 == 0) else Vector2i(2, 1)
				elif x >= 28:
					# Layer 3: Brown rocky cliff border
					tile = Vector2i(3, 2) if (y % 2 == 0) else Vector2i(1, 1)
				elif y <= 6 or y >= 16:
					tile = Vector2i(1, 0)
				else:
					# Layer 1: Warm sandstone & gold patterned courtyard tiles
					if (x == 16 or x == 27 or y == 7 or y == 15):
						tile = Vector2i(1, 2)
					elif (x + y) % 2 == 0:
						tile = Vector2i(1, 3)
					else:
						tile = Vector2i(0, 1)

			arena_tilemap.set_cell(Vector2i(x, y), 0, tile)


func _process(delta: float) -> void:
	_animate_south_sea_waves(delta)

	if _phase == BossPhase.COUNTER:
		_process_counter_phase(delta)


func _unhandled_input(event: InputEvent) -> void:
	if _phase == BossPhase.BOSS_INTRO and boss_intro_panel.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_on_boss_intro_continue_pressed()


func _animate_south_sea_waves(delta: float) -> void:
	_wave_time += delta
	var waves: Array[Node] = waves_root.get_children()
	for i: int in range(waves.size()):
		if i >= _wave_base_positions.size():
			break
		var base_pos: Vector2 = _wave_base_positions[i]
		var wave_offset_x: float = sin(_wave_time * (1.8 + float(i) * 0.25) + float(i) * 1.4) * 14.0
		var wave_alpha: float = 0.48 + 0.24 * sin(_wave_time * 2.4 + float(i) * 0.9)
		var wave_node: Node = waves[i]
		if wave_node is Control:
			var ctrl: Control = wave_node as Control
			ctrl.position.x = base_pos.x + wave_offset_x
			ctrl.modulate.a = wave_alpha
		elif wave_node is Node2D:
			var n2d: Node2D = wave_node as Node2D
			n2d.position.x = base_pos.x + wave_offset_x
			n2d.modulate.a = wave_alpha


func _set_zone1_guards_enabled(enabled: bool) -> void:
	for guard: Node in palace_guards_root.get_children():
		if guard.has_method("set_patrol_enabled"):
			guard.call("set_patrol_enabled", enabled)


func _on_interactable_nearby_changed(is_nearby: bool, prompt_text: String, source_id: int) -> void:
	if is_nearby:
		_active_prompts[source_id] = prompt_text
	else:
		_active_prompts.erase(source_id)
	_refresh_zone1_prompt()


func _refresh_zone1_prompt() -> void:
	if _boss_started or hud.call("is_info_popup_open"):
		hud.hide_interaction_prompt()
		return
	if _active_prompts.is_empty():
		hud.hide_interaction_prompt()
	else:
		var keys: Array = _active_prompts.keys()
		hud.show_interaction_prompt(str(_active_prompts[keys[keys.size() - 1]]))


func _on_checkpoint_activated(_pos: Vector2, message: String) -> void:
	hud.show_notification(message, 2.4)


func _on_palace_guard_caught(remaining_hp: int) -> void:
	if remaining_hp > 0:
		hud.show_notification("Tertangkap prajurit istana! Kembali ke checkpoint (-1 HP, sisa %d/%d)" % [remaining_hp, GameManager.max_hp], 2.8)


func _on_heal_item_collected(_healed: bool, message: String) -> void:
	GameManager.register_secret_found("l3_heal_palace")
	hud.show_notification(message, 3.0)


func _on_clue_opened(title: String, clue_text: String, _sign_node: Node) -> void:
	GameManager.register_clue_read("l3_clue_palace")
	hud.call("show_info_popup", title, clue_text)


func _on_info_popup_opened() -> void:
	aji_saka.set_movement_enabled(false)
	_set_zone1_guards_enabled(false)


func _on_info_popup_closed() -> void:
	if _phase == BossPhase.EXPLORE_ZONE1 and GameManager.hp > 0:
		aji_saka.set_movement_enabled(true)
		_set_zone1_guards_enabled(true)
		_refresh_zone1_prompt()


func _on_boss_trigger_body_entered(body: Node2D) -> void:
	if _boss_started or not body.is_in_group("player"):
		return
	_enter_boss_arena()


func _enter_boss_arena() -> void:
	_boss_started = true
	_phase = BossPhase.BOSS_INTRO
	_phase_token += 1
	var intro_token: int = _phase_token

	_set_zone1_guards_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("hide_objective")
	hud.call("set_mobile_controls_visible", false)
	GameManager.play_bgm("boss_gamelan")

	# Close back gate behind Aji Saka, lock Zone 1 checkpoints & save Boss Arena checkpoint
	start_checkpoint.set_deferred("monitoring", false)
	checkpoint_pendopo.set_deferred("monitoring", false)
	boss_back_gate.visible = true
	boss_back_gate_collision.set_deferred("disabled", false)
	GameManager.set_checkpoint(PLAYER_DODGE_START_POS)

	aji_saka.set_movement_enabled(false)
	if aji_saka.has_method("reset_stealth"):
		aji_saka.call("reset_stealth")
	if aji_saka.has_method("set_facing_direction"):
		aji_saka.call("set_facing_direction", Vector2.RIGHT)

	# Smoothly position Aji Saka into arena & lock Camera2D to frame Boss Arena + South Sea
	var walk_in: Tween = create_tween()
	walk_in.tween_property(aji_saka, "global_position", PLAYER_DODGE_START_POS, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if aji_saka.has_method("tween_camera_limits"):
		aji_saka.call("tween_camera_limits", 920, 340, 2200, 1060, 0.65)
	elif aji_saka.has_method("set_camera_limits"):
		aji_saka.call("set_camera_limits", 920, 340, 2200, 1060)

	# Show Boss HUD bar & short Dewata Cengkar intro dialog
	stage_badge_label.text = "Prabu Dewata Cengkar — Ronde 1/4"
	timer_label.text = "Bersiap menghadapi Raja..."
	timer_progress.max_value = 3.0
	timer_progress.value = 3.0
	boss_timer_panel.visible = true
	phase_banner_panel.visible = false

	_reset_boss_visuals()
	boss_intro_panel.visible = true
	boss_intro_button.grab_focus()

	await get_tree().create_timer(3.2).timeout
	if is_inside_tree() and _phase == BossPhase.BOSS_INTRO and _phase_token == intro_token:
		_on_boss_intro_continue_pressed()


func _on_boss_intro_continue_pressed() -> void:
	if _phase != BossPhase.BOSS_INTRO:
		return
	boss_intro_panel.visible = false
	_start_dodge_phase(0)


func _reset_boss_visuals() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	_clear_all_projectiles()
	boss_emote.call("hide_emote")
	_current_round_index = 0
	_current_wave_number = 0
	_combo_count = 0

	udheng_cloth.size.x = INITIAL_CLOTH_WIDTH
	udheng_cloth.modulate = Color(1.0, 1.0, 1.0, 1.0)
	boss_node.position = INITIAL_BOSS_POS
	boss_node.rotation = 0.0
	boss_node.scale = Vector2(1.0, 1.0)
	boss_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
	boss_node.visible = true

	splash_effect.visible = false
	splash_effect.scale = Vector2(0.2, 0.2)
	splash_effect.modulate = Color(1.0, 1.0, 1.0, 0.9)
	_update_grid_highlights(0)


func _process_counter_phase(delta: float) -> void:
	if bool(aksara_panel.get("is_solved")):
		return

	_phase_time_remaining = maxf(0.0, _phase_time_remaining - delta)
	_update_counter_timer_ui()

	if _phase_time_remaining <= 0.0:
		_on_counter_timeout()


func _start_dodge_phase(round_idx: int) -> void:
	_phase_token += 1
	var my_token: int = _phase_token
	_current_round_index = round_idx
	_current_wave_number = 0
	_phase = BossPhase.DODGE

	_clear_all_projectiles()
	boss_emote.call("hide_emote")
	aksara_panel.visible = false
	boss_intro_panel.visible = false
	dodge_zone_border.visible = true

	aji_saka.global_position = PLAYER_DODGE_START_POS
	aji_saka.set_movement_enabled(true)
	hud.call("set_mobile_controls_visible", true)
	if aji_saka.has_method("set_facing_direction"):
		aji_saka.call("set_facing_direction", Vector2.RIGHT)

	stage_badge_label.text = "Prabu Dewata Cengkar — Ronde %d/%d" % [round_idx + 1, BOSS_ROUNDS.size()]
	phase_banner_panel.visible = true
	phase_banner_label.text = "FASE DODGE (Pola 1-2-3)! Hindari penanda merah dengan WASD / D-Pad + DASH!"
	phase_banner_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44, 1.0))
	_update_dodge_wave_ui(0, "Bersiap Pola 1-2-3...")

	_run_dodge_wave_sequence(round_idx, my_token)


func _run_dodge_wave_sequence(round_idx: int, token: int) -> void:
	var round_data: Dictionary = BOSS_ROUNDS[round_idx]
	var wave_total_time: float = TELEGRAPH_WARN_DURATION + TELEGRAPH_ACTIVE_DURATION + 0.14

	# Brief grace beat before Wave 1 so player sees arena clearly
	await get_tree().create_timer(0.45).timeout
	if not _is_dodge_token_valid(token):
		return

	# GELOMBANG 1: 2 jalur merah (lane telegraph) mengarah ke Aji Saka
	_current_wave_number = 1
	_update_dodge_wave_ui(1, "Gelombang 1/3: 2 Jalur Api Merah!")
	phase_banner_label.text = "GELOMBANG 1/3 — Awas 2 Jalur Api Merah! Gunakan DASH!"
	phase_banner_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44, 1.0))
	_spawn_wave_1_aimed_lanes(round_data)

	await get_tree().create_timer(wave_total_time + WAVE_GAP_DURATION).timeout
	if not _is_dodge_token_valid(token):
		return

	# GELOMBANG 2: 2-3 lingkaran merah AoE (3-4 pada Ronde 3-4)
	_current_wave_number = 2
	var circle_count: int = int(round_data["circle_count"])
	_update_dodge_wave_ui(2, "Gelombang 2/3: %d Lingkaran Api!" % circle_count)
	phase_banner_label.text = "GELOMBANG 2/3 — Hindari %d Lingkaran Ledakan Merah!" % circle_count
	phase_banner_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.42, 1.0))
	_spawn_wave_2_aoe_circles(round_data)

	await get_tree().create_timer(wave_total_time + WAVE_GAP_DURATION).timeout
	if not _is_dodge_token_valid(token):
		return

	# GELOMBANG 3: 3 jalur merah menyebar (spread telegraph) melintasi arena Dodge
	_current_wave_number = 3
	_update_dodge_wave_ui(3, "Gelombang 3/3: 3 Jalur Menyebar!")
	phase_banner_label.text = "GELOMBANG 3/3 — 3 Jalur Api Menyebar! Bersiap Counter!"
	phase_banner_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.38, 1.0))
	_spawn_wave_3_spread_lanes(round_data)

	await get_tree().create_timer(wave_total_time).timeout
	if not _is_dodge_token_valid(token):
		return

	# JEDA KELELAHAN BOS (0.8 detik) + Emote "..." sebelum Counter Jurus Udheng
	_play_boss_fatigue_window()
	await get_tree().create_timer(BOSS_FATIGUE_DURATION).timeout
	if not _is_dodge_token_valid(token):
		return

	_start_counter_phase()


func _is_dodge_token_valid(token: int) -> bool:
	return is_inside_tree() and token == _phase_token and _phase == BossPhase.DODGE and GameManager.hp > 0


func _spawn_wave_1_aimed_lanes(round_data: Dictionary) -> void:
	var lane_width: float = float(round_data["lane_width"])
	var spawn_origin: Vector2 = boss_node.global_position + Vector2(-36.0, 6.0)
	var base_dir: Vector2 = (aji_saka.global_position - spawn_origin).normalized()
	if base_dir.is_zero_approx():
		base_dir = Vector2.LEFT

	var side_sign: float = 1.0 if aji_saka.global_position.y < 760.0 else -1.0
	var angle_offsets: Array[float] = [0.0, deg_to_rad(15.0 * side_sign)]
	for i: int in range(angle_offsets.size()):
		var lane: Area2D = TELEGRAPH_LANE_SCENE.instantiate() as Area2D
		projectiles_root.add_child(lane)
		lane.call(
			"setup",
			spawn_origin,
			base_dir.rotated(angle_offsets[i]),
			780.0,
			lane_width,
			TELEGRAPH_WARN_DURATION,
			TELEGRAPH_ACTIVE_DURATION,
			i == 0
		)
	_play_boss_cast_pulse()


func _spawn_wave_2_aoe_circles(round_data: Dictionary) -> void:
	var circle_count: int = int(round_data["circle_count"])
	var circle_radius: float = float(round_data["circle_radius"])
	var centers: Array[Vector2] = []

	# Circle 1 tracks Aji Saka's current position (clamped inside Dodge Arena)
	var player_clamped: Vector2 = Vector2(
		clampf(aji_saka.global_position.x, DODGE_AREA_MIN.x, DODGE_AREA_MAX.x),
		clampf(aji_saka.global_position.y, DODGE_AREA_MIN.y, DODGE_AREA_MAX.y)
	)
	centers.append(player_clamped)

	# Distribute remaining circles around Aji Saka / arena with fair safe gaps for Dash
	var min_spacing: float = circle_radius * 2.15
	for _idx: int in range(1, circle_count):
		var chosen: Vector2 = Vector2.ZERO
		var found: bool = false
		for _attempt: int in range(20):
			var candidate: Vector2 = Vector2(
				randf_range(DODGE_AREA_MIN.x, DODGE_AREA_MAX.x),
				randf_range(DODGE_AREA_MIN.y, DODGE_AREA_MAX.y)
			)
			var spaced_ok: bool = true
			for existing: Vector2 in centers:
				if candidate.distance_to(existing) < min_spacing:
					spaced_ok = false
					break
			if spaced_ok:
				chosen = candidate
				found = true
				break
		if not found:
			chosen = Vector2(
				clampf(player_clamped.x + randf_range(-190.0, 190.0), DODGE_AREA_MIN.x, DODGE_AREA_MAX.x),
				clampf(player_clamped.y + randf_range(-170.0, 170.0), DODGE_AREA_MIN.y, DODGE_AREA_MAX.y)
			)
		centers.append(chosen)

	for i: int in range(centers.size()):
		var circle_aoe: Area2D = TELEGRAPH_CIRCLE_SCENE.instantiate() as Area2D
		projectiles_root.add_child(circle_aoe)
		circle_aoe.call(
			"setup",
			centers[i],
			circle_radius,
			TELEGRAPH_WARN_DURATION,
			TELEGRAPH_ACTIVE_DURATION,
			i == 0
		)
	_play_boss_cast_pulse()


func _spawn_wave_3_spread_lanes(round_data: Dictionary) -> void:
	var lane_width: float = float(round_data["lane_width"])
	var spawn_origin: Vector2 = boss_node.global_position + Vector2(-36.0, 6.0)
	var base_dir: Vector2 = (aji_saka.global_position - spawn_origin).normalized()
	if base_dir.is_zero_approx():
		base_dir = Vector2.LEFT

	var spread_angles: Array[float] = [deg_to_rad(-21.0), 0.0, deg_to_rad(21.0)]
	for i: int in range(spread_angles.size()):
		var lane: Area2D = TELEGRAPH_LANE_SCENE.instantiate() as Area2D
		projectiles_root.add_child(lane)
		lane.call(
			"setup",
			spawn_origin,
			base_dir.rotated(spread_angles[i]),
			820.0,
			lane_width,
			TELEGRAPH_WARN_DURATION,
			TELEGRAPH_ACTIVE_DURATION,
			i == 0
		)
	_play_boss_cast_pulse()


func _play_boss_cast_pulse() -> void:
	var cast_tween: Tween = create_tween()
	cast_tween.tween_property(boss_node, "scale", Vector2(1.12, 0.94), 0.09)
	cast_tween.tween_property(boss_node, "scale", Vector2(1.0, 1.0), 0.14)


func _play_boss_fatigue_window() -> void:
	boss_emote.call("show_emote", "...", BOSS_FATIGUE_DURATION + 0.15)
	_update_dodge_wave_ui(3, "Dewata Cengkar Kelelahan!")
	phase_banner_label.text = "Dewata Cengkar Kelelahan! Saatnya Counter Jurus Udheng!"
	phase_banner_label.add_theme_color_override("font_color", Color(0.56, 1.0, 0.68, 1.0))
	hud.show_notification("Dewata Cengkar Kelelahan! Saatnya Counter Jurus Udheng!", 2.4)

	var tired_tween: Tween = create_tween()
	tired_tween.tween_property(boss_node, "scale", Vector2(1.05, 0.9), 0.25).set_trans(Tween.TRANS_SINE)
	tired_tween.tween_property(boss_node, "scale", Vector2(0.98, 0.96), 0.25).set_trans(Tween.TRANS_SINE)
	tired_tween.tween_property(boss_node, "scale", Vector2(1.0, 1.0), 0.25).set_trans(Tween.TRANS_SINE)


func _start_counter_phase() -> void:
	_phase_token += 1
	_phase = BossPhase.COUNTER
	_phase_time_max = COUNTER_TIME_LIMIT
	_phase_time_remaining = COUNTER_TIME_LIMIT

	_clear_all_projectiles()
	boss_emote.call("hide_emote")
	dodge_zone_border.visible = false
	aji_saka.set_movement_enabled(false)
	hud.call("set_mobile_controls_visible", false)
	if aji_saka.has_method("set_facing_direction"):
		aji_saka.call("set_facing_direction", Vector2.RIGHT)

	var move_tween: Tween = create_tween()
	move_tween.tween_property(aji_saka, "global_position", PLAYER_CAST_POS, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var round_data: Dictionary = BOSS_ROUNDS[_current_round_index]
	var seq_raw: Array = round_data["sequence"]
	var target_seq: Array[String] = []
	for item: Variant in seq_raw:
		target_seq.append(str(item))
	var pool_seq: Array[String] = target_seq.duplicate()

	stage_badge_label.text = "Prabu Dewata Cengkar — Ronde %d/%d" % [_current_round_index + 1, BOSS_ROUNDS.size()]
	phase_banner_panel.visible = true
	phase_banner_label.text = "Dewata Cengkar Kelelahan! Saatnya Counter Jurus Udheng!"
	phase_banner_label.add_theme_color_override("font_color", Color(0.56, 1.0, 0.68, 1.0))
	_update_counter_timer_ui()

	aksara_panel.call("open_puzzle", str(round_data["title"]), target_seq, pool_seq)


func _clear_all_projectiles() -> void:
	for child: Node in projectiles_root.get_children():
		if child.has_method("cancel_attack"):
			child.call("cancel_attack")
		else:
			child.queue_free()


func _update_dodge_wave_ui(wave_num: int, status_text: String) -> void:
	timer_label.text = status_text
	timer_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.42, 1.0))
	timer_progress.max_value = 3.0
	timer_progress.value = float(clampi(wave_num, 0, 3))


func _update_counter_timer_ui() -> void:
	timer_label.text = "Waktu Counter Udheng: %.1f dtk" % _phase_time_remaining
	if _phase_time_remaining <= 6.0:
		timer_label.add_theme_color_override("font_color", Color(1.0, 0.44, 0.38, 1.0))
	else:
		timer_label.add_theme_color_override("font_color", Color(0.66, 1.0, 0.72, 1.0))

	timer_progress.max_value = _phase_time_max
	timer_progress.value = _phase_time_remaining


func _update_grid_highlights(completed_columns: int) -> void:
	var cells: Array[Node] = grid_cells_root.get_children()
	for i: int in range(cells.size()):
		var cell_rect: ColorRect = cells[i] as ColorRect
		if cell_rect != null:
			if i < completed_columns:
				cell_rect.color = Color(1.0, 0.88, 0.38, 0.42)
			else:
				cell_rect.color = Color(0.24, 0.06, 0.08, 0.42)


func _on_counter_solved(_ignored_score: int, _mistakes: int) -> void:
	if _phase != BossPhase.COUNTER:
		return

	_phase = BossPhase.PUSH_ANIM
	_combo_count += 1
	aksara_panel.visible = false

	var combo_bonus: int = _combo_count * COMBO_BONUS_STEP
	var stage_score: int = STAGE_BASE_SCORE + combo_bonus
	GameManager.add_score(stage_score)

	var round_data: Dictionary = BOSS_ROUNDS[_current_round_index]
	var target_cloth_width: float = float(round_data["cloth_width"])
	var target_boss_x: float = float(round_data["boss_x"])

	_update_grid_highlights(_current_round_index + 1)
	phase_banner_label.text = "JURUS UDHENG BERHASIL! Kain membentang %d/4! (+%d Skor, Kombo x%d)" % [
		_current_round_index + 1,
		stage_score,
		_combo_count
	]
	phase_banner_label.add_theme_color_override("font_color", Color(0.56, 1.0, 0.68, 1.0))

	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.tween_property(udheng_cloth, "size:x", target_cloth_width, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(udheng_cloth, "modulate", Color(1.38, 1.28, 0.9, 1.0), 0.25)
	_active_tween.tween_property(boss_node, "position:x", target_boss_x, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(boss_node, "modulate", Color(1.0, 0.42, 0.42, 1.0), 0.18)
	_active_tween.chain().tween_property(udheng_cloth, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.25)
	_active_tween.parallel().tween_property(boss_node, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.25)
	await _active_tween.finished

	if not is_inside_tree() or _phase != BossPhase.PUSH_ANIM:
		return

	var next_round: int = _current_round_index + 1
	if next_round < BOSS_ROUNDS.size():
		hud.show_notification("Kain Udheng %d/4! (+%d Skor) Bersiap untuk Ronde %d!" % [next_round, stage_score, next_round + 1], 2.5)
		await get_tree().create_timer(0.6).timeout
		if not is_inside_tree() or _phase != BossPhase.PUSH_ANIM:
			return
		_start_dodge_phase(next_round)
	else:
		await _play_boss_defeat_finale(stage_score)


func _play_boss_defeat_finale(final_stage_score: int) -> void:
	_phase = BossPhase.FINISHED
	boss_emote.call("hide_emote")
	phase_banner_label.text = "KAIN UDHENG PENUH (4/4)! Prabu Dewata Cengkar terdorong melewati Tebing Karang! (+%d Skor)" % final_stage_score
	phase_banner_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.68, 1.0))

	if aji_saka.has_method("shake_camera"):
		aji_saka.call("shake_camera", 11.0, 0.6)

	if world_modulate != null:
		var dawn_tween: Tween = create_tween()
		dawn_tween.tween_property(world_modulate, "color", Color(1.0, 1.0, 1.0, 1.0), 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.tween_property(boss_node, "position:x", 2065.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_active_tween.tween_property(boss_node, "rotation", TAU * 1.35, 0.95)
	_active_tween.tween_property(boss_node, "scale", Vector2(0.42, 0.42), 0.95)
	_active_tween.tween_property(boss_node, "modulate:a", 0.0, 0.35).set_delay(0.62)

	var arc_tween: Tween = create_tween()
	arc_tween.tween_property(boss_node, "position:y", 490.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	arc_tween.tween_property(boss_node, "position:y", 735.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _active_tween.finished

	if not is_inside_tree():
		return

	boss_node.visible = false
	splash_effect.visible = true
	if aji_saka.has_method("shake_camera"):
		aji_saka.call("shake_camera", 8.0, 0.35)

	var splash_tween: Tween = create_tween()
	splash_tween.set_parallel(true)
	splash_tween.tween_property(splash_effect, "scale", Vector2(1.7, 1.3), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	splash_tween.tween_property(splash_effect, "modulate:a", 0.0, 0.55)

	GameManager.unlock_all_aksara()
	GameManager.play_sfx("victory")
	GameManager.play_bgm("gamelan_bgm")
	hud.show_notification("Prabu Dewata Cengkar Dikalahkan! Aksara Ma-Ga-Ba-Tha-Nga Terbuka!", 3.2)

	await get_tree().create_timer(2.2).timeout
	if not is_inside_tree():
		return
	get_tree().change_scene_to_file(REFLECTION_QUIZ_SCENE_PATH)


func _on_counter_wrong(remaining_hp: int) -> void:
	if _phase != BossPhase.COUNTER:
		return
	_combo_count = 0
	aksara_panel.call("set_input_locked", true)

	if remaining_hp <= 0:
		return

	_phase = BossPhase.PUSH_ANIM
	var token: int = _phase_token
	_play_boss_attack_flash()
	hud.show_notification("Susunan salah! (-1 HP, sisa %d/%d) Kembali ke FASE DODGE Ronde %d!" % [
		remaining_hp,
		GameManager.max_hp,
		_current_round_index + 1
	], 2.8)

	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or token != _phase_token or GameManager.hp <= 0:
		return
	_start_dodge_phase(_current_round_index)


func _on_counter_timeout() -> void:
	if _phase != BossPhase.COUNTER:
		return
	_combo_count = 0
	aksara_panel.call("set_input_locked", true)
	GameManager.take_damage(1)
	GameManager.play_sfx("wrong")

	if GameManager.hp <= 0:
		return

	_phase = BossPhase.PUSH_ANIM
	var token: int = _phase_token
	_play_boss_attack_flash()
	aksara_panel.call(
		"show_external_feedback",
		"Waktu Counter habis! (-1 HP, sisa %d/%d) Kembali ke FASE DODGE!" % [GameManager.hp, GameManager.max_hp],
		Color(1.0, 0.5, 0.38, 1.0)
	)
	hud.show_notification("Waktu Counter habis! (-1 HP) Kembali ke FASE DODGE Ronde %d!" % (_current_round_index + 1), 2.8)

	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or token != _phase_token or GameManager.hp <= 0:
		return
	_start_dodge_phase(_current_round_index)


func _play_boss_attack_flash() -> void:
	var hit_tween: Tween = create_tween()
	hit_tween.tween_property(boss_node, "scale", Vector2(1.16, 1.16), 0.12)
	hit_tween.tween_property(boss_node, "scale", Vector2(1.0, 1.0), 0.16)
	if aji_saka.has_method("start_invincibility"):
		aji_saka.call("start_invincibility", 0.8)


func _on_game_over() -> void:
	_phase_token += 1
	_phase = BossPhase.GAME_OVER
	_clear_all_projectiles()
	boss_emote.call("hide_emote")
	_set_zone1_guards_enabled(false)
	aksara_panel.call("set_input_locked", true)
	aksara_panel.visible = false
	boss_intro_panel.visible = false
	dodge_zone_border.visible = false
	hud.call("close_info_popup")
	aji_saka.set_movement_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("set_mobile_controls_visible", false)


func _on_retry_requested() -> void:
	if world_modulate != null:
		world_modulate.color = PALACE_MODULATE_COLOR
	hud.refresh_all()
	if _boss_started:
		GameManager.play_bgm("boss_gamelan")
		if aji_saka.has_method("set_camera_limits"):
			aji_saka.call("set_camera_limits", 920, 340, 2200, 1060)
		_reset_boss_visuals()
		boss_timer_panel.visible = true
		_start_dodge_phase(0)
		hud.show_notification("Pertarungan Boss diulang di Arena (Ronde 1)! HP pulih (%d/%d)." % [GameManager.hp, GameManager.max_hp], 2.8)
	else:
		_phase = BossPhase.EXPLORE_ZONE1
		_set_zone1_guards_enabled(true)
		aji_saka.set_movement_enabled(true)
		hud.call("set_mobile_controls_visible", true)
		hud.call("set_objective", "Menuju Alun-Alun Istana (Hadapi Dewata Cengkar)", boss_trigger)
		hud.show_notification("Kembali ke checkpoint Istana! HP pulih (%d/%d)." % [GameManager.hp, GameManager.max_hp], 2.6)
