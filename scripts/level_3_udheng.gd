extends Node2D

const EPILOGUE_CUTSCENE_SCENE_PATH: String = "res://scenes/cutscenes/epilogue_cutscene.tscn"
const TILESET_ISTANA_TEX: Texture2D = preload("res://assets/tilesets/tileset_istana.png")

const STAGE_BASE_SCORE: int = 150
const COMBO_BONUS_STEP: int = 25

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
@onready var udheng_seal_zone: Area2D = $Zone2BossArena/UdhengSealZone
@onready var udheng_seal_outer: Polygon2D = $Zone2BossArena/UdhengSealZone/OuterGlow
@onready var boss_controller: Node2D = $Zone2BossArena/BossDewataCengkar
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

var _boss_started: bool = false
var _in_boss_intro: bool = false
var _seal_active: bool = false
var _player_in_seal: bool = false
var _combo_count: int = 0
var _intro_token: int = 0
var _wave_time: float = 0.0
var _seal_pulse_time: float = 0.0
var _wave_base_positions: Array[Vector2] = []
var _active_prompts: Dictionary = {}
var _active_tween: Tween = null


func _ready() -> void:
	_build_palace_and_arena_tilemap()
	var loaded_from_save: bool = GameManager.consume_pending_load_from_save()
	var resume_boss_arena: bool = false
	var saved_udheng_progress: int = 0

	if loaded_from_save:
		GameManager.current_level = 3
		GameManager.is_tutorial_mode = false
		GameManager.set_state(GameManager.GameState.PLAYING)
		GameManager.configure_level_collection(3, 3, 1, 1, false)
		saved_udheng_progress = clampi(GameManager.level3_udheng_progress, 0, 3)
		if GameManager.checkpoint_id == "level3_boss_arena":
			aji_saka.global_position = PLAYER_DODGE_START_POS
			resume_boss_arena = true
		elif GameManager.checkpoint_pos != Vector2.ZERO:
			aji_saka.global_position = GameManager.checkpoint_pos
			if GameManager.checkpoint_id.contains("pendopo"):
				checkpoint_pendopo.set("is_activated", true)
				checkpoint_pendopo.call("_refresh_visual")
			else:
				start_checkpoint.set("is_activated", true)
				start_checkpoint.call("_refresh_visual")
		else:
			start_checkpoint.call("activate", true)
		_restore_saved_level3_world_state()
	else:
		GameManager.start_level(3)
		GameManager.level3_udheng_progress = 0
		GameManager.configure_level_collection(3, 3, 1, 1, true)
		start_checkpoint.call("activate", true)
		SaveManager.save_game()

	AudioManager.play_bgm("gamelan_bgm")
	if world_modulate != null:
		world_modulate.color = PALACE_MODULATE_COLOR

	if aji_saka.has_method("set_camera_limits"):
		aji_saka.call("set_camera_limits", 0, 0, 2200, 1400)
	if aji_saka.has_method("set_facing_direction"):
		aji_saka.call("set_facing_direction", Vector2.RIGHT)

	boss_controller.call("configure", aji_saka, projectiles_root)
	boss_controller.call("reset_to_idle", saved_udheng_progress)
	_restore_boss_visuals_for_progress(saved_udheng_progress)

	hud.refresh_all()

	boss_back_gate.visible = false
	boss_back_gate_collision.disabled = true
	boss_timer_panel.visible = false
	phase_banner_panel.visible = false
	boss_intro_panel.visible = false
	dodge_zone_border.visible = false
	_set_udheng_seal_active(false)

	aksara_panel.call("configure_boss_dock_mode")
	aksara_panel.visible = false

	_cache_wave_positions()
	_connect_signals()

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_boss_ui_safe_margins):
		vp.size_changed.connect(_apply_boss_ui_safe_margins)
	_apply_boss_ui_safe_margins()

	_boss_started = false
	_in_boss_intro = false
	aji_saka.set_movement_enabled(true)
	if resume_boss_arena:
		call_deferred("_enter_boss_arena", saved_udheng_progress)
	else:
		hud.call("set_objective", "Menuju Alun-Alun Istana (Hadapi Dewata Cengkar)", boss_trigger)
		hud.show_notification("Istana Medangkamulan: Lewati prajurit pendopo dengan semak/Dash (Shift/Spasi), lalu hadapi Dewata Cengkar!", 4.8)


func _exit_tree() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	if GameManager != null and GameManager.game_over.is_connected(_on_game_over):
		GameManager.game_over.disconnect(_on_game_over)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_apply_boss_ui_safe_margins):
		vp.size_changed.disconnect(_apply_boss_ui_safe_margins)


func _restore_saved_level3_world_state() -> void:
	var stats_entry: Variant = GameManager.level_stats.get(3, null)
	if not (stats_entry is Dictionary):
		return
	var entry: Dictionary = stats_entry as Dictionary
	var clues_arr: Array = entry.get("clues_read", []) as Array
	var secrets_arr: Array = entry.get("secrets_found", []) as Array
	if clues_arr.has("l3_clue_palace") and clue_sign_palace != null and clue_sign_palace.has_method("restore_read_state"):
		clue_sign_palace.call("restore_read_state")
	if secrets_arr.has("l3_heal_palace") and heal_item_palace != null:
		heal_item_palace.queue_free()
		heal_item_palace = null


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
	var timer_right_edge: float = right_m + 334.0
	if boss_timer_panel != null:
		boss_timer_panel.offset_right = -timer_right_edge
		boss_timer_panel.offset_left = -(timer_right_edge + 456.0)
		boss_timer_panel.offset_top = top_m
		boss_timer_panel.offset_bottom = top_m + 90.0
	if phase_banner_panel != null:
		phase_banner_panel.offset_top = top_m + 96.0
		phase_banner_panel.offset_bottom = top_m + 138.0


func _connect_signals() -> void:
	if GameManager != null and not GameManager.game_over.is_connected(_on_game_over):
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

	udheng_seal_zone.body_entered.connect(_on_udheng_seal_body_entered)
	udheng_seal_zone.body_exited.connect(_on_udheng_seal_body_exited)

	boss_controller.connect("phase_hud_updated", _on_boss_hud_updated)
	boss_controller.connect("vulnerable_seal_changed", _on_vulnerable_seal_changed)
	boss_controller.connect("puzzle_requested", _on_boss_puzzle_requested)
	boss_controller.connect("puzzle_timed_out", _on_boss_puzzle_timed_out)
	boss_controller.connect("phase_cleared", _on_boss_phase_cleared)
	boss_controller.connect("boss_defeated", _on_boss_defeated)

	aksara_panel.connect("puzzle_answer_locked", _on_counter_answer_locked)
	aksara_panel.connect("puzzle_solved", _on_counter_solved)
	aksara_panel.connect("puzzle_wrong", _on_counter_wrong)

	hud.connect("info_popup_opened", _on_info_popup_opened)
	hud.connect("info_popup_closed", _on_info_popup_closed)
	hud.connect("checkpoint_retry_requested", _on_retry_requested)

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

	for x: int in range(43):
		for y: int in range(22):
			var tile: Vector2i = Vector2i(0, 1)
			if x <= 14:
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
				if x >= 30:
					tile = Vector2i(3, 1) if ((x + y) % 2 == 0) else Vector2i(2, 1)
				elif x >= 28:
					tile = Vector2i(3, 2) if (y % 2 == 0) else Vector2i(1, 1)
				elif y <= 6 or y >= 16:
					tile = Vector2i(1, 0)
				else:
					if (x == 16 or x == 27 or y == 7 or y == 15):
						tile = Vector2i(1, 2)
					elif (x + y) % 2 == 0:
						tile = Vector2i(1, 3)
					else:
						tile = Vector2i(0, 1)
			arena_tilemap.set_cell(Vector2i(x, y), 0, tile)


func _process(delta: float) -> void:
	_animate_south_sea_waves(delta)
	if _seal_active and udheng_seal_outer != null:
		_seal_pulse_time += delta
		var s: float = 1.0 + 0.1 * sin(_seal_pulse_time * 6.0)
		udheng_seal_outer.scale = Vector2(s, s)


func _unhandled_input(event: InputEvent) -> void:
	if _in_boss_intro and boss_intro_panel.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_on_boss_intro_continue_pressed()
		return

	if _seal_active and _player_in_seal and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if aji_saka.has_method("mark_interact_consumed"):
			aji_saka.call("mark_interact_consumed")
		boss_controller.call("enter_puzzle_state")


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
		hud.show_notification("Terkena serangan prajurit istana! (-1 HP, sisa %d/%d) — Kebal sesaat 1.5 detik!" % [remaining_hp, GameManager.max_hp], 2.6)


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
	if not _boss_started and GameManager.hp > 0:
		aji_saka.set_movement_enabled(true)
		_set_zone1_guards_enabled(true)
		_refresh_zone1_prompt()


func _on_boss_trigger_body_entered(body: Node2D) -> void:
	if _boss_started or not body.is_in_group("player"):
		return
	_enter_boss_arena(clampi(GameManager.level3_udheng_progress, 0, 3))


func _enter_boss_arena(initial_progress: int = 0) -> void:
	_boss_started = true
	_in_boss_intro = true
	_intro_token += 1
	var my_intro_token: int = _intro_token

	_set_zone1_guards_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("hide_objective")
	hud.call("set_mobile_controls_visible", false)
	AudioManager.play_bgm("boss_gamelan")

	start_checkpoint.set_deferred("monitoring", false)
	checkpoint_pendopo.set_deferred("monitoring", false)
	boss_back_gate.visible = true
	boss_back_gate_collision.set_deferred("disabled", false)
	GameManager.level3_udheng_progress = clampi(initial_progress, 0, 3)
	GameManager.set_checkpoint(PLAYER_DODGE_START_POS, "level3_boss_arena", true)

	aji_saka.set_movement_enabled(false)
	if aji_saka.has_method("reset_stealth"):
		aji_saka.call("reset_stealth")
	if aji_saka.has_method("set_facing_direction"):
		aji_saka.call("set_facing_direction", Vector2.RIGHT)

	var walk_in: Tween = create_tween()
	walk_in.tween_property(aji_saka, "global_position", PLAYER_DODGE_START_POS, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if aji_saka.has_method("tween_camera_limits"):
		aji_saka.call("tween_camera_limits", 920, 340, 2200, 1060, 0.65)
	elif aji_saka.has_method("set_camera_limits"):
		aji_saka.call("set_camera_limits", 920, 340, 2200, 1060)

	_restore_boss_visuals_for_progress(initial_progress)
	stage_badge_label.text = "Prabu Dewata Cengkar — Fase %d/4" % (initial_progress + 1)
	timer_label.text = "Bersiap menghadapi Raja..."
	timer_progress.max_value = 3.0
	timer_progress.value = 3.0
	boss_timer_panel.visible = true
	phase_banner_panel.visible = false
	dodge_zone_border.visible = true

	boss_intro_panel.visible = true
	boss_intro_button.grab_focus()

	await get_tree().create_timer(3.4).timeout
	if is_inside_tree() and _in_boss_intro and _intro_token == my_intro_token:
		_on_boss_intro_continue_pressed()


func _on_boss_intro_continue_pressed() -> void:
	if not _in_boss_intro:
		return
	_in_boss_intro = false
	boss_intro_panel.visible = false
	aji_saka.set_movement_enabled(true)
	hud.call("set_mobile_controls_visible", true)
	phase_banner_panel.visible = true
	boss_controller.call("start_battle", clampi(GameManager.level3_udheng_progress, 0, 3))


func _restore_boss_visuals_for_progress(udheng_done: int) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	var clamped_done: int = clampi(udheng_done, 0, 4)
	_combo_count = 0
	if clamped_done == 0:
		udheng_cloth.size.x = INITIAL_CLOTH_WIDTH
		boss_controller.position = INITIAL_BOSS_POS
	else:
		var prev_cfg: Dictionary = boss_controller.PHASE_CONFIGS[clamped_done - 1]
		udheng_cloth.size.x = float(prev_cfg["cloth_width"])
		boss_controller.position = Vector2(float(prev_cfg["boss_x"]), INITIAL_BOSS_POS.y)

	udheng_cloth.modulate = Color(1.0, 1.0, 1.0, 1.0)
	boss_controller.rotation = 0.0
	boss_controller.scale = Vector2(1.0, 1.0)
	boss_controller.modulate = Color(1.0, 1.0, 1.0, 1.0)
	boss_controller.visible = true
	splash_effect.visible = false
	splash_effect.scale = Vector2(0.2, 0.2)
	splash_effect.modulate = Color(1.0, 1.0, 1.0, 0.9)
	_update_grid_highlights(clamped_done)


func _update_grid_highlights(completed_columns: int) -> void:
	var cells: Array[Node] = grid_cells_root.get_children()
	for i: int in range(cells.size()):
		var cell_rect: ColorRect = cells[i] as ColorRect
		if cell_rect != null:
			if i < completed_columns:
				cell_rect.color = Color(1.0, 0.88, 0.38, 0.44)
			else:
				cell_rect.color = Color(0.24, 0.06, 0.08, 0.42)


func _set_udheng_seal_active(active: bool) -> void:
	_seal_active = active
	udheng_seal_zone.visible = active
	udheng_seal_zone.set_deferred("monitoring", active)
	if not active:
		_player_in_seal = false
		hud.hide_interaction_prompt()
	else:
		call_deferred("_check_player_already_in_seal")


func _check_player_already_in_seal() -> void:
	if not _seal_active or not is_instance_valid(aji_saka):
		return
	if aji_saka.global_position.distance_to(udheng_seal_zone.global_position) <= 82.0:
		_player_in_seal = true
		hud.show_interaction_prompt("[E / AKSI] Aktifkan Segel Udheng!")


func _on_udheng_seal_body_entered(body: Node2D) -> void:
	if not _seal_active or not body.is_in_group("player"):
		return
	_player_in_seal = true
	hud.show_interaction_prompt("[E / AKSI] Aktifkan Segel Udheng!")


func _on_udheng_seal_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_seal = false
	hud.hide_interaction_prompt()


# --- BossController Signal Handlers ---

func _on_boss_hud_updated(
	badge_text: String,
	t_text: String,
	prog_val: float,
	prog_max: float,
	banner_text: String,
	banner_color: Color
) -> void:
	stage_badge_label.text = badge_text
	timer_label.text = t_text
	timer_progress.max_value = maxf(0.1, prog_max)
	timer_progress.value = clampf(prog_val, 0.0, timer_progress.max_value)
	phase_banner_panel.visible = true
	phase_banner_label.text = banner_text
	phase_banner_label.add_theme_color_override("font_color", banner_color)


func _on_vulnerable_seal_changed(is_active: bool) -> void:
	_set_udheng_seal_active(is_active)
	if is_active:
		hud.show_notification("Segel Menyala! Dekati & Tekan AKSI / E", 3.4)


func _on_boss_puzzle_requested(_phase_index: int, phase_data: Dictionary) -> void:
	_set_udheng_seal_active(false)
	dodge_zone_border.visible = false
	aji_saka.set_movement_enabled(false)
	hud.call("set_mobile_controls_visible", false)
	if aji_saka.has_method("set_facing_direction"):
		aji_saka.call("set_facing_direction", Vector2.RIGHT)

	var move_tween: Tween = create_tween()
	move_tween.tween_property(aji_saka, "global_position", PLAYER_CAST_POS, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var seq_raw: Array = phase_data["sequence"] as Array
	var target_seq: Array[String] = []
	for item: Variant in seq_raw:
		target_seq.append(str(item))
	var pool_seq: Array[String] = target_seq.duplicate()
	aksara_panel.call("open_puzzle", str(phase_data["title"]), target_seq, pool_seq, 2)


func _on_counter_wrong(_remaining_hp: int) -> void:
	_combo_count = 0
	boss_controller.call("on_puzzle_wrong")


func _on_boss_puzzle_timed_out(phase_index: int) -> void:
	_combo_count = 0
	aksara_panel.call("set_input_locked", true)
	aksara_panel.visible = false
	dodge_zone_border.visible = true
	aji_saka.global_position = PLAYER_DODGE_START_POS
	aji_saka.set_movement_enabled(true)
	hud.call("set_mobile_controls_visible", true)
	hud.show_notification("Waktu 25 detik habis! HP tetap aman (%d/%d). Kembali menghindari serangan Fase %d!" % [
		GameManager.hp,
		GameManager.max_hp,
		phase_index + 1
	], 3.0)


func _on_counter_answer_locked() -> void:
	boss_controller.call("lock_puzzle_timer_on_solve")


func _on_counter_solved(_ignored_score: int, _mistakes: int) -> void:
	aksara_panel.visible = false
	boss_controller.call("on_puzzle_solved")


func _on_boss_phase_cleared(new_udheng_progress: int, phase_data: Dictionary) -> void:
	_combo_count += 1
	var combo_bonus: int = _combo_count * COMBO_BONUS_STEP
	var stage_score: int = STAGE_BASE_SCORE + combo_bonus
	GameManager.add_score(stage_score)

	var target_cloth_width: float = float(phase_data["cloth_width"])
	var target_boss_x: float = float(phase_data["boss_x"])

	_update_grid_highlights(new_udheng_progress)
	phase_banner_label.text = "JURUS UDHENG BERHASIL! Kain membentang %d/4! Prabu Dewata Cengkar terdorong mundur!" % new_udheng_progress
	phase_banner_label.add_theme_color_override("font_color", Color(0.56, 1.0, 0.68, 1.0))

	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.tween_property(udheng_cloth, "size:x", target_cloth_width, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(udheng_cloth, "modulate", Color(1.38, 1.28, 0.9, 1.0), 0.25)
	_active_tween.tween_property(boss_controller, "position:x", target_boss_x, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(boss_controller, "modulate", Color(1.0, 0.42, 0.42, 1.0), 0.18)
	_active_tween.chain().tween_property(udheng_cloth, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.25)
	_active_tween.parallel().tween_property(boss_controller, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.25)
	await _active_tween.finished

	if not is_inside_tree():
		return

	if new_udheng_progress < 4:
		hud.show_notification("Kain Udheng %d/4 aktif & tersimpan! Bersiap untuk Fase %d!" % [new_udheng_progress, new_udheng_progress + 1], 2.5)
		dodge_zone_border.visible = true
		aji_saka.global_position = PLAYER_DODGE_START_POS
		aji_saka.set_movement_enabled(true)
		hud.call("set_mobile_controls_visible", true)
		await get_tree().create_timer(0.55).timeout
		if not is_inside_tree() or GameManager.hp <= 0:
			return
	boss_controller.call("continue_after_push_anim")


func _on_boss_defeated() -> void:
	GameManager.set_state(GameManager.GameState.CUTSCENE)
	_set_udheng_seal_active(false)
	dodge_zone_border.visible = false
	aksara_panel.visible = false
	aji_saka.set_movement_enabled(false)
	hud.call("set_mobile_controls_visible", false)

	phase_banner_label.text = "KAIN UDHENG PENUH (4/4)! Prabu Dewata Cengkar terlempar ke Laut Selatan!"
	phase_banner_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.68, 1.0))

	if aji_saka.has_method("shake_camera"):
		aji_saka.call("shake_camera", 10.0, 0.55)

	if world_modulate != null:
		var dawn_tween: Tween = create_tween()
		dawn_tween.tween_property(world_modulate, "color", Color(1.0, 1.0, 1.0, 1.0), 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.tween_property(boss_controller, "position:x", 2065.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_active_tween.tween_property(boss_controller, "rotation", TAU * 1.35, 0.95)
	_active_tween.tween_property(boss_controller, "scale", Vector2(0.42, 0.42), 0.95)
	_active_tween.tween_property(boss_controller, "modulate:a", 0.0, 0.35).set_delay(0.62)

	var arc_tween: Tween = create_tween()
	arc_tween.tween_property(boss_controller, "position:y", 490.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	arc_tween.tween_property(boss_controller, "position:y", 735.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _active_tween.finished

	if not is_inside_tree():
		return

	boss_controller.visible = false
	splash_effect.visible = true
	if aji_saka.has_method("shake_camera"):
		aji_saka.call("shake_camera", 7.0, 0.3)

	var splash_tween: Tween = create_tween()
	splash_tween.set_parallel(true)
	splash_tween.tween_property(splash_effect, "scale", Vector2(1.7, 1.3), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	splash_tween.tween_property(splash_effect, "modulate:a", 0.0, 0.55)

	DialogueManager.set_flag("level3_boss_defeated", true)
	GameManager.unlock_all_aksara()
	SaveManager.save_game()
	AudioManager.play_sfx("victory")
	AudioManager.play_bgm("gamelan_bgm")
	hud.show_notification("Prabu Dewata Cengkar Dikalahkan! Medangkamulan kembali damai — menuju Epilog...", 3.0)

	await get_tree().create_timer(2.0).timeout
	if not is_inside_tree():
		return
	get_tree().change_scene_to_file(EPILOGUE_CUTSCENE_SCENE_PATH)


func _on_game_over() -> void:
	_intro_token += 1
	_in_boss_intro = false
	boss_controller.call("halt_for_game_over")
	_set_udheng_seal_active(false)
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
	_intro_token += 1
	_in_boss_intro = false
	boss_intro_panel.visible = false
	_set_udheng_seal_active(false)
	hud.call("close_info_popup")
	if world_modulate != null:
		world_modulate.color = PALACE_MODULATE_COLOR
	aksara_panel.call("set_input_locked", true)
	aksara_panel.visible = false
	hud.refresh_all()
	if _boss_started:
		AudioManager.play_bgm("boss_gamelan")
		if aji_saka.has_method("set_camera_limits"):
			aji_saka.call("set_camera_limits", 920, 340, 2200, 1060)
		var preserved_progress: int = clampi(int(boss_controller.get("udheng_progress")), 0, 3)
		_restore_boss_visuals_for_progress(preserved_progress)
		boss_timer_panel.visible = true
		dodge_zone_border.visible = true
		aji_saka.global_position = PLAYER_DODGE_START_POS
		aji_saka.set_movement_enabled(true)
		hud.call("set_mobile_controls_visible", true)
		boss_controller.call("retry_current_phase")
		hud.show_notification("Retry Arena Boss: Dilanjutkan dari Fase %d/4 (Udheng %d/4 dipertahankan, HP %d/%d)!" % [
			preserved_progress + 1,
			preserved_progress,
			GameManager.hp,
			GameManager.max_hp
		], 3.2)
	else:
		_set_zone1_guards_enabled(true)
		aji_saka.set_movement_enabled(true)
		hud.call("set_mobile_controls_visible", true)
		hud.call("set_objective", "Menuju Alun-Alun Istana (Hadapi Dewata Cengkar)", boss_trigger)
		hud.show_notification("Kembali ke checkpoint Istana! HP pulih (%d/%d)." % [GameManager.hp, GameManager.max_hp], 2.6)
