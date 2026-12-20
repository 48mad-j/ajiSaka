extends Control

enum PanelMode {
	RECOGNITION,
	MATCHING,
	APPLICATION
}

signal puzzle_answer_locked()
signal puzzle_solved(earned_score: int, mistakes: int)
signal puzzle_wrong(remaining_hp: int)
signal recognition_completed(aksara_name: String)
signal panel_closed()

const TEX_SLOT_EMPTY: Texture2D = preload("res://assets/sprites/aksara/tile_stone_blank.png")

@export var instruction_text: String = "Susun baris pertama Aksara Jawa: Ha - Na - Ca - Ra - Ka"
@export var target_sequence: Array[String] = ["Ha", "Na", "Ca", "Ra", "Ka"]
@export var base_score: int = 100
@export var max_accuracy_bonus: int = 50
@export var penalty_per_mistake: int = 15
@export var auto_add_score: bool = true
@export var hide_on_solve: bool = true
@export var allow_close: bool = true
@export var solve_delay_seconds: float = 1.0
@export var aksara_audio_map: Dictionary = {}

var current_mode: PanelMode = PanelMode.APPLICATION
var current_pool_options: Array[String] = []
var selected_sequence: Array[String] = []
var mistake_count: int = 0
var is_solved: bool = false
var is_locked: bool = false
var hint_level: int = 0
var hint_used: bool = false

var _reset_token: int = 0
var _embedded_boss_mode: bool = false
var _recognition_aksara_name: String = ""
var _recognition_audio_played: bool = false

@onready var backdrop: ColorRect = $Backdrop
@onready var main_panel: PanelContainer = $CenterContainer/PanelContainer
@onready var content_vbox: VBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer
@onready var header_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HeaderLabel

@onready var recognition_view: VBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/RecognitionView
@onready var recog_glyph_rect: TextureRect = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/RecognitionView/RecognitionCard/HBox/GlyphFrame/GlyphRect
@onready var recog_name_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/RecognitionView/RecognitionCard/HBox/InfoVBox/NameLabel
@onready var recog_row_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/RecognitionView/RecognitionCard/HBox/InfoVBox/RowLabel
@onready var recog_pronunciation_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/RecognitionView/RecognitionCard/HBox/InfoVBox/PronunciationLabel
@onready var recog_description_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/RecognitionView/RecognitionCard/HBox/InfoVBox/DescriptionLabel
@onready var recog_status_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/RecognitionView/RecognitionCard/HBox/InfoVBox/StatusLabel
@onready var recog_play_voice_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/RecognitionView/RecognitionActions/PlayVoiceButton
@onready var recog_continue_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/RecognitionView/RecognitionActions/ContinueButton

@onready var instruction_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/InstructionLabel
@onready var hint_banner: PanelContainer = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HintBanner
@onready var hint_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HintBanner/HintLabel
@onready var replay_audio_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ReplayAudioButton
@onready var slot_title: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/SlotTitle
@onready var slot_container: HBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/SlotContainer
@onready var tile_title: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TileTitle
@onready var tile_container: HBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TileContainer
@onready var feedback_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/FeedbackLabel
@onready var action_container: HBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ActionContainer
@onready var hint_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ActionContainer/HintButton
@onready var reset_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ActionContainer/ResetButton
@onready var close_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ActionContainer/CloseButton
@onready var audio_player: AudioStreamPlayer = $AudioStreamPlayer

var _slot_panels: Array[PanelContainer] = []
var _slot_icons: Array[TextureRect] = []
var _slot_labels: Array[Label] = []
var _tile_buttons: Array[Button] = []


func _ready() -> void:
	if audio_player != null:
		audio_player.bus = &"Voice"
	_collect_ui_references()
	instruction_label.text = instruction_text
	current_pool_options = target_sequence.duplicate()

	recog_play_voice_button.pressed.connect(_on_recognition_play_voice_pressed)
	recog_continue_button.pressed.connect(_on_recognition_continue_pressed)
	replay_audio_button.pressed.connect(_on_replay_target_audio_pressed)
	hint_button.pressed.connect(_on_hint_button_pressed)
	reset_button.pressed.connect(_on_reset_pressed)
	close_button.pressed.connect(_on_close_pressed)
	close_button.visible = allow_close

	for btn: Button in _tile_buttons:
		btn.pressed.connect(_on_tile_pressed.bind(btn))

	_configure_slots(target_sequence.size())
	_randomize_tiles(current_pool_options)
	_clear_selection(true)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if current_mode == PanelMode.RECOGNITION:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_on_recognition_continue_pressed()
		return
	if allow_close and not is_solved and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		close_panel()
		get_viewport().set_input_as_handled()


func configure_boss_dock_mode() -> void:
	_embedded_boss_mode = true
	auto_add_score = false
	hide_on_solve = false
	allow_close = false
	solve_delay_seconds = 0.45

	backdrop.visible = false
	header_label.visible = false
	recognition_view.visible = false
	slot_title.visible = false
	tile_title.visible = false
	close_button.visible = false

	main_panel.custom_minimum_size = Vector2(960, 306)
	var base_sb: StyleBox = main_panel.get_theme_stylebox("panel")
	if base_sb != null:
		var compact_sb: StyleBox = base_sb.duplicate()
		compact_sb.content_margin_left = 20.0
		compact_sb.content_margin_right = 20.0
		compact_sb.content_margin_top = 10.0
		compact_sb.content_margin_bottom = 10.0
		main_panel.add_theme_stylebox_override("panel", compact_sb)

	content_vbox.add_theme_constant_override("separation", 6)
	instruction_label.add_theme_font_size_override("font_size", 16)
	hint_label.add_theme_font_size_override("font_size", 13)
	feedback_label.custom_minimum_size = Vector2(0, 32)
	feedback_label.add_theme_font_size_override("font_size", 14)
	hint_button.custom_minimum_size = Vector2(150, 32)
	hint_button.add_theme_font_size_override("font_size", 14)
	reset_button.custom_minimum_size = Vector2(126, 32)
	reset_button.add_theme_font_size_override("font_size", 14)

	for panel: PanelContainer in _slot_panels:
		panel.custom_minimum_size = Vector2(92, 56)
	for icon_rect: TextureRect in _slot_icons:
		icon_rect.custom_minimum_size = Vector2(34, 34)
	for lbl: Label in _slot_labels:
		lbl.add_theme_font_size_override("font_size", 13)
	for btn: Button in _tile_buttons:
		btn.custom_minimum_size = Vector2(98, 64)
		btn.add_theme_font_size_override("font_size", 14)


# --- Mode 1: RECOGNITION (Tahap 1 — Pengenalan Aksara) ---

func open_recognition(aksara_id_or_name: String, title_header: String = "Tahap 1 — Pengenalan Aksara Jawa") -> void:
	var info: Dictionary = AksaraLearningManager.get_aksara_info(aksara_id_or_name)
	var aksara_name: String = str(info.get("name", aksara_id_or_name))
	if aksara_name.is_empty():
		return

	current_mode = PanelMode.RECOGNITION
	_recognition_aksara_name = aksara_name
	_recognition_audio_played = false
	is_solved = false
	is_locked = false

	_set_view_mode(PanelMode.RECOGNITION)
	header_label.text = title_header

	recog_glyph_rect.texture = GameManager.get_aksara_texture(aksara_name, true)
	recog_name_label.text = "Aksara %s" % aksara_name

	var row_num: int = int(info.get("row", 1))
	var row_meaning: String = str(info.get("row_meaning", ""))
	var row_meta: Dictionary = AksaraLearningManager.get_row_info(row_num)
	var row_letters: Array = row_meta.get("letters", []) as Array
	var row_joined: String = " – ".join(row_letters)
	recog_row_label.text = "Baris %d (%s) — Makna: \"%s\"" % [row_num, row_joined, row_meaning]
	recog_pronunciation_label.text = "Pelafalan: %s" % str(info.get("pronunciation_note", "-"))
	recog_description_label.text = str(info.get("description", ""))

	_refresh_recognition_status_label()
	visible = true
	call_deferred("_auto_play_recognition_voice", aksara_name)
	recog_play_voice_button.grab_focus()


func _auto_play_recognition_voice(aksara_name: String) -> void:
	if not visible or current_mode != PanelMode.RECOGNITION or aksara_name != _recognition_aksara_name:
		return
	_recognition_audio_played = true
	_play_aksara_audio(aksara_name)
	AksaraLearningManager.mark_recognized(aksara_name, true)
	_refresh_recognition_status_label()


func _refresh_recognition_status_label() -> void:
	var rec: Dictionary = AksaraLearningManager.get_record(_recognition_aksara_name)
	var status: String = str(rec.get("mastery_status", AksaraLearningManager.STATUS_LOCKED))
	if status == AksaraLearningManager.STATUS_LOCKED:
		recog_status_label.text = "Status: Terkunci — Tekan 'Putar Pelafalan' untuk mendengarkan bunyi & membuka status Dikenal!"
		recog_status_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.44, 1.0))
	elif status == AksaraLearningManager.STATUS_RECOGNIZED:
		recog_status_label.text = "Status: Dikenal ✓ (Audio pelafalan telah diputar & tercatat di Ensiklopedia Aksara!)"
		recog_status_label.add_theme_color_override("font_color", Color(0.46, 0.84, 1.0, 1.0))
	elif status == AksaraLearningManager.STATUS_PRACTICED:
		recog_status_label.text = "Status: Dilatih ✓ (Aksara sudah pernah dilatih pada puzzle!)"
		recog_status_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36, 1.0))
	else:
		recog_status_label.text = "Status: Dikuasai ★ (Aksara ini sudah kamu kuasai tanpa petunjuk!)"
		recog_status_label.add_theme_color_override("font_color", Color(0.45, 0.96, 0.56, 1.0))


func _on_recognition_play_voice_pressed() -> void:
	if _recognition_aksara_name.is_empty():
		return
	_recognition_audio_played = true
	_play_aksara_audio(_recognition_aksara_name)
	AksaraLearningManager.mark_recognized(_recognition_aksara_name, true)
	_refresh_recognition_status_label()
	recog_continue_button.grab_focus()


func _on_recognition_continue_pressed() -> void:
	if not _recognition_audio_played and not _recognition_aksara_name.is_empty():
		_play_aksara_audio(_recognition_aksara_name)
		AksaraLearningManager.mark_recognized(_recognition_aksara_name, true)
		_recognition_audio_played = true
	var finished_name: String = _recognition_aksara_name
	visible = false
	recognition_completed.emit(finished_name)
	panel_closed.emit()


# --- Mode 2 & 3: MATCHING & APPLICATION ---

func open_panel() -> void:
	open_puzzle(instruction_text, target_sequence, target_sequence, PanelMode.APPLICATION)


func open_matching_audio_puzzle(title: String, target_aksara: String, pool_options: Array[String]) -> void:
	var seq: Array[String] = [target_aksara]
	open_puzzle(title, seq, pool_options, PanelMode.MATCHING)
	_play_aksara_audio(target_aksara)


func open_puzzle(
	title: String,
	p_target_sequence: Array[String],
	pool_options: Array[String],
	mode: PanelMode = PanelMode.APPLICATION
) -> void:
	current_mode = mode if mode != PanelMode.RECOGNITION else PanelMode.APPLICATION
	instruction_text = title
	target_sequence = p_target_sequence.duplicate()
	if pool_options.is_empty():
		current_pool_options = target_sequence.duplicate()
	else:
		current_pool_options = pool_options.duplicate()

	is_solved = false
	is_locked = false
	mistake_count = 0
	hint_level = 0
	hint_used = false

	_set_view_mode(current_mode)
	if not _embedded_boss_mode:
		header_label.text = "Tahap 2 — Pencocokan Audio & Aksara" if current_mode == PanelMode.MATCHING else "Segel Prasasti Aksara Jawa"
	instruction_label.text = instruction_text
	hint_banner.visible = false
	hint_button.disabled = false
	_update_hint_button_text()
	reset_button.disabled = false
	close_button.visible = allow_close and not _embedded_boss_mode
	close_button.disabled = false

	_configure_slots(target_sequence.size())
	_randomize_tiles(current_pool_options)
	_clear_selection(true)
	visible = true

	for btn: Button in _tile_buttons:
		if btn.visible:
			btn.grab_focus()
			break


func _set_view_mode(mode: PanelMode) -> void:
	var is_recog: bool = (mode == PanelMode.RECOGNITION)
	recognition_view.visible = is_recog
	header_label.visible = is_recog or not _embedded_boss_mode

	instruction_label.visible = not is_recog
	hint_banner.visible = (not is_recog) and hint_level > 0
	replay_audio_button.visible = (mode == PanelMode.MATCHING)
	slot_title.visible = (not is_recog) and (not _embedded_boss_mode)
	slot_container.visible = not is_recog
	tile_title.visible = (not is_recog) and (not _embedded_boss_mode)
	tile_container.visible = not is_recog
	feedback_label.visible = not is_recog
	action_container.visible = not is_recog


func set_input_locked(locked: bool) -> void:
	if locked:
		_reset_token += 1
	is_locked = locked
	hint_button.disabled = locked or is_solved or hint_level >= 3
	reset_button.disabled = locked
	for btn: Button in _tile_buttons:
		if btn.visible:
			var tile_name: String = _get_tile_aksara_name(btn)
			btn.disabled = locked or selected_sequence.has(tile_name)


func show_external_feedback(message: String, color: Color) -> void:
	feedback_label.text = message
	feedback_label.add_theme_color_override("font_color", color)


func reset_current_attempt(keep_feedback: bool = true) -> void:
	_clear_selection(not keep_feedback)


func close_panel() -> void:
	_reset_token += 1
	is_locked = false
	visible = false
	panel_closed.emit()


func _collect_ui_references() -> void:
	_slot_panels.clear()
	_slot_icons.clear()
	_slot_labels.clear()
	for child: Node in slot_container.get_children():
		if child is PanelContainer:
			var panel: PanelContainer = child as PanelContainer
			var icon_rect: TextureRect = panel.get_node_or_null("VBox/SlotIcon") as TextureRect
			var lbl: Label = panel.get_node_or_null("VBox/SlotLabel") as Label
			if icon_rect != null and lbl != null:
				_slot_panels.append(panel)
				_slot_icons.append(icon_rect)
				_slot_labels.append(lbl)

	_tile_buttons.clear()
	for child: Node in tile_container.get_children():
		if child is Button:
			_tile_buttons.append(child as Button)


func _configure_slots(required_count: int) -> void:
	while _slot_panels.size() < required_count and _slot_panels.size() > 0:
		var duplicated: PanelContainer = _slot_panels[0].duplicate() as PanelContainer
		slot_container.add_child(duplicated)
		var icon_rect: TextureRect = duplicated.get_node_or_null("VBox/SlotIcon") as TextureRect
		var lbl: Label = duplicated.get_node_or_null("VBox/SlotLabel") as Label
		if icon_rect != null and lbl != null:
			_slot_panels.append(duplicated)
			_slot_icons.append(icon_rect)
			_slot_labels.append(lbl)

	for i: int in range(_slot_panels.size()):
		_slot_panels[i].visible = i < required_count


func _randomize_tiles(options: Array[String]) -> void:
	while _tile_buttons.size() < options.size() and _tile_buttons.size() > 0:
		var duplicated: Button = _tile_buttons[0].duplicate() as Button
		tile_container.add_child(duplicated)
		duplicated.pressed.connect(_on_tile_pressed.bind(duplicated))
		_tile_buttons.append(duplicated)

	var shuffled: Array[String] = options.duplicate()
	shuffled.shuffle()
	if shuffled == target_sequence and shuffled.size() > 1:
		var first: String = shuffled[0]
		shuffled[0] = shuffled[shuffled.size() - 1]
		shuffled[shuffled.size() - 1] = first

	for i: int in range(_tile_buttons.size()):
		var btn: Button = _tile_buttons[i]
		if i < shuffled.size():
			var aksara_name: String = shuffled[i]
			btn.set_meta("aksara_name", aksara_name)
			btn.icon = GameManager.get_aksara_texture(aksara_name, false)
			btn.visible = true
			btn.disabled = false
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
			btn.text = aksara_name if hint_level >= 3 else ""
		else:
			btn.visible = false


func _get_tile_aksara_name(btn: Button) -> String:
	if btn.has_meta("aksara_name"):
		return str(btn.get_meta("aksara_name"))
	return btn.text


func _refresh_tile_hint_visuals() -> void:
	var next_target: String = _get_next_target_aksara()
	for btn: Button in _tile_buttons:
		if not btn.visible:
			continue
		var tile_name: String = _get_tile_aksara_name(btn)
		var is_used: bool = selected_sequence.has(tile_name)
		if hint_level >= 3:
			btn.text = tile_name
			if not is_used and tile_name == next_target:
				btn.modulate = Color(1.24, 1.18, 0.72, 1.0)
			else:
				btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			btn.text = ""
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _get_next_target_aksara() -> String:
	var next_idx: int = selected_sequence.size()
	if next_idx >= 0 and next_idx < target_sequence.size():
		return target_sequence[next_idx]
	if not target_sequence.is_empty():
		return target_sequence[0]
	return ""


func _clear_selection(clear_feedback: bool) -> void:
	_reset_token += 1
	is_locked = false
	selected_sequence.clear()
	for i: int in range(_slot_labels.size()):
		_slot_labels[i].text = "_"
		_slot_icons[i].texture = TEX_SLOT_EMPTY
	for btn: Button in _tile_buttons:
		if btn.visible:
			btn.disabled = false
			var tile_name: String = _get_tile_aksara_name(btn)
			btn.icon = GameManager.get_aksara_texture(tile_name, false)
	reset_button.disabled = false
	hint_button.disabled = is_solved or hint_level >= 3
	_refresh_tile_hint_visuals()
	if clear_feedback:
		if current_mode == PanelMode.MATCHING:
			feedback_label.text = "Dengarkan audio pelafalan lalu pilih 1 ubin aksara yang tepat."
		else:
			feedback_label.text = "Klik %d ubin aksara secara berurutan dari kiri ke kanan (salah tidak mengurangi HP)." % target_sequence.size()
		feedback_label.add_theme_color_override("font_color", Color(0.86, 0.9, 0.84, 1.0))


# --- 3-Tier Graduated Hint System ---

func trigger_next_hint() -> int:
	if is_solved or current_mode == PanelMode.RECOGNITION:
		return hint_level
	var next_tier: int = mini(3, hint_level + 1)
	_apply_hint_tier(next_tier)
	return hint_level


func _apply_hint_tier(tier: int) -> void:
	var clamped: int = clampi(tier, 1, 3)
	if clamped > hint_level:
		hint_level = clamped

	var row_info: Dictionary = AksaraLearningManager.get_row_for_sequence(target_sequence)
	var row_num: int = int(row_info.get("row", 1))
	var row_meaning: String = str(row_info.get("meaning", ""))
	var row_letters_raw: Array = row_info.get("letters", []) as Array
	var row_text: String = " – ".join(row_letters_raw) if not row_letters_raw.is_empty() else " – ".join(target_sequence)

	hint_banner.visible = true
	if hint_level == 1:
		hint_label.text = "Petunjuk Tingkat 1 — Kelompok Baris %d: %s (Makna: \"%s\")" % [row_num, row_text, row_meaning]
		hint_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 1.0))
	elif hint_level == 2:
		var next_aksara: String = _get_next_target_aksara()
		_play_aksara_audio(next_aksara)
		hint_label.text = "Petunjuk Tingkat 2 — Baris %d (%s). Dengarkan audio aksara target ke-%d yang baru diputar!" % [
			row_num,
			row_text,
			mini(target_sequence.size(), selected_sequence.size() + 1)
		]
		hint_label.add_theme_color_override("font_color", Color(0.74, 0.94, 1.0, 1.0))
	else:
		hint_used = true
		var next_aksara: String = _get_next_target_aksara()
		_play_aksara_audio(next_aksara)
		hint_label.text = "Petunjuk Tingkat 3 — Label Latin ditampilkan pada ubin target (target berikutnya: '%s'). [Skor soal maks. 70%%]" % next_aksara
		hint_label.add_theme_color_override("font_color", Color(0.62, 1.0, 0.72, 1.0))
		_refresh_tile_hint_visuals()

	_update_hint_button_text()
	hint_button.disabled = is_solved or hint_level >= 3


func _update_hint_button_text() -> void:
	if hint_level >= 3:
		hint_button.text = "Petunjuk (3/3)"
	else:
		hint_button.text = "Petunjuk (%d/3)" % hint_level


func _on_hint_button_pressed() -> void:
	if is_solved or is_locked:
		return
	trigger_next_hint()


func _on_replay_target_audio_pressed() -> void:
	var next_aksara: String = _get_next_target_aksara()
	if not next_aksara.is_empty():
		_play_aksara_audio(next_aksara)


func _on_tile_pressed(button: Button) -> void:
	if is_solved or is_locked or current_mode == PanelMode.RECOGNITION:
		return
	if selected_sequence.size() >= target_sequence.size():
		return

	var chosen_aksara: String = _get_tile_aksara_name(button)
	selected_sequence.append(chosen_aksara)
	button.disabled = true
	button.icon = GameManager.get_aksara_texture(chosen_aksara, true)

	var slot_index: int = selected_sequence.size() - 1
	if slot_index < _slot_labels.size():
		_slot_labels[slot_index].text = chosen_aksara
		_slot_icons[slot_index].texture = GameManager.get_aksara_texture(chosen_aksara, true)

	_play_aksara_audio(chosen_aksara)
	_refresh_tile_hint_visuals()

	if selected_sequence.size() == target_sequence.size():
		_evaluate_answer()


func _play_aksara_audio(aksara_name: String) -> void:
	if aksara_audio_map.has(aksara_name):
		var mapped_stream: Variant = aksara_audio_map[aksara_name]
		if mapped_stream is AudioStream:
			audio_player.bus = &"Voice"
			audio_player.stream = mapped_stream
			audio_player.play()
			return
	AudioManager.play_aksara_voice(aksara_name)


func _evaluate_answer() -> void:
	if selected_sequence == target_sequence:
		is_solved = true
		is_locked = true
		puzzle_answer_locked.emit()
		var solve_token: int = _reset_token
		hint_button.disabled = true
		reset_button.disabled = true
		close_button.disabled = true
		AudioManager.play_sfx("correct")

		var attempts_used: int = mistake_count + 1
		var puzzle_pct: float = AksaraLearningManager.record_puzzle_score(attempts_used, hint_used)
		for aksara_name: String in target_sequence:
			AksaraLearningManager.record_evaluation(aksara_name, true, hint_used, false)
		if SaveManager != null and GameManager.hp > 0:
			SaveManager.save_game()

		var final_s: float = AksaraLearningManager.get_final_score()
		var accuracy_bonus: int = maxi(0, max_accuracy_bonus - (mistake_count * penalty_per_mistake))
		var total_earned: int = base_score + accuracy_bonus
		if auto_add_score:
			GameManager.add_score(total_earned)
			feedback_label.text = "Benar! %s berhasil! (Akurasi Soal: %d%% | Skor Total S: %.1f/100)" % [
				" - ".join(target_sequence),
				int(round(puzzle_pct)),
				final_s
			]
		else:
			feedback_label.text = "Benar! Susunan %s membentangkan kain udheng! (Akurasi: %d%%)" % [
				" - ".join(target_sequence),
				int(round(puzzle_pct))
			]
		feedback_label.add_theme_color_override("font_color", Color(0.42, 0.96, 0.54, 1.0))

		await get_tree().create_timer(solve_delay_seconds).timeout
		if not is_inside_tree() or solve_token != _reset_token:
			return
		if hide_on_solve:
			visible = false
		puzzle_solved.emit(total_earned, mistake_count)
	else:
		mistake_count += 1
		is_locked = true
		AudioManager.play_sfx("wrong")

		# Catat kesalahan evaluasi pada aksara target (TIDAK mengurangi HP)
		var mismatched_recorded: bool = false
		for idx: int in range(mini(selected_sequence.size(), target_sequence.size())):
			if selected_sequence[idx] != target_sequence[idx]:
				AksaraLearningManager.record_evaluation(target_sequence[idx], false, hint_used, false)
				mismatched_recorded = true
				break
		if not mismatched_recorded and not target_sequence.is_empty():
			AksaraLearningManager.record_evaluation(target_sequence[0], false, hint_used, false)
		if SaveManager != null and GameManager.hp > 0:
			SaveManager.save_game()

		# Picu Petunjuk Bertahap otomatis (Salah ke-1 -> Tingkat 1, ke-2 -> Tingkat 2, ke-3 -> Tingkat 3)
		var auto_tier: int = clampi(maxi(hint_level + 1, mistake_count), 1, 3)
		_apply_hint_tier(auto_tier)

		# Kesalahan puzzle edukasi TIDAK PERNAH mengurangi HP (GDD Revisi 4 Bab 10)
		puzzle_wrong.emit(GameManager.hp)

		feedback_label.text = "Urutan belum tepat! Coba lagi (HP tetap aman: %d/%d) — Petunjuk Tingkat %d aktif." % [
			GameManager.hp,
			GameManager.max_hp,
			hint_level
		]
		feedback_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.42, 1.0))

		var token: int = _reset_token
		await get_tree().create_timer(0.95).timeout
		if not is_inside_tree() or token != _reset_token or is_solved:
			return
		_clear_selection(false)


func _on_reset_pressed() -> void:
	if is_solved or is_locked:
		return
	_clear_selection(false)
	feedback_label.text = "Pilihan direset. Susun ulang urutan aksara!"
	feedback_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.62, 1.0))


func _on_close_pressed() -> void:
	if is_solved or not allow_close:
		return
	close_panel()
