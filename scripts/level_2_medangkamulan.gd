extends Node2D

const MAIN_MENU_SCENE_PATH: String = "res://scenes/ui/main_menu.tscn"
const LEVEL_2_SCENE_PATH: String = "res://scenes/levels/level_2_medangkamulan.tscn"
const LEVEL_3_SCENE_PATH: String = "res://scenes/levels/level_3_udheng.tscn"
const TILESET_DESA_TEX: Texture2D = preload("res://assets/tilesets/tileset_desa.png")

const PUZZLE_A_ID: String = "villager"
const PUZZLE_B_ID: String = "bridge"

@onready var ground_tilemap: TileMapLayer = $GroundTileMapLayer
@onready var aji_saka: CharacterBody2D = $AjiSaka
@onready var start_checkpoint: Area2D = $StartCheckpoint
@onready var checkpoint_zona_2: Area2D = $CheckpointZona2
@onready var living_npcs_root: Node2D = $LivingNPCs
@onready var mbok_randa_npc: CharacterBody2D = $LivingNPCs/MbokRandaNpc
@onready var warga_petani_1: CharacterBody2D = $LivingNPCs/WargaPetani1
@onready var warga_desa_2: CharacterBody2D = $LivingNPCs/WargaDesa2
@onready var penjaga_gerbang_npc: CharacterBody2D = $LivingNPCs/PenjagaGerbangNpc
@onready var carryable_torch_desa: Area2D = $CarryableTorchDesa
@onready var ancient_brazier_desa: Area2D = $AncientBrazierDesa
@onready var burnable_bush_desa: StaticBody2D = $BurnableBushDesa
@onready var destructible_props_root: Node2D = $DestructibleProps
@onready var clue_sign_north: Area2D = $ClueSigns/ClueSignNorth
@onready var clue_sign_south: Area2D = $ClueSigns/ClueSignSouth
@onready var heal_item_south: Area2D = $HealItemSouth
@onready var guards_root: Node2D = $Guards
@onready var trapped_villager: Area2D = $TrappedVillager
@onready var villager_cage_visual: Node2D = $TrappedVillager/CageVisual
@onready var villager_status_label: Label = $TrappedVillager/StatusLabel
@onready var stone_bridge: StaticBody2D = $StoneBridge
@onready var dora_sembada_zone: Area2D = $DoraSembadaZone
@onready var dora_sembada_label: Label = $DoraSembadaZone/StatusLabel
@onready var final_gate: Node2D = $FinalGate
@onready var final_gate_closed: Node2D = $FinalGate/ClosedVisual
@onready var final_gate_open: Node2D = $FinalGate/OpenVisual
@onready var final_gate_trigger: Area2D = $FinalGate/OpenTrigger

@onready var hud: CanvasLayer = $HUD
@onready var aksara_panel: Control = $OverlayLayer/AksaraPanel
@onready var dialogue_panel: Control = $OverlayLayer/DialoguePanel
@onready var level_complete_panel: Control = $OverlayLayer/LevelCompletePanel
@onready var stars_label: Label = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/StarsLabel
@onready var score_summary_label: Label = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ScoreSummaryLabel
@onready var detail_label: Label = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/DetailLabel
@onready var level_3_status_label: Label = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/Level3StatusLabel
@onready var next_level_3_button: Button = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/NextLevel3Button
@onready var main_menu_button: Button = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/MainMenuButton
@onready var replay_button: Button = $OverlayLayer/LevelCompletePanel/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/ReplayButton
@onready var game_over_panel: CanvasLayer = $GameOverPanel

var _villager_rescued: bool = false
var _bridge_unlocked: bool = false
var _dialogue_completed: bool = false
var _level_finished: bool = false
var _mbok_randa_rest_used: bool = false
var _brazier_quest_completed: bool = false
var _died_in_level: bool = false
var _player_near_villager: bool = false
var _player_near_dora_sembada: bool = false
var _active_puzzle_id: String = ""
var _total_mistakes: int = 0
var _active_prompts: Dictionary = {}
var _compass_refresh_timer: float = 0.0


func _ready() -> void:
	_build_desa_tilemap()
	GameManager.start_level(2)
	GameManager.configure_level_collection(2, 3, 2, 3, true)
	GameManager.play_bgm("gamelan_bgm")
	if aji_saka.has_method("set_camera_limits"):
		aji_saka.call("set_camera_limits", 0, 0, 2800, 2000)

	start_checkpoint.call("activate", true)
	hud.refresh_all()

	aksara_panel.visible = false
	dialogue_panel.visible = false
	level_complete_panel.visible = false
	final_gate_closed.visible = true
	final_gate_open.visible = false
	level_3_status_label.text = ""

	_connect_signals()
	_update_mission_compass()
	hud.show_notification("Desa Medangkamulan: Sapa Mbok Randa, bantu warga menyalakan Pedupaan dengan Obor Pusaka, & ikuti Kompas Misi!", 5.0)


func _build_desa_tilemap() -> void:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(64, 64)
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = TILESET_DESA_TEX
	atlas.texture_region_size = Vector2i(64, 64)
	for tx: int in range(4):
		for ty: int in range(4):
			atlas.create_tile(Vector2i(tx, ty))
	ts.add_source(atlas, 0)
	ground_tilemap.tile_set = ts
	ground_tilemap.z_index = -6

	# 44x32 tiles = 2816x2048 (Camera limits 0..2800, 0..2000)
	for x: int in range(44):
		for y: int in range(32):
			var tile: Vector2i = Vector2i(0, 0)
			if x == 0 or y == 0 or y >= 31 or x >= 43:
				tile = Vector2i(3, 2)
			elif x >= 29 and x <= 31:
				tile = Vector2i(0, 1)
			elif x == 28 or x == 32:
				tile = Vector2i(1, 1)
			elif x >= 33:
				tile = Vector2i(2, 2)
			else:
				tile = Vector2i(1, 0) if ((x * 5 + y * 11) % 7 == 0) else Vector2i(0, 0)

			# Alun-Alun Pasar Desa plaza (tx 16..21, ty 13..17)
			if x >= 16 and x <= 21 and y >= 13 and y <= 17:
				tile = Vector2i(1, 3)

			# Main center village road (ty 14..16, west to river & east courtyard)
			if y >= 14 and y <= 16 and x >= 2 and x <= 41:
				if x < 29 or x > 31:
					tile = Vector2i(2, 0) if x < 33 else Vector2i(1, 3)

			# North alternative route (Kebun Utara Stealth, ty 5..6, tx 8..26)
			if y >= 5 and y <= 6 and x >= 8 and x <= 26:
				tile = Vector2i(2, 0)
			if x >= 8 and x <= 9 and y >= 6 and y <= 14:
				tile = Vector2i(2, 0)
			if x >= 25 and x <= 26 and y >= 6 and y <= 14:
				tile = Vector2i(2, 0)

			# South alternative route (Tepi Hutan & Mural 2, ty 25..26, tx 8..26)
			if y >= 25 and y <= 26 and x >= 8 and x <= 26:
				tile = Vector2i(2, 0)
			if x >= 8 and x <= 9 and y >= 16 and y <= 26:
				tile = Vector2i(2, 0)
			if x >= 25 and x <= 26 and y >= 16 and y <= 26:
				tile = Vector2i(2, 0)

			# Secret southern nook path
			if x >= 10 and x <= 12 and y >= 27 and y <= 29:
				tile = Vector2i(0, 2)

			ground_tilemap.set_cell(Vector2i(x, y), 0, tile)


func _connect_signals() -> void:
	GameManager.game_over.connect(_on_game_over)

	start_checkpoint.connect("checkpoint_activated", _on_checkpoint_activated)
	checkpoint_zona_2.connect("checkpoint_activated", _on_checkpoint_activated)

	for npc: Node in living_npcs_root.get_children():
		if npc.has_signal("player_nearby_changed"):
			npc.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(npc.get_instance_id()))
		if npc.has_signal("dialogue_requested"):
			npc.connect("dialogue_requested", _on_living_npc_dialogue_requested)

	carryable_torch_desa.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(carryable_torch_desa.get_instance_id()))
	carryable_torch_desa.connect("torch_picked_up", _on_torch_desa_picked_up)

	ancient_brazier_desa.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(ancient_brazier_desa.get_instance_id()))
	ancient_brazier_desa.connect("notification_requested", _on_notification_requested)
	ancient_brazier_desa.connect("brazier_lit", _on_desa_brazier_lit)

	if burnable_bush_desa != null:
		burnable_bush_desa.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(burnable_bush_desa.get_instance_id()))
		burnable_bush_desa.connect("notification_requested", _on_notification_requested)
		burnable_bush_desa.connect("bush_burned", _on_desa_bush_burned)

	for prop: Node in destructible_props_root.get_children():
		if prop.has_signal("player_nearby_changed"):
			prop.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(prop.get_instance_id()))
		if prop.has_signal("notification_requested"):
			prop.connect("notification_requested", _on_notification_requested)

	clue_sign_north.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(clue_sign_north.get_instance_id()))
	clue_sign_north.connect("clue_opened", _on_clue_sign_opened)
	clue_sign_south.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(clue_sign_south.get_instance_id()))
	clue_sign_south.connect("clue_opened", _on_clue_sign_opened)

	if heal_item_south != null:
		heal_item_south.connect("item_collected", _on_heal_item_collected)

	for guard: Node in guards_root.get_children():
		if guard.has_signal("player_caught"):
			guard.connect("player_caught", _on_guard_caught_player)

	trapped_villager.body_entered.connect(_on_villager_body_entered)
	trapped_villager.body_exited.connect(_on_villager_body_exited)

	stone_bridge.connect("player_nearby_changed", _on_interactable_nearby_changed.bind(stone_bridge.get_instance_id()))
	stone_bridge.connect("bridge_puzzle_requested", _on_bridge_puzzle_requested)

	dora_sembada_zone.body_entered.connect(_on_dora_sembada_body_entered)
	dora_sembada_zone.body_exited.connect(_on_dora_sembada_body_exited)

	final_gate_trigger.body_entered.connect(_on_final_gate_trigger_entered)

	aksara_panel.connect("puzzle_solved", _on_aksara_puzzle_solved)
	aksara_panel.connect("panel_closed", _on_modal_closed)

	dialogue_panel.connect("dialogue_resolved", _on_dialogue_resolved)
	dialogue_panel.connect("branch_choice_selected", _on_npc_branch_choice_selected)
	dialogue_panel.connect("panel_closed", _on_modal_closed)

	hud.connect("info_popup_opened", _on_info_popup_opened)
	hud.connect("info_popup_closed", _on_info_popup_closed)

	game_over_panel.connect("retry_requested", _on_retry_requested)

	next_level_3_button.pressed.connect(_on_next_level_3_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	replay_button.pressed.connect(_on_replay_pressed)


func _process(delta: float) -> void:
	_compass_refresh_timer += delta
	if _compass_refresh_timer >= 0.35:
		_compass_refresh_timer = 0.0
		_update_mission_compass()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if not _is_gameplay_active():
		return

	if _player_near_villager and not _villager_rescued:
		get_viewport().set_input_as_handled()
		if aji_saka.has_method("mark_interact_consumed"):
			aji_saka.call("mark_interact_consumed")
		_open_villager_puzzle()
	elif _player_near_dora_sembada and not _dialogue_completed:
		get_viewport().set_input_as_handled()
		if aji_saka.has_method("mark_interact_consumed"):
			aji_saka.call("mark_interact_consumed")
		_open_dora_sembada_dialogue()


func _is_gameplay_active() -> bool:
	var can_move_val: Variant = aji_saka.get("can_move")
	if can_move_val is bool and not can_move_val:
		return false
	return not aksara_panel.visible and not dialogue_panel.visible and not level_complete_panel.visible and not hud.call("is_info_popup_open")


func _set_guards_enabled(enabled: bool) -> void:
	for guard: Node in guards_root.get_children():
		if guard.has_method("set_patrol_enabled"):
			guard.call("set_patrol_enabled", enabled)


func _get_read_murals_count() -> int:
	var count: int = 0
	if bool(clue_sign_north.get("has_been_read")):
		count += 1
	if bool(clue_sign_south.get("has_been_read")):
		count += 1
	return count


func _update_mission_compass() -> void:
	if _level_finished or level_complete_panel.visible:
		hud.call("hide_objective")
		return

	if not _villager_rescued:
		hud.call("set_objective", "Bebaskan Warga Desa (Alun-Alun Pasar)", trapped_villager)
		return

	if not _bridge_unlocked:
		var read_count: int = _get_read_murals_count()
		if read_count < 2:
			var unread_signs: Array[Node2D] = []
			if not bool(clue_sign_north.get("has_been_read")):
				unread_signs.append(clue_sign_north)
			if not bool(clue_sign_south.get("has_been_read")):
				unread_signs.append(clue_sign_south)
			var nearest: Node2D = unread_signs[0]
			var best_d: float = aji_saka.global_position.distance_to(nearest.global_position)
			for s: Node2D in unread_signs:
				var d: float = aji_saka.global_position.distance_to(s.global_position)
				if d < best_d:
					best_d = d
					nearest = s
			hud.call("set_objective", "Cari 2 Mural Sandi Jembatan (%d/2)" % read_count, nearest)
		else:
			hud.call("set_objective", "Buka Jembatan Batu (Sungai Timur)", stone_bridge)
		return

	if not _dialogue_completed:
		hud.call("set_objective", "Tengahi Dora & Sembada (Halaman Timur)", dora_sembada_zone)
		return

	hud.call("set_objective", "Masuki Gerbang Medangkamulan!", final_gate)


func _on_interactable_nearby_changed(is_nearby: bool, prompt_text: String, source_id: int) -> void:
	if is_nearby:
		_active_prompts[source_id] = prompt_text
	else:
		_active_prompts.erase(source_id)
	_refresh_hud_prompt()


func _refresh_hud_prompt() -> void:
	if not _is_gameplay_active():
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


func _on_torch_desa_picked_up() -> void:
	hud.show_notification("Obor Pusaka Desa terangkat! Nyalakan Pedupaan Penjaga Desa atau bakar Semak Berduri Selatan!", 4.2)


func _on_desa_brazier_lit(_brazier: Node) -> void:
	if _brazier_quest_completed:
		return
	_brazier_quest_completed = true
	GameManager.register_secret_found("l2_brazier_desa")
	warga_petani_1.call("set_mission_completed", true)
	warga_petani_1.call("clear_emote")
	warga_desa_2.call("set_mission_completed", true)
	GameManager.add_score(75)
	hud.show_notification("Pedupaan Penjaga Desa menyala! Warga merasa lega & memberi bonus +75 Skor!", 4.4)


func _on_desa_bush_burned() -> void:
	GameManager.register_secret_found("l2_bush_south")


func _on_living_npc_dialogue_requested(npc: Node) -> void:
	aji_saka.set_movement_enabled(false)
	_set_guards_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("set_mobile_controls_visible", false)

	var npc_id: String = str(npc.get("npc_id"))
	var npc_title: String = str(npc.get("npc_name"))
	var portrait: Texture2D = npc.get("portrait_texture") as Texture2D
	var body_text: String = str(npc.call("get_active_dialogue"))
	var choices: Array[Dictionary] = []

	match npc_id:
		"mbok_randa":
			npc.call("clear_emote")
			choices = [
				{
					"id": "mbok_lore",
					"label": "1) Ceritakan tentang Prabu Dewata Cengkar",
					"reply": "Mbok Randa: \"Dahulu Medangkamulan adalah negeri yang makmur, nak. Namun Prabu Dewata Cengkar menjadi raja yang tamak dan kejam—setiap bulan rakyat dipaksa menyerahkan manusia sebagai upeti. Hanya orang bijaksana sepertimu yang sanggup menghentikan tiraninya!\"",
					"feedback": "Narasi Legenda: Tirani Prabu Dewata Cengkar membuat rakyat Medangkamulan menderita.",
					"sfx": "correct"
				},
				{
					"id": "mbok_rest",
					"label": "2) Bolehkah saya beristirahat sejenak?",
					"reply": "",
					"feedback": "",
					"sfx": ""
				},
				{
					"id": "mbok_clue",
					"label": "3) Di mana saya bisa menemukan petunjuk sandi?",
					"reply": "Mbok Randa: \"Untuk membuka Jembatan Batu di sungai timur, carilah 2 Mural Kuno: satu di dekat Sumur Utara dan satu lagi di tepi hutan Selatan. Coba juga bakar Semak Berduri di selatan dengan Obor Pusaka dan pecahkan Guci di sudut desa!\"",
					"feedback": "Petunjuk: Cek Sumur Utara, Hutan Selatan, serta jalur rahasia di balik Semak Berduri!",
					"sfx": "correct"
				}
			]
		"warga_petani_1":
			if not _brazier_quest_completed:
				choices = [
					{
						"id": "tani_accept",
						"label": "1) Baik, saya akan menyalakan Pedupaan Penjaga Desa!",
						"reply": "Pak Tani: \"Terima kasih, Tuan Aji Saka! Obor Pusaka ada di dekat rumah ini—angkat dengan [E / AKSI], lalu bawa ke Pedupaan Penjaga Desa di sebelah tenggara!\"",
						"feedback": "Misi Opsional: Nyalakan Pedupaan Penjaga Desa (+50 & +75 Bonus Skor)!",
						"sfx": "correct"
					},
					{
						"id": "tani_guard_tip",
						"label": "2) Bagaimana cara melewati prajurit patroli?",
						"reply": "Pak Tani: \"Masuklah ke dalam Semak Hijau (Stealth) saat prajurit melintas, atau gunakan Dash (Shift / tombol DASH) untuk melesat cepat di celah patroli!\"",
						"feedback": "Tips Stealth: Aji Saka tak terlihat prajurit saat bersembunyi di semak hijau.",
						"sfx": "correct"
					}
				]
		"penjaga_gerbang":
			npc.call("clear_emote")
			choices = [
				{
					"id": "gate_secret",
					"label": "1) Rahasia apa yang ada di selatan desa?",
					"reply": "Penjaga Gerbang: \"Ssst... di sisi selatan desa ada Semak Berduri yang hanya bisa dibakar dengan Obor Pusaka. Di baliknya ada jalan pintas menuju Ramuan Pemulih dan semak berisi koin!\"",
					"feedback": "Petunjuk Rahasia: Bawa Obor Pusaka ke Semak Berduri Selatan!",
					"sfx": "correct"
				},
				{
					"id": "gate_boss_tip",
					"label": "2) Seperti apa Prabu Dewata Cengkar di Istana?",
					"reply": "Penjaga Gerbang: \"Raja sangat kuat! Serangannya menandai lantai dengan warna merah sebelum api menyambar (pola 1-2-3). Hindari dengan DASH, lalu susun aksara saat Raja kelelahan!\"",
					"feedback": "Tips Bos Level 3: Perhatikan penanda merah 1-2-3 sebelum meluncurkan Counter!",
					"sfx": "correct"
				}
			]

	dialogue_panel.call("open_branching_dialogue", npc_title, body_text, choices, portrait, npc)


func _on_npc_branch_choice_selected(choice_id: String, npc: Node) -> void:
	if choice_id != "mbok_rest":
		return
	if _mbok_randa_rest_used:
		GameManager.play_sfx("correct")
		dialogue_panel.call(
			"show_branch_reply",
			"Mbok Randa: \"Kamu tadi sudah beristirahat di sini, nak. Semangatlah menolong warga Medangkamulan!\"",
			"Istirahat Mbok Randa hanya dapat digunakan satu kali.",
			Color(1.0, 0.88, 0.56, 1.0)
		)
		return

	_mbok_randa_rest_used = true
	if npc != null and npc.has_method("set_mission_completed"):
		npc.call("set_mission_completed", true)
	if GameManager.hp < GameManager.max_hp:
		GameManager.heal_hp(1)
		GameManager.play_sfx("pickup")
		hud.refresh_all()
		dialogue_panel.call(
			"show_branch_reply",
			"Mbok Randa: \"Minumlah wedang jahe hangat ini, nak Aji Saka. Semoga tenagamu pulih kembali!\"",
			"Beristirahat di rumah Mbok Randa: +1 HP pulih (%d/%d)!" % [GameManager.hp, GameManager.max_hp],
			Color(0.48, 0.98, 0.58, 1.0)
		)
	else:
		GameManager.add_score(30)
		GameManager.play_sfx("pickup")
		hud.refresh_all()
		dialogue_panel.call(
			"show_branch_reply",
			"Mbok Randa: \"Wah, tenagamu masih prima! Ambillah bekal semangat ini sebagai berkah perjalananmu, nak!\"",
			"HP sudah penuh — Bonus Semangat dari Mbok Randa: +30 Skor!",
			Color(1.0, 0.92, 0.46, 1.0)
		)


func _on_clue_sign_opened(title: String, clue_text: String, sign_node: Node) -> void:
	if sign_node == clue_sign_north:
		GameManager.register_clue_read("l2_mural_north")
	elif sign_node == clue_sign_south:
		GameManager.register_clue_read("l2_mural_south")
	hud.call("show_info_popup", title, clue_text)
	_update_mission_compass()


func _on_heal_item_collected(_healed: bool, message: String) -> void:
	GameManager.register_secret_found("l2_heal_south")
	hud.show_notification(message, 3.0)


func _on_info_popup_opened() -> void:
	aji_saka.set_movement_enabled(false)
	_set_guards_enabled(false)


func _on_info_popup_closed() -> void:
	if not aksara_panel.visible and not dialogue_panel.visible and not level_complete_panel.visible and GameManager.hp > 0:
		aji_saka.set_movement_enabled(true)
		_set_guards_enabled(true)
		_refresh_hud_prompt()
		_update_mission_compass()


func _on_checkpoint_activated(_pos: Vector2, message: String) -> void:
	hud.show_notification(message, 2.4)


func _on_guard_caught_player(remaining_hp: int) -> void:
	if remaining_hp > 0:
		hud.show_notification("Tertangkap prajurit! Kembali ke checkpoint (-1 HP, sisa %d/%d)" % [remaining_hp, GameManager.max_hp], 2.8)


func _on_villager_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_near_villager = true
	if not _villager_rescued:
		_on_interactable_nearby_changed(true, "[E] Selamatkan Warga (Puzzle Aksara)", trapped_villager.get_instance_id())


func _on_villager_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_near_villager = false
	_on_interactable_nearby_changed(false, "", trapped_villager.get_instance_id())


func _open_villager_puzzle() -> void:
	_active_puzzle_id = PUZZLE_A_ID
	aji_saka.set_movement_enabled(false)
	_set_guards_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("set_mobile_controls_visible", false)
	var target: Array[String] = ["Da", "Ta", "Sa", "Wa", "La"]
	var pool: Array[String] = ["Da", "Ta", "Sa", "Wa", "La"]
	aksara_panel.call(
		"open_puzzle",
		"Selamatkan Warga! Susun baris kedua Aksara Jawa: Da - Ta - Sa - Wa - La",
		target,
		pool
	)


func _on_bridge_puzzle_requested() -> void:
	if _bridge_unlocked:
		return
	if not _villager_rescued:
		hud.show_notification("Bebaskan Warga Desa di Alun-Alun Pasar terlebih dahulu!", 3.2)
		return

	_active_puzzle_id = PUZZLE_B_ID
	aji_saka.set_movement_enabled(false)
	_set_guards_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("set_mobile_controls_visible", false)
	var target: Array[String] = ["Pa", "Dha", "Ja", "Ya", "Nya"]
	var pool: Array[String] = ["Pa", "Dha", "Ja", "Ya", "Nya"]
	var title_prompt: String = "Buka Jembatan Batu! Susun sandi baris ketiga (dari 2 Mural Kuno):"
	if _get_read_murals_count() >= 2:
		title_prompt = "Buka Jembatan Batu! Susun sandi 2 Mural Kuno: Pa - Dha - Ja - Ya - Nya"
	aksara_panel.call("open_puzzle", title_prompt, target, pool)


func _on_aksara_puzzle_solved(_earned_score: int, mistakes: int) -> void:
	_total_mistakes += mistakes
	if _active_puzzle_id == PUZZLE_A_ID:
		_villager_rescued = true
		villager_cage_visual.visible = false
		villager_status_label.text = "Warga Selamat!\nTerima kasih!"
		villager_status_label.add_theme_color_override("font_color", Color(0.56, 1.0, 0.68, 1.0))
		_on_interactable_nearby_changed(false, "", trapped_villager.get_instance_id())
		hud.show_notification("Warga berhasil diselamatkan! Cari 2 Mural Kuno di Utara & Selatan untuk membuka Jembatan Batu!", 4.0)
	elif _active_puzzle_id == PUZZLE_B_ID:
		_bridge_unlocked = true
		stone_bridge.call("unlock_bridge")
		hud.show_notification("Jembatan Batu terbuka! Seberangi sungai menuju Halaman Timur Medangkamulan.", 3.5)

	_active_puzzle_id = ""
	aji_saka.set_movement_enabled(true)
	_set_guards_enabled(true)
	hud.call("set_mobile_controls_visible", true)
	_refresh_hud_prompt()
	_update_mission_compass()


func _on_dora_sembada_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_near_dora_sembada = true
	if not _dialogue_completed:
		_on_interactable_nearby_changed(true, "[E] Tengahi Dora & Sembada", dora_sembada_zone.get_instance_id())


func _on_dora_sembada_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_near_dora_sembada = false
	_on_interactable_nearby_changed(false, "", dora_sembada_zone.get_instance_id())


func _open_dora_sembada_dialogue() -> void:
	aji_saka.set_movement_enabled(false)
	_set_guards_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("set_mobile_controls_visible", false)
	dialogue_panel.call("open_dialogue")


func _on_dialogue_resolved(_earned_score: int, mistakes: int) -> void:
	_dialogue_completed = true
	_total_mistakes += mistakes
	dora_sembada_label.text = "Dora & Sembada\n[Berdamai]"
	dora_sembada_label.add_theme_color_override("font_color", Color(0.56, 1.0, 0.68, 1.0))
	_on_interactable_nearby_changed(false, "", dora_sembada_zone.get_instance_id())

	final_gate_closed.visible = false
	final_gate_open.visible = true
	penjaga_gerbang_npc.call("set_mission_completed", true)
	penjaga_gerbang_npc.call("clear_emote")

	aji_saka.set_movement_enabled(true)
	_set_guards_enabled(true)
	hud.call("set_mobile_controls_visible", true)
	_update_mission_compass()
	hud.show_notification("Dora & Sembada berdamai! Gerbang Medangkamulan terbuka — melangkahlah ke gerbang timur!", 4.2)


func _on_final_gate_trigger_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if not _dialogue_completed or _level_finished:
		return
	_level_finished = true
	_show_level_complete()


func _show_level_complete() -> void:
	aji_saka.set_movement_enabled(false)
	_set_guards_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("hide_objective")
	hud.call("set_mobile_controls_visible", false)

	var stars: int = _calculate_stars()
	GameManager.complete_level(stars)
	GameManager.play_sfx("victory")

	var star_icons: String = ""
	for i: int in range(3):
		star_icons += "★ " if i < stars else "☆ "
	star_icons = star_icons.strip_edges()

	var summary: Dictionary = GameManager.get_level_collection_summary(2)
	stars_label.text = "%s  (%d/3 Bintang)" % [star_icons, stars]
	score_summary_label.text = "Skor Akhir: %d" % GameManager.score
	detail_label.text = "Lontar: %d/%d  |  Mural: %d/%d  |  Rahasia/Pedupaan: %d/%d  |  Sisa HP: %d/%d" % [
		int(summary["lontar_found"]),
		int(summary["lontar_total"]),
		int(summary["clues_found"]),
		int(summary["clues_total"]),
		int(summary["secrets_found"]),
		int(summary["secrets_total"]),
		GameManager.hp,
		GameManager.max_hp
	]
	level_3_status_label.text = ""
	level_complete_panel.visible = true
	next_level_3_button.grab_focus()


func _calculate_stars() -> int:
	var exp_ratio: float = GameManager.get_level_exploration_ratio(2)
	if not _died_in_level and _total_mistakes == 0 and GameManager.hp >= 2 and exp_ratio >= 0.6:
		return 3
	if (_total_mistakes <= 2 and GameManager.hp >= 2) or exp_ratio >= 0.5:
		return 2
	return 1


func _on_modal_closed() -> void:
	_active_puzzle_id = ""
	if not level_complete_panel.visible and GameManager.hp > 0:
		aji_saka.set_movement_enabled(true)
		_set_guards_enabled(true)
		hud.call("set_mobile_controls_visible", true)
		stone_bridge.call("refresh_prompt_if_nearby")
		_refresh_hud_prompt()


func _on_game_over() -> void:
	_died_in_level = true
	_active_puzzle_id = ""
	aksara_panel.visible = false
	dialogue_panel.visible = false
	hud.call("close_info_popup")
	_set_guards_enabled(false)
	hud.hide_interaction_prompt()
	hud.call("set_mobile_controls_visible", false)


func _on_retry_requested() -> void:
	_set_guards_enabled(true)
	hud.call("set_mobile_controls_visible", true)
	hud.refresh_all()
	_refresh_hud_prompt()
	_update_mission_compass()
	hud.show_notification("Kembali ke checkpoint! HP pulih (%d/%d)." % [GameManager.hp, GameManager.max_hp], 2.6)


func _on_next_level_3_pressed() -> void:
	get_tree().change_scene_to_file(LEVEL_3_SCENE_PATH)


func _on_main_menu_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func _on_replay_pressed() -> void:
	get_tree().change_scene_to_file(LEVEL_2_SCENE_PATH)
