extends CanvasLayer

signal panel_opened()
signal panel_closed()

const BLOCKING_MODAL_NAMES: PackedStringArray = [
	"AksaraPanel",
	"DialoguePanel",
	"SettingsPanel",
	"LevelCompletePanel",
	"BossIntroPanel",
	"InfoOverlay"
]

@export var allow_shortcut_toggle: bool = true
@export var pause_tree_when_open: bool = true

@onready var root_control: Control = $RootControl
@onready var summary_label: Label = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HeaderRow/TitleVBox/SummaryLabel
@onready var close_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HeaderRow/CloseButton
@onready var level1_items_hbox: HBoxContainer = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/LevelsRow/Level1Card/VBox/ItemsRow
@onready var level1_status_label: Label = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/LevelsRow/Level1Card/VBox/StatusLabel
@onready var level2_status_label: Label = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/LevelsRow/Level2Card/VBox/StatusLabel
@onready var level3_status_label: Label = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/LevelsRow/Level3Card/VBox/StatusLabel
@onready var hanacaraka_song_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TablePanel/VBox/TableHeaderRow/HanacarakaSongButton
@onready var hanacaraka_rows_vbox: VBoxContainer = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TablePanel/VBox/RowsVBox

var _did_pause_tree: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_control.visible = false
	close_button.pressed.connect(close_panel)
	hanacaraka_song_button.pressed.connect(_on_hanacaraka_song_pressed)

	if AudioManager != null:
		if not AudioManager.aksara_voice_started.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_started.connect(_on_voice_state_changed)
		if not AudioManager.aksara_voice_finished.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_finished.connect(_on_voice_state_changed)
	_refresh_hanacaraka_song_button()

	if GameManager != null:
		if not GameManager.lontar_collected.is_connected(_on_inventory_data_changed_str):
			GameManager.lontar_collected.connect(_on_inventory_data_changed_str)
		if not GameManager.collection_updated.is_connected(_on_inventory_data_changed):
			GameManager.collection_updated.connect(_on_inventory_data_changed)
	if AksaraLearningManager != null:
		if not AksaraLearningManager.aksara_progress_changed.is_connected(_on_aksara_changed):
			AksaraLearningManager.aksara_progress_changed.connect(_on_aksara_changed)


func _exit_tree() -> void:
	if AudioManager != null:
		if AudioManager.aksara_voice_started.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_started.disconnect(_on_voice_state_changed)
		if AudioManager.aksara_voice_finished.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_finished.disconnect(_on_voice_state_changed)
	if GameManager != null:
		if GameManager.lontar_collected.is_connected(_on_inventory_data_changed_str):
			GameManager.lontar_collected.disconnect(_on_inventory_data_changed_str)
		if GameManager.collection_updated.is_connected(_on_inventory_data_changed):
			GameManager.collection_updated.disconnect(_on_inventory_data_changed)
	if AksaraLearningManager != null:
		if AksaraLearningManager.aksara_progress_changed.is_connected(_on_aksara_changed):
			AksaraLearningManager.aksara_progress_changed.disconnect(_on_aksara_changed)
	if _did_pause_tree and get_tree() != null:
		get_tree().paused = false
		_did_pause_tree = false


func _unhandled_input(event: InputEvent) -> void:
	if root_control.visible:
		if event.is_action_pressed("open_inventory") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			close_panel()
		return

	if not allow_shortcut_toggle:
		return

	if event.is_action_pressed("open_inventory"):
		if _is_blocked_by_other_modal():
			return
		get_viewport().set_input_as_handled()
		open_panel()


func is_panel_open() -> bool:
	return root_control.visible


func toggle_panel() -> void:
	if root_control.visible:
		close_panel()
	elif not _is_blocked_by_other_modal():
		open_panel()


func open_panel() -> void:
	if root_control.visible:
		return

	_refresh_contents()
	_refresh_hanacaraka_song_button()
	root_control.visible = true
	if pause_tree_when_open and get_tree() != null and not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true
	close_button.grab_focus()
	panel_opened.emit()


func close_panel() -> void:
	if not root_control.visible:
		return
	if AudioManager != null and AudioManager.is_hanacaraka_playing():
		AudioManager.stop_aksara_voice()
	root_control.visible = false
	if _did_pause_tree and get_tree() != null:
		get_tree().paused = false
		_did_pause_tree = false
	panel_closed.emit()


func _on_inventory_data_changed() -> void:
	if root_control.visible:
		_refresh_contents()


func _on_inventory_data_changed_str(_arg: String) -> void:
	if root_control.visible:
		_refresh_contents()


func _on_aksara_changed(_aksara_name: String, _record: Dictionary) -> void:
	if root_control.visible:
		_refresh_contents()


func _on_hanacaraka_song_pressed() -> void:
	if AudioManager == null:
		return
	if AudioManager.is_hanacaraka_playing():
		AudioManager.stop_aksara_voice()
	else:
		AudioManager.play_hanacaraka_song()
	_refresh_hanacaraka_song_button()


func _on_voice_state_changed(_clip_id: String) -> void:
	_refresh_hanacaraka_song_button()


func _refresh_hanacaraka_song_button() -> void:
	if hanacaraka_song_button == null or AudioManager == null:
		return
	if AudioManager.is_hanacaraka_playing():
		hanacaraka_song_button.text = "■ Stop Hanacaraka"
	else:
		hanacaraka_song_button.text = "▶ Putar Hanacaraka"


func _refresh_contents() -> void:
	var total_sum: Dictionary = GameManager.get_total_collection_summary()
	var score_e: float = AksaraLearningManager.get_exploration_score()
	summary_label.text = "Lontar Majethi: %d/%d  |  Prasasti/Mural: %d  |  Skor Eksplorasi (E): %.0f%%" % [
		int(total_sum["lontar_found"]),
		int(total_sum["lontar_total"]),
		int(total_sum["clues_found"]),
		score_e
	]

	_populate_level_cards()
	_populate_hanacaraka_table()


func _populate_level_cards() -> void:
	for child: Node in level1_items_hbox.get_children():
		child.queue_free()

	var l1_lontars: PackedStringArray = ["Ha", "Na", "Ca"]
	for aksara_name: String in l1_lontars:
		var has_it: bool = GameManager.collected_lontar.has(aksara_name)
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(72, 62)
		btn.text = aksara_name if has_it else "?"
		btn.icon = GameManager.get_aksara_texture(aksara_name, has_it)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.expand_icon = true
		btn.disabled = not has_it
		btn.tooltip_text = "Putar pelafalan Lontar '%s'" % aksara_name if has_it else "Lontar '%s' belum ditemukan" % aksara_name
		if has_it:
			btn.pressed.connect(func() -> void: AudioManager.play_aksara_voice(aksara_name))
		level1_items_hbox.add_child(btn)

	var l1_done: bool = bool(DialogueManager.get_flag("level1_prasasti_done", false))
	level1_status_label.text = "Lontar: %d/3  |  Segel Prasasti (Ra–Ka): %s" % [
		mini(3, GameManager.collected_lontar.size()),
		"Terbuka ✓" if l1_done else "Terkunci"
	]

	var l2_sum: Dictionary = GameManager.get_level_collection_summary(2)
	var l2_villager: bool = bool(DialogueManager.get_flag("level2_villager_rescued", false))
	var l2_bridge: bool = bool(DialogueManager.get_flag("level2_bridge_unlocked", false))
	level2_status_label.text = "Mural Kuno: %d/2\nSandi Warga (Da–La): %s\nSandi Jembatan (Pa–Nya): %s" % [
		int(l2_sum["clues_found"]),
		"Selesai ✓" if l2_villager else "Belum",
		"Terbuka ✓" if l2_bridge else "Belum"
	]

	var l3_sum: Dictionary = GameManager.get_level_collection_summary(3)
	var l3_boss: bool = bool(DialogueManager.get_flag("level3_boss_defeated", false)) or GameManager.all_20_aksara_unlocked
	level3_status_label.text = "Prasasti Istana: %d/1\nJurus Udheng (Ma–Nga): %s\n20 Aksara: %s" % [
		int(l3_sum["clues_found"]),
		"Selesai ✓" if l3_boss else "Belum",
		"Terbuka Penuh ★" if GameManager.all_20_aksara_unlocked else "Dalam Petualangan"
	]


func _populate_hanacaraka_table() -> void:
	for child: Node in hanacaraka_rows_vbox.get_children():
		child.queue_free()

	var rows: Array[Dictionary] = AksaraLearningManager.get_all_rows_info()
	for row_entry: Dictionary in rows:
		var row_num: int = int(row_entry["row"])
		var letters: Array = row_entry["letters"] as Array
		var meaning: String = str(row_entry["meaning"])
		var legend_note: String = str(row_entry["legend_note"])

		var mastered_in_row: int = 0
		var unlocked_in_row: int = 0
		for lv: Variant in letters:
			var rec: Dictionary = AksaraLearningManager.get_record(str(lv))
			var st: String = str(rec.get("mastery_status", AksaraLearningManager.STATUS_LOCKED))
			if st != AksaraLearningManager.STATUS_LOCKED:
				unlocked_in_row += 1
			if st == AksaraLearningManager.STATUS_MASTERED:
				mastered_in_row += 1

		var row_panel: PanelContainer = PanelContainer.new()
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.12, 0.08, 0.94)
		sb.border_width_left = 3
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_color = Color(0.32, 0.86, 0.5, 1.0) if mastered_in_row == 5 else Color(0.86, 0.7, 0.34, 0.9)
		sb.corner_radius_top_left = 6
		sb.corner_radius_top_right = 6
		sb.corner_radius_bottom_right = 6
		sb.corner_radius_bottom_left = 6
		sb.content_margin_left = 12.0
		sb.content_margin_right = 12.0
		sb.content_margin_top = 6.0
		sb.content_margin_bottom = 6.0
		row_panel.add_theme_stylebox_override("panel", sb)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)

		var col_baris: Label = Label.new()
		col_baris.custom_minimum_size = Vector2(215, 0)
		col_baris.text = "Baris %d: %s" % [row_num, " – ".join(letters)]
		col_baris.add_theme_font_size_override("font_size", 15)
		col_baris.add_theme_color_override("font_color", Color(1.0, 0.92, 0.58, 1.0))
		col_baris.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

		var col_meaning: Label = Label.new()
		col_meaning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_meaning.text = "\"%s\" — %s" % [meaning, legend_note]
		col_meaning.add_theme_font_size_override("font_size", 14)
		col_meaning.add_theme_color_override("font_color", Color(0.94, 0.95, 0.88, 1.0))
		col_meaning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col_meaning.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

		var col_prog: Label = Label.new()
		col_prog.custom_minimum_size = Vector2(138, 0)
		col_prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		col_prog.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		col_prog.text = "Dikuasai: %d/5\n(Terbuka: %d/5)" % [mastered_in_row, unlocked_in_row]
		col_prog.add_theme_font_size_override("font_size", 12)
		col_prog.add_theme_color_override("font_color", Color(0.54, 0.96, 0.66, 1.0) if mastered_in_row == 5 else Color(0.76, 0.88, 0.94, 1.0))

		hbox.add_child(col_baris)
		hbox.add_child(col_meaning)
		hbox.add_child(col_prog)
		row_panel.add_child(hbox)
		hanacaraka_rows_vbox.add_child(row_panel)


func _is_blocked_by_other_modal() -> bool:
	if GameManager.state == GameManager.GameState.GAMEOVER or GameManager.state == GameManager.GameState.CUTSCENE:
		return true
	var scene_root: Node = get_tree().current_scene if get_tree() != null else null
	if scene_root == null:
		return false
	return _has_visible_blocking_node(scene_root)


func _has_visible_blocking_node(node: Node) -> bool:
	if node == self:
		return false
	if node is Control:
		var ctrl: Control = node as Control
		if BLOCKING_MODAL_NAMES.has(ctrl.name) and ctrl.visible:
			return true
		if ctrl.name == "RootControl" and ctrl.get_parent() != null:
			var p_name: String = ctrl.get_parent().name
			if (p_name == "GameOverPanel" or p_name == "PauseMenu" or p_name == "EncyclopediaPanel") and ctrl.visible:
				return true
	for child: Node in node.get_children():
		if _has_visible_blocking_node(child):
			return true
	return false
