extends CanvasLayer

signal panel_opened()
signal panel_closed()

const BLOCKING_MODAL_NAMES: PackedStringArray = [
	"AksaraPanel",
	"DialoguePanel",
	"SettingsPanel",
	"CreditsPanel",
	"InstructionsOverlay",
	"LevelCompletePanel",
	"BossIntroPanel",
	"InfoOverlay"
]

const STATUS_COLORS: Dictionary = {
	"Terkunci": Color(0.46, 0.49, 0.54, 1.0),
	"Dikenal": Color(0.24, 0.56, 0.94, 1.0),
	"Dilatih": Color(0.95, 0.78, 0.22, 1.0),
	"Dikuasai": Color(0.28, 0.84, 0.48, 1.0)
}

@export var allow_shortcut_toggle: bool = true
@export var pause_tree_when_open: bool = true

@onready var root_control: Control = $RootControl
@onready var summary_label: Label = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HeaderRow/TitleVBox/SummaryLabel
@onready var tab_aksara_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HeaderRow/TabButtons/TabAksaraButton
@onready var tab_notes_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HeaderRow/TabButtons/TabNotesButton
@onready var hanacaraka_song_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HeaderRow/TabButtons/HanacarakaSongButton
@onready var close_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HeaderRow/CloseButton

@onready var aksara_view: VBoxContainer = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/AksaraView
@onready var aksara_grid: GridContainer = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/AksaraView/AksaraGrid
@onready var detail_glyph: TextureRect = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/AksaraView/DetailPanel/HBox/DetailGlyphFrame/DetailGlyph
@onready var detail_title_label: Label = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/AksaraView/DetailPanel/HBox/DetailVBox/DetailTitleLabel
@onready var detail_pronunciation_label: Label = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/AksaraView/DetailPanel/HBox/DetailVBox/DetailPronunciationLabel
@onready var detail_stats_label: Label = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/AksaraView/DetailPanel/HBox/DetailVBox/DetailStatsLabel
@onready var play_audio_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/AksaraView/DetailPanel/HBox/PlayAudioButton

@onready var notes_view: ScrollContainer = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/NotesView

var _did_pause_tree: bool = false
var _selected_aksara: String = ""
var _active_tab: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_control.visible = false

	tab_aksara_button.pressed.connect(_on_tab_aksara_pressed)
	tab_notes_button.pressed.connect(_on_tab_notes_pressed)
	hanacaraka_song_button.pressed.connect(_on_hanacaraka_song_pressed)
	close_button.pressed.connect(close_panel)
	play_audio_button.pressed.connect(_on_play_audio_pressed)

	if AudioManager != null:
		if not AudioManager.aksara_voice_started.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_started.connect(_on_voice_state_changed)
		if not AudioManager.aksara_voice_finished.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_finished.connect(_on_voice_state_changed)
	_refresh_hanacaraka_song_button()

	if AksaraLearningManager != null:
		if not AksaraLearningManager.aksara_progress_changed.is_connected(_on_aksara_progress_changed):
			AksaraLearningManager.aksara_progress_changed.connect(_on_aksara_progress_changed)
		if not AksaraLearningManager.all_progress_reset.is_connected(_on_all_progress_reset):
			AksaraLearningManager.all_progress_reset.connect(_on_all_progress_reset)


func _exit_tree() -> void:
	if AudioManager != null:
		if AudioManager.aksara_voice_started.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_started.disconnect(_on_voice_state_changed)
		if AudioManager.aksara_voice_finished.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_finished.disconnect(_on_voice_state_changed)
	if AksaraLearningManager != null:
		if AksaraLearningManager.aksara_progress_changed.is_connected(_on_aksara_progress_changed):
			AksaraLearningManager.aksara_progress_changed.disconnect(_on_aksara_progress_changed)
		if AksaraLearningManager.all_progress_reset.is_connected(_on_all_progress_reset):
			AksaraLearningManager.all_progress_reset.disconnect(_on_all_progress_reset)
	if _did_pause_tree and get_tree() != null:
		get_tree().paused = false
		_did_pause_tree = false


func _unhandled_input(event: InputEvent) -> void:
	if root_control.visible:
		if event.is_action_pressed("open_aksara") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			close_panel()
		return

	if not allow_shortcut_toggle:
		return

	if event.is_action_pressed("open_aksara"):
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


func open_panel(show_notes_tab: bool = false) -> void:
	if root_control.visible:
		_set_tab(1 if show_notes_tab else 0)
		return

	_refresh_grid()
	_set_tab(1 if show_notes_tab else 0)
	_show_initial_detail()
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


func _set_tab(tab_idx: int) -> void:
	_active_tab = tab_idx
	aksara_view.visible = (tab_idx == 0)
	notes_view.visible = (tab_idx == 1)

	tab_aksara_button.modulate = Color(1.16, 1.1, 0.88, 1.0) if tab_idx == 0 else Color(0.8, 0.78, 0.75, 1.0)
	tab_notes_button.modulate = Color(1.16, 1.1, 0.88, 1.0) if tab_idx == 1 else Color(0.8, 0.78, 0.75, 1.0)


func _on_tab_aksara_pressed() -> void:
	_set_tab(0)


func _on_tab_notes_pressed() -> void:
	_set_tab(1)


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
		hanacaraka_song_button.text = "▶ Lagu Hanacaraka"


func _on_aksara_progress_changed(_aksara_name: String, _record: Dictionary) -> void:
	if root_control.visible:
		_refresh_grid()
		if not _selected_aksara.is_empty():
			_display_detail(_selected_aksara, false)


func _on_all_progress_reset() -> void:
	if root_control.visible:
		_refresh_grid()
		_show_initial_detail()


func _refresh_grid() -> void:
	for child: Node in aksara_grid.get_children():
		child.queue_free()

	var counts: Dictionary = AksaraLearningManager.get_mastery_counts()
	summary_label.text = "Dikuasai: %d/20  |  Dilatih: %d  |  Dikenal: %d  |  Terkunci: %d" % [
		int(counts[AksaraLearningManager.STATUS_MASTERED]),
		int(counts[AksaraLearningManager.STATUS_PRACTICED]),
		int(counts[AksaraLearningManager.STATUS_RECOGNIZED]),
		int(counts[AksaraLearningManager.STATUS_LOCKED])
	]

	var all_info: Array[Dictionary] = AksaraLearningManager.get_all_aksara_info()
	for entry: Dictionary in all_info:
		var aksara_name: String = str(entry["name"])
		var rec: Dictionary = AksaraLearningManager.get_record(aksara_name)
		var status: String = str(rec.get("mastery_status", AksaraLearningManager.STATUS_LOCKED))
		var is_unlocked: bool = (status != AksaraLearningManager.STATUS_LOCKED)
		var badge_col: Color = STATUS_COLORS.get(status, Color(0.5, 0.5, 0.5, 1.0)) as Color

		var card_btn: Button = Button.new()
		card_btn.custom_minimum_size = Vector2(174, 72)
		card_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card_btn.focus_mode = Control.FOCUS_ALL

		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.2, 0.15, 0.1, 0.96) if is_unlocked else Color(0.13, 0.12, 0.12, 0.88)
		sb.border_width_left = 2
		sb.border_width_top = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 2
		sb.border_color = badge_col
		sb.corner_radius_top_left = 8
		sb.corner_radius_top_right = 8
		sb.corner_radius_bottom_right = 8
		sb.corner_radius_bottom_left = 8
		sb.content_margin_left = 8.0
		sb.content_margin_right = 8.0
		sb.content_margin_top = 4.0
		sb.content_margin_bottom = 4.0

		var sb_hover: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
		sb_hover.bg_color = Color(0.3, 0.22, 0.14, 1.0) if is_unlocked else Color(0.18, 0.17, 0.17, 0.92)
		card_btn.add_theme_stylebox_override("normal", sb)
		card_btn.add_theme_stylebox_override("hover", sb_hover)
		card_btn.add_theme_stylebox_override("pressed", sb_hover)
		card_btn.add_theme_stylebox_override("focus", sb_hover)
		card_btn.pressed.connect(_on_aksara_card_pressed.bind(aksara_name))

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		hbox.offset_left = 8.0
		hbox.offset_right = -8.0
		hbox.offset_top = 4.0
		hbox.offset_bottom = -4.0
		hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
		hbox.add_theme_constant_override("separation", 8)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var glyph: TextureRect = TextureRect.new()
		glyph.custom_minimum_size = Vector2(44, 44)
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.texture = GameManager.get_aksara_texture(aksara_name, is_unlocked)
		glyph.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_unlocked else Color(0.55, 0.55, 0.58, 0.65)
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var text_vbox: VBoxContainer = VBoxContainer.new()
		text_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		text_vbox.add_theme_constant_override("separation", 3)
		text_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var name_lbl: Label = Label.new()
		name_lbl.text = aksara_name
		name_lbl.add_theme_font_size_override("font_size", 17)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72, 1.0) if is_unlocked else Color(0.62, 0.64, 0.66, 0.9))
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var badge_panel: PanelContainer = PanelContainer.new()
		badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge_sb: StyleBoxFlat = StyleBoxFlat.new()
		badge_sb.bg_color = Color(badge_col.r, badge_col.g, badge_col.b, 0.24)
		badge_sb.border_width_left = 1
		badge_sb.border_width_top = 1
		badge_sb.border_width_right = 1
		badge_sb.border_width_bottom = 1
		badge_sb.border_color = badge_col
		badge_sb.corner_radius_top_left = 5
		badge_sb.corner_radius_top_right = 5
		badge_sb.corner_radius_bottom_right = 5
		badge_sb.corner_radius_bottom_left = 5
		badge_sb.content_margin_left = 6.0
		badge_sb.content_margin_right = 6.0
		badge_sb.content_margin_top = 1.0
		badge_sb.content_margin_bottom = 1.0
		badge_panel.add_theme_stylebox_override("panel", badge_sb)

		var status_lbl: Label = Label.new()
		status_lbl.text = status
		status_lbl.add_theme_font_size_override("font_size", 12)
		status_lbl.add_theme_color_override("font_color", Color(
			clampf(badge_col.r + 0.2, 0.0, 1.0),
			clampf(badge_col.g + 0.2, 0.0, 1.0),
			clampf(badge_col.b + 0.2, 0.0, 1.0),
			1.0
		))
		status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

		badge_panel.add_child(status_lbl)
		text_vbox.add_child(name_lbl)
		text_vbox.add_child(badge_panel)
		hbox.add_child(glyph)
		hbox.add_child(text_vbox)
		card_btn.add_child(hbox)
		aksara_grid.add_child(card_btn)


func _show_initial_detail() -> void:
	for aksara_name: String in AksaraLearningManager.get_aksara_names():
		var rec: Dictionary = AksaraLearningManager.get_record(aksara_name)
		if str(rec.get("mastery_status", AksaraLearningManager.STATUS_LOCKED)) != AksaraLearningManager.STATUS_LOCKED:
			_display_detail(aksara_name, false)
			return
	_display_detail("Ha", false)


func _on_aksara_card_pressed(aksara_name: String) -> void:
	_display_detail(aksara_name, true)


func _display_detail(aksara_name: String, play_voice_if_unlocked: bool) -> void:
	_selected_aksara = aksara_name
	var info: Dictionary = AksaraLearningManager.get_aksara_info(aksara_name)
	var rec: Dictionary = AksaraLearningManager.get_record(aksara_name)
	var status: String = str(rec.get("mastery_status", AksaraLearningManager.STATUS_LOCKED))
	var is_unlocked: bool = (status != AksaraLearningManager.STATUS_LOCKED)

	detail_glyph.texture = GameManager.get_aksara_texture(aksara_name, is_unlocked)
	detail_glyph.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_unlocked else Color(0.55, 0.55, 0.58, 0.65)

	if is_unlocked:
		detail_title_label.text = "Aksara %s  —  Baris %d (\"%s\")  [%s]" % [
			aksara_name,
			int(info.get("row", 1)),
			str(info.get("row_meaning", "")),
			status
		]
		detail_pronunciation_label.text = "Pelafalan: %s  |  %s" % [
			str(info.get("pronunciation_note", "")),
			str(info.get("description", ""))
		]
		detail_stats_label.text = "Statistik: Benar %d  |  Salah %d  |  Benar Tanpa Petunjuk: %d  |  Pernah Pakai Petunjuk: %s" % [
			int(rec.get("correct_count", 0)),
			int(rec.get("wrong_count", 0)),
			int(rec.get("correct_count_no_hint", 0)),
			"Ya" if bool(rec.get("hint_used", false)) else "Tidak"
		]
		play_audio_button.disabled = false
		if play_voice_if_unlocked:
			AudioManager.play_aksara_voice(aksara_name)
	else:
		detail_title_label.text = "Aksara %s  —  [Terkunci]" % aksara_name
		detail_pronunciation_label.text = "Aksara ini masih terkunci. Temukan Lontar, baca Prasasti/Mural, atau selesaikan tantangan aksara di petualangan untuk membukanya!"
		detail_stats_label.text = "Baris %d — Makna Legenda: \"%s\"" % [
			int(info.get("row", 1)),
			str(info.get("row_meaning", ""))
		]
		play_audio_button.disabled = true


func _on_play_audio_pressed() -> void:
	if _selected_aksara.is_empty():
		return
	var rec: Dictionary = AksaraLearningManager.get_record(_selected_aksara)
	if str(rec.get("mastery_status", AksaraLearningManager.STATUS_LOCKED)) != AksaraLearningManager.STATUS_LOCKED:
		AudioManager.play_aksara_voice(_selected_aksara)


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
			if (p_name == "GameOverPanel" or p_name == "PauseMenu" or p_name == "InventoryPanel" or p_name == "CreditsPanel") and ctrl.visible:
				return true
	for child: Node in node.get_children():
		if _has_visible_blocking_node(child):
			return true
	return false
