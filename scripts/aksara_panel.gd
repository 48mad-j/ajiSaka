extends Control

signal puzzle_solved(earned_score: int, mistakes: int)
signal puzzle_wrong(remaining_hp: int)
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

var current_pool_options: Array[String] = []
var selected_sequence: Array[String] = []
var mistake_count: int = 0
var is_solved: bool = false
var is_locked: bool = false
var _reset_token: int = 0
var _embedded_boss_mode: bool = false

@onready var backdrop: ColorRect = $Backdrop
@onready var main_panel: PanelContainer = $CenterContainer/PanelContainer
@onready var content_vbox: VBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer
@onready var header_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HeaderLabel
@onready var instruction_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/InstructionLabel
@onready var slot_title: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/SlotTitle
@onready var slot_container: HBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/SlotContainer
@onready var tile_title: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TileTitle
@onready var tile_container: HBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TileContainer
@onready var feedback_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/FeedbackLabel
@onready var reset_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ActionContainer/ResetButton
@onready var close_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ActionContainer/CloseButton
@onready var audio_player: AudioStreamPlayer = $AudioStreamPlayer

var _slot_panels: Array[PanelContainer] = []
var _slot_icons: Array[TextureRect] = []
var _slot_labels: Array[Label] = []
var _tile_buttons: Array[Button] = []


func _ready() -> void:
	if audio_player != null:
		audio_player.bus = &"SFX"
	_collect_ui_references()
	instruction_label.text = instruction_text
	current_pool_options = target_sequence.duplicate()
	reset_button.pressed.connect(_on_reset_pressed)
	close_button.pressed.connect(_on_close_pressed)
	close_button.visible = allow_close

	for btn: Button in _tile_buttons:
		btn.pressed.connect(_on_tile_pressed.bind(btn))

	_configure_slots(target_sequence.size())
	_randomize_tiles(current_pool_options)
	_clear_selection(true)


func _unhandled_input(event: InputEvent) -> void:
	if visible and allow_close and not is_solved and event.is_action_pressed("ui_cancel"):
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
	slot_title.visible = false
	tile_title.visible = false
	close_button.visible = false

	main_panel.custom_minimum_size = Vector2(960, 294)
	var base_sb: StyleBox = main_panel.get_theme_stylebox("panel")
	if base_sb != null:
		var compact_sb: StyleBox = base_sb.duplicate()
		compact_sb.content_margin_left = 22.0
		compact_sb.content_margin_right = 22.0
		compact_sb.content_margin_top = 12.0
		compact_sb.content_margin_bottom = 12.0
		main_panel.add_theme_stylebox_override("panel", compact_sb)

	content_vbox.add_theme_constant_override("separation", 8)
	instruction_label.add_theme_font_size_override("font_size", 17)
	feedback_label.custom_minimum_size = Vector2(0, 38)
	feedback_label.add_theme_font_size_override("font_size", 15)
	reset_button.custom_minimum_size = Vector2(140, 34)

	for panel: PanelContainer in _slot_panels:
		panel.custom_minimum_size = Vector2(96, 60)
	for icon_rect: TextureRect in _slot_icons:
		icon_rect.custom_minimum_size = Vector2(36, 36)
	for lbl: Label in _slot_labels:
		lbl.add_theme_font_size_override("font_size", 14)
	for btn: Button in _tile_buttons:
		btn.custom_minimum_size = Vector2(102, 68)
		btn.add_theme_font_size_override("font_size", 15)


func open_panel() -> void:
	open_puzzle(instruction_text, target_sequence, target_sequence)


func open_puzzle(title: String, p_target_sequence: Array[String], pool_options: Array[String]) -> void:
	instruction_text = title
	target_sequence = p_target_sequence.duplicate()
	if pool_options.is_empty():
		current_pool_options = target_sequence.duplicate()
	else:
		current_pool_options = pool_options.duplicate()

	is_solved = false
	is_locked = false
	mistake_count = 0
	instruction_label.text = instruction_text
	reset_button.disabled = false
	close_button.visible = allow_close
	close_button.disabled = false

	_configure_slots(target_sequence.size())
	_randomize_tiles(current_pool_options)
	_clear_selection(true)
	visible = true

	for btn: Button in _tile_buttons:
		if btn.visible:
			btn.grab_focus()
			break


func set_input_locked(locked: bool) -> void:
	if locked:
		_reset_token += 1
	is_locked = locked
	reset_button.disabled = locked
	for btn: Button in _tile_buttons:
		if btn.visible:
			btn.disabled = locked or selected_sequence.has(btn.text)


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
			btn.text = aksara_name
			btn.icon = GameManager.get_aksara_texture(aksara_name, false)
			btn.visible = true
			btn.disabled = false
		else:
			btn.visible = false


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
			btn.icon = GameManager.get_aksara_texture(btn.text, false)
	reset_button.disabled = false
	if clear_feedback:
		feedback_label.text = "Klik %d ubin aksara secara berurutan dari kiri ke kanan." % target_sequence.size()
		feedback_label.add_theme_color_override("font_color", Color(0.86, 0.9, 0.84, 1.0))


func _on_tile_pressed(button: Button) -> void:
	if is_solved or is_locked:
		return
	if selected_sequence.size() >= target_sequence.size():
		return

	var chosen_aksara: String = button.text
	selected_sequence.append(chosen_aksara)
	button.disabled = true
	button.icon = GameManager.get_aksara_texture(chosen_aksara, true)

	var slot_index: int = selected_sequence.size() - 1
	if slot_index < _slot_labels.size():
		_slot_labels[slot_index].text = chosen_aksara
		_slot_icons[slot_index].texture = GameManager.get_aksara_texture(chosen_aksara, true)

	_play_aksara_audio(chosen_aksara)

	if selected_sequence.size() == target_sequence.size():
		_evaluate_answer()


func _play_aksara_audio(aksara_name: String) -> void:
	if aksara_audio_map.has(aksara_name):
		var mapped_stream: Variant = aksara_audio_map[aksara_name]
		if mapped_stream is AudioStream:
			audio_player.bus = &"SFX"
			audio_player.stream = mapped_stream
			audio_player.play()
			return
	GameManager.play_aksara_voice(aksara_name)


func _evaluate_answer() -> void:
	if selected_sequence == target_sequence:
		is_solved = true
		is_locked = true
		reset_button.disabled = true
		close_button.disabled = true
		GameManager.play_sfx("correct")

		var accuracy_bonus: int = maxi(0, max_accuracy_bonus - (mistake_count * penalty_per_mistake))
		var total_earned: int = base_score + accuracy_bonus
		if auto_add_score:
			GameManager.add_score(total_earned)
			feedback_label.text = "Benar! Susunan %s berhasil membuka segel! (+%d Skor: %d dasar + %d bonus akurasi)" % [
				" - ".join(target_sequence),
				total_earned,
				base_score,
				accuracy_bonus
			]
		else:
			feedback_label.text = "Benar! Susunan %s membentangkan kain udheng!" % " - ".join(target_sequence)
		feedback_label.add_theme_color_override("font_color", Color(0.42, 0.96, 0.54, 1.0))

		await get_tree().create_timer(solve_delay_seconds).timeout
		if not is_inside_tree():
			return
		if hide_on_solve:
			visible = false
		puzzle_solved.emit(total_earned, mistake_count)
	else:
		mistake_count += 1
		is_locked = true
		GameManager.play_sfx("wrong")
		GameManager.take_damage(1)
		puzzle_wrong.emit(GameManager.hp)

		if not GameManager.is_tutorial_mode and GameManager.hp <= 0:
			_reset_token += 1
			is_locked = false
			if not _embedded_boss_mode:
				visible = false
			return

		var hint_order: String = " - ".join(target_sequence)
		if GameManager.is_tutorial_mode:
			feedback_label.text = "Urutan belum tepat! Coba lagi (Mode Tutorial: HP tidak berkurang).\nPetunjuk urutan huruf Latin: %s" % hint_order
		else:
			var first_hint: String = target_sequence[0] if target_sequence.size() > 0 else ""
			feedback_label.text = "Urutan belum tepat! (-1 HP, sisa HP: %d/%d)\nPetunjuk singkat: Mulai dari '%s' (%s)" % [
				GameManager.hp,
				GameManager.max_hp,
				first_hint,
				hint_order
			]
		feedback_label.add_theme_color_override("font_color", Color(1.0, 0.58, 0.42, 1.0))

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
