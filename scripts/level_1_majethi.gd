extends Node2D

const MAIN_MENU_SCENE_PATH: String = "res://scenes/ui/main_menu.tscn"
const DEPARTURE_CUTSCENE_PATH: String = "res://scenes/cutscenes/departure_cutscene.tscn"
const TILESET_MAJETHI_TEX: Texture2D = preload("res://assets/tilesets/tileset_majethi.png")

@onready var ground_tilemap: TileMapLayer = $GroundTileMapLayer
@onready var aji_saka: CharacterBody2D = $AjiSaka
@onready var lontars_root: Node2D = $Lontars
@onready var pressure_plates_root: Node2D = $PressurePlates
@onready var push_blocks_root: Node2D = $PushBlocks
@onready var push_block_ra: CharacterBody2D = $PushBlocks/PushBlockRa
@onready var push_block_ka: CharacterBody2D = $PushBlocks/PushBlockKa
@onready var lever_gate_candi: Node2D = $LeverGateCandi
@onready var heal_item_north: Area2D = $HealItemNorth
@onready var clue_sign_hub: Area2D = $ClueSignHub
@onready var prasasti: Area2D = $Prasasti
@onready var sembada_npc: CharacterBody2D = $SembadaNpc
@onready var carryable_torch: Area2D = $CarryableTorchMajethi
@onready var burnable_bush_north: StaticBody2D = $BurnableBushNorth
@onready var destructible_props_root: Node2D = $DestructibleProps
@onready var hud: CanvasLayer = $HUD
@onready var reset_blocks_button: Button = $OverlayLayer/ResetBlocksButton
@onready var aksara_panel: Control = $OverlayLayer/AksaraPanel
@onready var dialogue_panel: Control = $OverlayLayer/DialoguePanel
@onready var level_complete_panel: Control = $OverlayLayer/LevelCompletePanel
@onready var stars_label: Label = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/StarsLabel
@onready var score_summary_label: Label = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ScoreSummaryLabel
@onready var detail_label: Label = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/DetailLabel
@onready var next_level_2_button: Button = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/NextLevel2Button
@onready var main_menu_button: Button = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/MainMenuButton
@onready var replay_button: Button = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/ReplayButton

var _active_prompts: Dictionary = {}
var _activated_plates: int = 0
var _total_plates: int = 2
var _compass_refresh_timer: float = 0.0
var _current_zone_id: String = ""


func _ready() -> void:
	_build_majethi_tilemap()
	var loaded_from_save: bool = GameManager.consume_pending_load_from_save()
	if loaded_from_save:
		GameManager.current_level = 1
		GameManager.is_tutorial_mode = true
		GameManager.set_state(GameManager.GameState.PLAYING)
		GameManager.configure_level_collection(1, 3, 2, 3, false)
		if GameManager.checkpoint_pos != Vector2.ZERO:
			aji_saka.global_position = GameManager.checkpoint_pos
		else:
			GameManager.set_checkpoint(aji_saka.global_position, "level1_start", false)
		_remove_already_collected_lontars()
		_restore_saved_level1_world_state()
	else:
		GameManager.start_level(1)
		GameManager.configure_level_collection(1, 3, 2, 3, true)
		GameManager.set_checkpoint(aji_saka.global_position, "level1_start", true)

	AudioManager.play_bgm("gamelan_bgm")

	if aji_saka.has_method("set_camera_limits"):
		aji_saka.call("set_camera_limits", 0, 0, 2400, 1800)

	if sembada_npc != null:
		sembada_npc.set("completion_flag", "level1_prasasti_done")
		if bool(DialogueManager.get_flag("level1_prasasti_done", false)):
			sembada_npc.call("set_mission_completed", true)
			sembada_npc.call("clear_emote")

	hud.refresh_all()
	aksara_panel.visible = false
	dialogue_panel.visible = false
	level_complete_panel.visible = false

	_connect_signals()
	_update_mission_compass()
	_current_zone_id = _detect_player_zone()
	hud.show_notification("✦ Alun-Alun Prasasti Majethi ✦  Jelajahi Utara, Barat, & Selatan! (Shift/Spasi: Dash, R: Reset Balok, Esc: Pause)", 4.6)


func _remove_already_collected_lontars() -> void:
	for lontar: Node in lontars_root.get_children():
		var aksara_val: Variant = lontar.get("aksara_name")
		if aksara_val is String and GameManager.collected_lontar.has(aksara_val):
			lontar.queue_free()


func _restore_saved_level1_world_state() -> void:
	var stats_entry: Variant = GameManager.level_stats.get(1, null)
	if not (stats_entry is Dictionary):
		return
	var entry: Dictionary = stats_entry as Dictionary
	var clues_arr: Array = entry.get("clues_read", []) as Array
	var secrets_arr: Array = entry.get("secrets_found", []) as Array
	if clues_arr.has("l1_clue_hub") and clue_sign_hub != null and clue_sign_hub.has_method("restore_read_state"):
		clue_sign_hub.call("restore_read_state")
	if secrets_arr.has("l1_bush_north") and burnable_bush_north != null:
		burnable_bush_north.queue_free()
		burnable_bush_north = null
	if secrets_arr.has("l1_heal_north") and heal_item_north != null:
		heal_item_north.queue_free()
		heal_item_north = null


func _connect_signals() -> void:
	for lontar: Node in lontars_root.get_children():
		if lontar.has_signal("player_nearby_changed"):
			lontar.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(lontar.get_instance_id()))
		if lontar.has_signal("picked_up"):
			lontar.connect("picked_up", _on_lontar_picked_up)

	_total_plates = pressure_plates_root.get_child_count()
	for plate: Node in pressure_plates_root.get_children():
		if plate.has_signal("plate_activated"):
			plate.connect("plate_activated", _on_pressure_plate_activated)

	lever_gate_candi.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(lever_gate_candi.get_instance_id()))
	lever_gate_candi.connect("gate_opened", _on_candi_gate_opened)

	if heal_item_north != null:
		heal_item_north.connect("item_collected", _on_heal_item_collected)

	clue_sign_hub.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(clue_sign_hub.get_instance_id()))
	clue_sign_hub.connect("clue_opened", _on_clue_opened)

	prasasti.call("set_active_plates_count", 0)
	prasasti.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(prasasti.get_instance_id()))
	prasasti.connect("notification_requested", _on_notification_requested)
	prasasti.connect("aksara_panel_requested", _on_aksara_panel_requested)

	aksara_panel.connect("puzzle_solved", _on_aksara_puzzle_solved)
	aksara_panel.connect("panel_closed", _on_aksara_panel_closed)

	dialogue_panel.connect("panel_closed", _on_dialogue_panel_closed)

	sembada_npc.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(sembada_npc.get_instance_id()))
	sembada_npc.connect("dialogue_requested", _on_sembada_dialogue_requested)

	carryable_torch.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(carryable_torch.get_instance_id()))
	carryable_torch.connect("torch_picked_up", _on_torch_picked_up)

	if burnable_bush_north != null:
		burnable_bush_north.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(burnable_bush_north.get_instance_id()))
		burnable_bush_north.connect("notification_requested", _on_notification_requested)
		burnable_bush_north.connect("bush_burned", _on_north_bush_burned)

	for prop: Node in destructible_props_root.get_children():
		if prop.has_signal("player_nearby_changed"):
			prop.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(prop.get_instance_id()))
		if prop.has_signal("notification_requested"):
			prop.connect("notification_requested", _on_notification_requested)
		if prop.has_signal("prop_destroyed"):
			prop.connect("prop_destroyed", _on_destructible_prop_destroyed)

	hud.connect("info_popup_opened", _on_info_popup_opened)
	hud.connect("info_popup_closed", _on_info_popup_closed)
	hud.connect("checkpoint_retry_requested", _on_checkpoint_retry_requested)

	next_level_2_button.pressed.connect(_on_next_level_2_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	replay_button.pressed.connect(_on_replay_pressed)
	if reset_blocks_button != null:
		reset_blocks_button.pressed.connect(_reset_unlocked_push_blocks)
	_refresh_reset_blocks_button()


func _process(delta: float) -> void:
	_compass_refresh_timer += delta
	if _compass_refresh_timer >= 0.35:
		_compass_refresh_timer = 0.0
		_update_mission_compass()
		_refresh_reset_blocks_button()
		_check_zone_banner_transition()


func _detect_player_zone() -> String:
	var p: Vector2 = aji_saka.global_position
	if p.x >= 960.0 and p.x <= 1660.0 and p.y >= 640.0 and p.y <= 1160.0:
		return "alun_alun"
	if p.y < 600.0:
		return "hutan_utara"
	if p.x < 780.0 and p.y >= 600.0 and p.y <= 1300.0:
		return "pantai_barat"
	if p.y > 1220.0:
		return "reruntuhan_selatan"
	if p.x > 1860.0 and p.y >= 680.0 and p.y <= 1100.0:
		return "dermaga_timur"
	return _current_zone_id


func _check_zone_banner_transition() -> void:
	if aksara_panel.visible or dialogue_panel.visible or level_complete_panel.visible:
		return
	var next_zone: String = _detect_player_zone()
	if next_zone.is_empty() or next_zone == _current_zone_id:
		return
	_current_zone_id = next_zone
	match next_zone:
		"alun_alun":
			hud.show_notification("✦ Alun-Alun Prasasti Majethi ✦", 2.2)
		"hutan_utara":
			hud.show_notification("✦ Zona Utara: Hutan Bambu ✦", 2.2)
		"pantai_barat":
			hud.show_notification("✦ Zona Barat: Pantai & Dermaga Tua ✦", 2.2)
		"reruntuhan_selatan":
			hud.show_notification("✦ Zona Selatan: Reruntuhan Candi ✦", 2.2)
		"dermaga_timur":
			hud.show_notification("✦ Dermaga Timur Majethi ✦", 2.2)


func _unhandled_input(event: InputEvent) -> void:
	if aksara_panel.visible or dialogue_panel.visible or level_complete_panel.visible or hud.call("is_info_popup_open"):
		return

	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.physical_keycode == KEY_R:
			get_viewport().set_input_as_handled()
			_reset_unlocked_push_blocks()
			return


func _refresh_reset_blocks_button() -> void:
	if reset_blocks_button == null:
		return
	var modal_open: bool = aksara_panel.visible or dialogue_panel.visible or level_complete_panel.visible or bool(hud.call("is_info_popup_open"))
	if hud.has_method("is_any_panel_open"):
		modal_open = modal_open or bool(hud.call("is_any_panel_open"))
	var tree_paused: bool = get_tree() != null and get_tree().paused
	reset_blocks_button.visible = (not modal_open) and (not tree_paused) and (_activated_plates < _total_plates)


func _reset_unlocked_push_blocks() -> void:
	var reset_count: int = 0
	for block: Node in push_blocks_root.get_children():
		if block.has_method("reset_position") and bool(block.call("reset_position")):
			reset_count += 1
	if reset_count > 0:
		GameManager.play_sfx("push_block")
		hud.show_notification("Posisi %d balok batu dikembalikan ke titik awal!" % reset_count, 2.4)
		_update_mission_compass()
	else:
		hud.show_notification("Semua balok batu sudah terkunci pada Pressure Plate!", 2.2)


func _build_majethi_tilemap() -> void:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(64, 64)
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = TILESET_MAJETHI_TEX
	atlas.texture_region_size = Vector2i(64, 64)
	for tx: int in range(4):
		for ty: int in range(4):
			atlas.create_tile(Vector2i(tx, ty))
	ts.add_source(atlas, 0)
	ground_tilemap.tile_set = ts
	ground_tilemap.z_index = -6

	# 38x29 tiles = 2432x1856 (Camera limits 0..2400, 0..1800)
	for x: int in range(38):
		for y: int in range(29):
			var tile: Vector2i = Vector2i(0, 0)

			# Borders & Coasts
			if x <= 2:
				tile = Vector2i(3, 1) if x <= 1 else Vector2i(2, 1)
			elif x >= 34:
				tile = Vector2i(3, 1) if x >= 35 else Vector2i(2, 1)
			elif y == 0 or y >= 27:
				tile = Vector2i(3, 2)
			elif x >= 32:
				tile = Vector2i(0, 2)
			elif x >= 3 and x <= 8 and y >= 9 and y <= 19:
				tile = Vector2i(0, 2)
			else:
				var h: int = (x * 7 + y * 13) % 9
				if h == 0:
					tile = Vector2i(2, 0)
				elif h % 2 == 0:
					tile = Vector2i(1, 0)

			# Zona Tengah: Alun-Alun Prasasti stone plaza (tx 15..24, ty 10..17)
			if x >= 15 and x <= 24 and y >= 10 and y <= 17:
				tile = Vector2i(0, 3)

			# Zona Selatan: Reruntuhan Candi stone ruins (tx 12..25, ty 19..25)
			if x >= 12 and x <= 25 and y >= 19 and y <= 25:
				tile = Vector2i(1, 1) if (x == 12 or x == 25 or y == 25) else Vector2i(0, 1)
				if x >= 13 and x <= 24 and y >= 20 and y <= 24:
					tile = Vector2i(0, 3)

			# Spoke paths connecting Hub to 4 corners
			# North spoke into Bamboo/Tree Labyrinth
			if x >= 18 and x <= 19 and y >= 4 and y <= 10:
				tile = Vector2i(3, 0)
			if y >= 3 and y <= 4 and x >= 13 and x <= 19:
				tile = Vector2i(3, 0)
			# Secret NE path to HealItem
			if y == 4 and x >= 20 and x <= 28:
				tile = Vector2i(3, 0)

			# West spoke & Ra push-block corridor (berbelok!)
			if y >= 12 and y <= 13 and x >= 8 and x <= 15:
				tile = Vector2i(3, 0)
			if x >= 10 and x <= 11 and y >= 13 and y <= 16:
				tile = Vector2i(3, 0)
			if y >= 15 and y <= 16 and x >= 6 and x <= 11:
				tile = Vector2i(3, 0)

			# South spoke into Temple Ruins (west entrance + central Ka shortcut)
			if x >= 13 and x <= 15 and y >= 17 and y <= 23:
				tile = Vector2i(3, 0)
			if x >= 18 and x <= 20 and y >= 17 and y <= 22:
				tile = Vector2i(3, 0)

			# East spoke to Dermaga Majethi
			if y >= 13 and y <= 14 and x >= 24 and x <= 33:
				tile = Vector2i(3, 0)

			# Wooden piers: Old West Pier & East Majethi Pier
			if y >= 13 and y <= 14 and x >= 1 and x <= 4:
				tile = Vector2i(2, 2)
			if y >= 13 and y <= 14 and x >= 33 and x <= 37:
				tile = Vector2i(2, 2)

			ground_tilemap.set_cell(Vector2i(x, y), 0, tile)


func _update_mission_compass() -> void:
	if level_complete_panel.visible:
		hud.call("hide_objective")
		return

	var done_count: int = GameManager.collected_lontar.size() + _activated_plates
	var total_tasks: int = GameManager.LEVEL_1_REQUIRED_LONTAR + _total_plates

	if prasasti.call("is_ready_to_open"):
		hud.call("set_objective", "Buka Segel Prasasti Majethi (%d/%d Siap!)" % [done_count, total_tasks], prasasti)
		return

	var candidates: Array[Dictionary] = []
	for lontar: Node in lontars_root.get_children():
		if is_instance_valid(lontar) and lontar is Node2D and not lontar.is_queued_for_deletion():
			candidates.append({
				"node": lontar,
				"label": "Cari Lontar & Batu Aksara (%d/%d)" % [done_count, total_tasks]
			})

	if is_instance_valid(push_block_ra) and not bool(push_block_ra.get("is_locked")):
		candidates.append({
			"node": push_block_ra,
			"label": "Dorong Batu 'Ra' ke Plate Tengah (%d/%d)" % [done_count, total_tasks]
		})

	if is_instance_valid(push_block_ka) and not bool(push_block_ka.get("is_locked")):
		if not bool(lever_gate_candi.get("is_open")):
			candidates.append({
				"node": lever_gate_candi,
				"label": "Tarik Tuas Candi Selatan untuk Batu 'Ka' (%d/%d)" % [done_count, total_tasks]
			})
		else:
			candidates.append({
				"node": push_block_ka,
				"label": "Dorong Batu 'Ka' ke Plate Tengah (%d/%d)" % [done_count, total_tasks]
			})

	if candidates.is_empty():
		hud.call("set_objective", "Periksa Prasasti Majethi", prasasti)
		return

	var best_node: Node2D = null
	var best_label: String = ""
	var best_dist: float = INF
	for entry: Dictionary in candidates:
		var node_ref: Node2D = entry["node"] as Node2D
		var d: float = aji_saka.global_position.distance_to(node_ref.global_position)
		if d < best_dist:
			best_dist = d
			best_node = node_ref
			best_label = str(entry["label"])

	hud.call("set_objective", best_label, best_node)


func _on_lontar_picked_up(aksara_name: String) -> void:
	call_deferred("_update_mission_compass")
	if not aksara_panel.visible and not dialogue_panel.visible and not level_complete_panel.visible:
		aji_saka.set_movement_enabled(false)
		hud.hide_interaction_prompt()
		hud.call("set_mobile_controls_visible", false)
		aksara_panel.call("open_recognition", aksara_name, "Tahap 1 — Gulungan Lontar '%s' Ditemukan!" % aksara_name)
		_refresh_reset_blocks_button()


func _on_candi_gate_opened() -> void:
	hud.show_notification("Pagar Candi terbuka! Sekarang dorong Balok Batu 'Ka' ke utara menuju Pressure Plate!", 3.6)
	_update_mission_compass()


func _on_heal_item_collected(_healed: bool, message: String) -> void:
	GameManager.register_secret_found("l1_heal_north")
	hud.show_notification(message, 3.0)


func _on_clue_opened(title: String, clue_text: String, _sign_node: Node) -> void:
	GameManager.register_clue_read("l1_clue_hub")
	hud.call("show_info_popup", title, clue_text)


func _on_checkpoint_retry_requested() -> void:
	aji_saka.set_movement_enabled(true)
	hud.call("set_mobile_controls_visible", true)
	hud.refresh_all()
	_update_mission_compass()
	hud.show_notification("Kembali ke checkpoint Pulau Majethi! HP pulih (%d/%d)." % [GameManager.hp, GameManager.max_hp], 2.6)


func _on_info_popup_opened() -> void:
	aji_saka.set_movement_enabled(false)
	_refresh_reset_blocks_button()


func _on_info_popup_closed() -> void:
	if not aksara_panel.visible and not dialogue_panel.visible and not level_complete_panel.visible:
		aji_saka.set_movement_enabled(true)
		_refresh_prompt()
	_refresh_reset_blocks_button()


func _on_torch_picked_up() -> void:
	hud.show_notification("Obor Pusaka terangkat! Dekati Semak Berduri di timur laut hutan untuk membakarnya (tekan E/AKSI untuk meletakkan).", 4.2)


func _on_north_bush_burned() -> void:
	GameManager.register_secret_found("l1_bush_north")
	sembada_npc.call("clear_emote")


func _on_destructible_prop_destroyed(prop_node: Node) -> void:
	if prop_node != null and str(prop_node.get("drop_type")) == "Petunjuk":
		GameManager.register_secret_found("l1_guci_clue")


func _on_sembada_dialogue_requested(npc: Node) -> void:
	AksaraLearningManager.register_npc_interaction("sembada")
	aji_saka.set_movement_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("set_mobile_controls_visible", false)
	var choices: Array[Dictionary] = [
		{
			"id": "torch_guide",
			"label": "1) Bagaimana cara menggunakan Obor Pusaka?",
			"reply": "Sembada: \"Dekati Obor Pusaka lalu tekan [E / AKSI] untuk mengangkatnya! Bawa obor mendekati Semak Berduri di utara-timur hutan untuk membakarnya dan membuka jalan pintas bonus. Tekan [E / AKSI] lagi di tempat terbuka untuk meletakkan obor.\"",
			"feedback": "Tips: Kamu juga bisa memecahkan Guci & Semak Kering saat tidak membawa obor!",
			"sfx": "correct"
		},
		{
			"id": "prasasti_guide",
			"label": "2) Bagaimana cara membuka segel Prasasti Majethi?",
			"reply": "Sembada: \"Kumpulkan 3 Gulungan Lontar (Ha, Na, Ca) dan dorong Balok Batu Ra serta Ka ke atas Pressure Plate di Alun-Alun. Lalu periksa Prasasti dan susun urutan Ha - Na - Ca - Ra - Ka!\"",
			"feedback": "Ikuti panah Kompas Misi di pojok kanan atas untuk panduan cepat!",
			"sfx": "correct"
		}
	]
	dialogue_panel.call(
		"open_branching_dialogue",
		"Sembada — Abdi Setia Pulau Majethi",
		str(npc.call("get_active_dialogue")),
		choices,
		npc.get("portrait_texture") as Texture2D,
		npc
	)


func _on_dialogue_panel_closed() -> void:
	if not aksara_panel.visible and not level_complete_panel.visible:
		aji_saka.set_movement_enabled(true)
		hud.call("set_mobile_controls_visible", true)
		_refresh_prompt()
	_refresh_reset_blocks_button()


func _on_pressure_plate_activated(is_active: bool) -> void:
	if not is_active:
		return
	_activated_plates = mini(_total_plates, _activated_plates + 1)
	prasasti.call("set_active_plates_count", _activated_plates)
	GameManager.add_score(35)
	_update_mission_compass()

	if prasasti.call("is_ready_to_open"):
		hud.show_notification("Pressure Plate aktif (%d/%d)! Semua syarat terpenuhi — periksa Prasasti Majethi!" % [_activated_plates, _total_plates], 3.8)
	else:
		hud.show_notification("Pressure Plate aktif! (%d/%d) — Lanjutkan ke balok/lontar tersisa." % [_activated_plates, _total_plates], 2.8)


func _on_interactable_nearby_changed(is_nearby: bool, prompt_text: String, source_id: int) -> void:
	if is_nearby:
		_active_prompts[source_id] = prompt_text
	else:
		_active_prompts.erase(source_id)
	_refresh_prompt()


func _refresh_prompt() -> void:
	if aksara_panel.visible or dialogue_panel.visible or level_complete_panel.visible or hud.call("is_info_popup_open"):
		hud.hide_interaction_prompt()
		return
	if _active_prompts.is_empty():
		hud.hide_interaction_prompt()
	else:
		var keys: Array = _active_prompts.keys()
		var latest_prompt: String = str(_active_prompts[keys[keys.size() - 1]])
		hud.show_interaction_prompt(latest_prompt)


func _on_notification_requested(message: String) -> void:
	hud.show_notification(message, 3.4)


func _on_aksara_panel_requested() -> void:
	aji_saka.set_movement_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("set_mobile_controls_visible", false)
	aksara_panel.open_panel()
	_refresh_reset_blocks_button()


func _on_aksara_panel_closed() -> void:
	if not level_complete_panel.visible:
		aji_saka.set_movement_enabled(true)
		hud.call("set_mobile_controls_visible", true)
		prasasti.refresh_prompt_if_nearby()
		_refresh_prompt()
	_refresh_reset_blocks_button()


func _on_aksara_puzzle_solved(_earned_score: int, mistakes: int) -> void:
	AudioManager.play_sfx("victory")
	DialogueManager.set_flag("level1_prasasti_done", true)
	GameManager.register_clue_read("l1_prasasti")
	prasasti.mark_as_solved()
	sembada_npc.call("set_mission_completed", true)
	sembada_npc.call("clear_emote")
	aji_saka.set_movement_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("hide_objective")
	hud.call("set_mobile_controls_visible", false)

	var stars: int = _calculate_stars(mistakes)
	GameManager.complete_level(stars)

	var star_icons: String = ""
	for i: int in range(3):
		star_icons += "★ " if i < stars else "☆ "
	star_icons = star_icons.strip_edges()

	var summary: Dictionary = GameManager.get_level_collection_summary(1)
	var bd: Dictionary = AksaraLearningManager.get_score_breakdown()
	stars_label.text = "%s  (%d/3 Bintang)" % [star_icons, stars]
	score_summary_label.text = "Skor Total (S): %.1f / 100 — %s" % [float(bd["S"]), str(bd["title"])]
	detail_label.text = "Akurasi (A 50%%): %.0f%%  |  Penguasaan (P 30%%): %.0f%%  |  Eksplorasi (E 20%%): %.0f%%\nLontar: %d/%d  |  Prasasti/Petunjuk: %d/%d  |  Rahasia: %d/%d  |  Sisa HP: %d/%d" % [
		float(bd["A"]),
		float(bd["P"]),
		float(bd["E"]),
		int(summary["lontar_found"]),
		int(summary["lontar_total"]),
		int(summary["clues_found"]),
		int(summary["clues_total"]),
		int(summary["secrets_found"]),
		int(summary["secrets_total"]),
		GameManager.hp,
		GameManager.max_hp
	]

	level_complete_panel.visible = true
	next_level_2_button.grab_focus()


func _calculate_stars(mistakes: int) -> int:
	var exp_ratio: float = GameManager.get_level_exploration_ratio(1)
	if mistakes == 0 and exp_ratio >= 0.6:
		return 3
	if mistakes <= 2 or exp_ratio >= 0.4:
		return 2
	return 1


func _on_next_level_2_pressed() -> void:
	get_tree().change_scene_to_file(DEPARTURE_CUTSCENE_PATH)


func _on_main_menu_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func _on_replay_pressed() -> void:
	GameManager.start_new_game()
	get_tree().reload_current_scene()
