extends CanvasLayer

signal info_popup_opened()
signal info_popup_closed()
signal checkpoint_retry_requested()

const TEX_HEART_FULL: Texture2D = preload("res://assets/sprites/ui/heart_full.png")
const TEX_HEART_EMPTY: Texture2D = preload("res://assets/sprites/ui/heart_empty.png")
const SAFE_MARGIN_X: float = 32.0
const SAFE_MARGIN_Y: float = 28.0
const COMPASS_TEXT_UPDATE_INTERVAL: float = 0.15

@export var total_lontar_required: int = 3

@onready var root_control: Control = $RootControl
@onready var damage_flash: ColorRect = $RootControl/DamageFlash
@onready var stats_panel: PanelContainer = $RootControl/StatsPanel
@onready var heart_icon_1: TextureRect = $RootControl/StatsPanel/VBoxContainer/HpRow/Heart1
@onready var heart_icon_2: TextureRect = $RootControl/StatsPanel/VBoxContainer/HpRow/Heart2
@onready var heart_icon_3: TextureRect = $RootControl/StatsPanel/VBoxContainer/HpRow/Heart3
@onready var heart_icon_4: TextureRect = $RootControl/StatsPanel/VBoxContainer/HpRow/Heart4
@onready var heart_icon_5: TextureRect = $RootControl/StatsPanel/VBoxContainer/HpRow/Heart5
@onready var hp_label: Label = $RootControl/StatsPanel/VBoxContainer/HpRow/HpLabel
@onready var score_label: Label = $RootControl/StatsPanel/VBoxContainer/ScoreRow/ScoreLabel
@onready var lontar_row: HBoxContainer = $RootControl/StatsPanel/VBoxContainer/LontarRow
@onready var lontar_label: Label = $RootControl/StatsPanel/VBoxContainer/LontarRow/LontarLabel
@onready var exploration_label: Label = $RootControl/StatsPanel/VBoxContainer/ExplorationRow/ExplorationLabel
@onready var encyclopedia_button: Button = $RootControl/EncyclopediaButton
@onready var audio_button: Button = $RootControl/AudioButton
@onready var pause_button: Button = $RootControl/PauseButton
@onready var compass_panel: PanelContainer = $RootControl/CompassPanel
@onready var arrow_pivot: Node2D = $RootControl/CompassPanel/HBoxContainer/ArrowHolder/ArrowPivot
@onready var objective_label: Label = $RootControl/CompassPanel/HBoxContainer/TextVBox/ObjectiveLabel
@onready var distance_label: Label = $RootControl/CompassPanel/HBoxContainer/TextVBox/DistanceLabel
@onready var interact_panel: PanelContainer = $RootControl/InteractPanel
@onready var interact_label: Label = $RootControl/InteractPanel/InteractLabel
@onready var notification_panel: PanelContainer = $RootControl/NotificationPanel
@onready var notification_label: Label = $RootControl/NotificationPanel/NotificationLabel
@onready var notification_timer: Timer = $NotificationTimer
@onready var info_overlay: ColorRect = $RootControl/InfoOverlay
@onready var info_portrait: TextureRect = $RootControl/InfoOverlay/CenterContainer/InfoPanel/VBoxContainer/HeaderRow/InfoPortrait
@onready var info_title_label: Label = $RootControl/InfoOverlay/CenterContainer/InfoPanel/VBoxContainer/HeaderRow/InfoTitleLabel
@onready var info_body_label: Label = $RootControl/InfoOverlay/CenterContainer/InfoPanel/VBoxContainer/InfoBodyLabel
@onready var info_close_button: Button = $RootControl/InfoOverlay/CenterContainer/InfoPanel/VBoxContainer/InfoCloseButton
@onready var mobile_controls: CanvasLayer = $MobileControls
@onready var encyclopedia_panel: CanvasLayer = $EncyclopediaPanel
@onready var inventory_panel: CanvasLayer = $InventoryPanel
@onready var pause_menu: CanvasLayer = $PauseMenu
@onready var settings_panel: Control = $SettingsLayer/SettingsPanel

var _heart_icons: Array[TextureRect] = []
var _objective_target_node: Node2D = null
var _objective_target_pos: Vector2 = Vector2.ZERO
var _has_objective_target: bool = false
var _cached_player: Node2D = null
var _compass_text_timer: float = 0.0
var _last_distance_text: String = ""
var _info_opened_frame: int = -1
var _damage_flash_tween: Tween = null


func _ready() -> void:
	_heart_icons = [heart_icon_1, heart_icon_2, heart_icon_3, heart_icon_4, heart_icon_5]
	if damage_flash != null:
		damage_flash.visible = false
		damage_flash.color = Color(0.95, 0.14, 0.12, 0.0)
	compass_panel.visible = false
	interact_panel.visible = false
	notification_panel.visible = false
	info_overlay.visible = false
	notification_timer.timeout.connect(_on_notification_timer_timeout)
	info_close_button.pressed.connect(close_info_popup)
	encyclopedia_button.pressed.connect(_on_encyclopedia_button_pressed)
	audio_button.pressed.connect(_on_audio_button_pressed)
	pause_button.pressed.connect(_on_pause_button_pressed)
	lontar_row.gui_input.connect(_on_lontar_row_gui_input)
	settings_panel.visible = false
	settings_panel.connect("closed", _on_settings_panel_closed)
	if pause_menu != null:
		pause_menu.connect("settings_requested", _on_pause_settings_requested)
		pause_menu.connect("checkpoint_retry_requested", _on_pause_checkpoint_retry_requested)

	if not GameManager.hp_changed.is_connected(_on_hp_changed):
		GameManager.hp_changed.connect(_on_hp_changed)
	if not GameManager.damage_taken.is_connected(_on_damage_taken):
		GameManager.damage_taken.connect(_on_damage_taken)
	if not GameManager.score_changed.is_connected(_on_score_changed):
		GameManager.score_changed.connect(_on_score_changed)
	if not GameManager.lontar_collected.is_connected(_on_lontar_collected):
		GameManager.lontar_collected.connect(_on_lontar_collected)
	if not GameManager.collection_updated.is_connected(_update_exploration_display):
		GameManager.collection_updated.connect(_update_exploration_display)
	if AksaraLearningManager != null and not AksaraLearningManager.score_updated.is_connected(_on_learning_score_updated):
		AksaraLearningManager.score_updated.connect(_on_learning_score_updated)
	if AudioManager != null and not AudioManager.audio_settings_changed.is_connected(_update_audio_button_display):
		AudioManager.audio_settings_changed.connect(_update_audio_button_display)
	if SaveManager != null and not SaveManager.save_recovery_notice.is_connected(_on_save_recovery_notice):
		SaveManager.save_recovery_notice.connect(_on_save_recovery_notice)

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_area_margins):
		vp.size_changed.connect(_apply_safe_area_margins)

	set_process(false)
	_apply_safe_area_margins()
	_update_audio_button_display()
	refresh_all()

	if SaveManager != null:
		var pending_recovery: String = SaveManager.consume_recovery_message()
		if not pending_recovery.is_empty():
			show_notification(pending_recovery, 4.5)


func _exit_tree() -> void:
	if _damage_flash_tween != null and _damage_flash_tween.is_valid():
		_damage_flash_tween.kill()
	if GameManager != null:
		if GameManager.hp_changed.is_connected(_on_hp_changed):
			GameManager.hp_changed.disconnect(_on_hp_changed)
		if GameManager.damage_taken.is_connected(_on_damage_taken):
			GameManager.damage_taken.disconnect(_on_damage_taken)
		if GameManager.score_changed.is_connected(_on_score_changed):
			GameManager.score_changed.disconnect(_on_score_changed)
		if GameManager.lontar_collected.is_connected(_on_lontar_collected):
			GameManager.lontar_collected.disconnect(_on_lontar_collected)
		if GameManager.collection_updated.is_connected(_update_exploration_display):
			GameManager.collection_updated.disconnect(_update_exploration_display)
	if AksaraLearningManager != null and AksaraLearningManager.score_updated.is_connected(_on_learning_score_updated):
		AksaraLearningManager.score_updated.disconnect(_on_learning_score_updated)
	if AudioManager != null and AudioManager.audio_settings_changed.is_connected(_update_audio_button_display):
		AudioManager.audio_settings_changed.disconnect(_update_audio_button_display)
	if SaveManager != null and SaveManager.save_recovery_notice.is_connected(_on_save_recovery_notice):
		SaveManager.save_recovery_notice.disconnect(_on_save_recovery_notice)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_apply_safe_area_margins):
		vp.size_changed.disconnect(_apply_safe_area_margins)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_android_back_request()


func _handle_android_back_request() -> void:
	if settings_panel != null and settings_panel.visible:
		settings_panel.call("close_panel", true)
		return
	if encyclopedia_panel != null and bool(encyclopedia_panel.call("is_panel_open")):
		encyclopedia_panel.call("close_panel")
		return
	if inventory_panel != null and bool(inventory_panel.call("is_panel_open")):
		inventory_panel.call("close_panel")
		return
	if info_overlay != null and info_overlay.visible:
		close_info_popup()
		return
	if pause_menu != null and bool(pause_menu.call("is_pause_open")):
		pause_menu.call("close_pause")
		return

	# Close closable scene-level modals (AksaraPanel / DialoguePanel) before toggling Pause
	var scene_root: Node = get_tree().current_scene if get_tree() != null else null
	if scene_root != null:
		var aksara_p: Node = scene_root.find_child("AksaraPanel", true, false)
		if aksara_p is Control and (aksara_p as Control).visible:
			if int(aksara_p.get("current_mode")) == 0:
				aksara_p.call("_on_recognition_continue_pressed")
				return
			if bool(aksara_p.get("allow_close")):
				if not bool(aksara_p.get("is_solved")):
					aksara_p.call("close_panel")
				return
			# Boss Dock Mode (allow_close == false): fall through to toggle PauseMenu, matching PC Esc.
		var dlg_p: Node = scene_root.find_child("DialoguePanel", true, false)
		if dlg_p is Control and (dlg_p as Control).visible:
			if dlg_p.has_method("close_panel"):
				dlg_p.call("close_panel")
			return

	if pause_menu != null and pause_menu.has_method("toggle_pause"):
		pause_menu.call("toggle_pause")


func _process(delta: float) -> void:
	if not compass_panel.visible or not _has_objective_target:
		set_process(false)
		return

	if _cached_player == null or not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
		if _cached_player == null or not is_instance_valid(_cached_player):
			return

	var target_pos: Vector2 = _objective_target_pos
	if _objective_target_node != null:
		if is_instance_valid(_objective_target_node):
			target_pos = _objective_target_node.global_position
		else:
			_objective_target_node = null

	var to_target: Vector2 = target_pos - _cached_player.global_position
	var dist_sq: float = to_target.length_squared()
	if dist_sq > 36.0:
		var desired_angle: float = to_target.angle()
		arrow_pivot.rotation = lerp_angle(arrow_pivot.rotation, desired_angle, minf(1.0, delta * 14.0))

	_compass_text_timer += delta
	if _compass_text_timer >= COMPASS_TEXT_UPDATE_INTERVAL:
		_compass_text_timer = 0.0
		_refresh_compass_distance_text(to_target, sqrt(dist_sq))


func _refresh_compass_distance_text(to_target: Vector2, dist_px: float) -> void:
	var next_text: String
	if dist_px < 95.0:
		next_text = "Tujuan tepat di dekatmu!"
	else:
		var steps_m: int = maxi(1, int(round(dist_px / 32.0)))
		var dir_text: String = _angle_to_compass_name(to_target.angle())
		next_text = "Jarak ~%d m (%s)" % [steps_m, dir_text]
	if next_text != _last_distance_text:
		_last_distance_text = next_text
		distance_label.text = next_text


func _unhandled_input(event: InputEvent) -> void:
	if not info_overlay.visible:
		return
	if Engine.get_process_frames() <= _info_opened_frame + 1:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close_info_popup()


func refresh_all() -> void:
	_update_hp_display(GameManager.hp)
	_update_score_display()
	_update_lontar_display()
	_update_exploration_display()


func set_objective(label_text: String, target_node_or_pos: Variant) -> void:
	if label_text.is_empty():
		hide_objective()
		return

	objective_label.text = label_text
	_objective_target_node = null
	_has_objective_target = false

	if target_node_or_pos is Node2D and is_instance_valid(target_node_or_pos):
		_objective_target_node = target_node_or_pos as Node2D
		_objective_target_pos = _objective_target_node.global_position
		_has_objective_target = true
	elif target_node_or_pos is Vector2:
		_objective_target_pos = target_node_or_pos as Vector2
		_has_objective_target = true

	arrow_pivot.visible = _has_objective_target
	_compass_text_timer = COMPASS_TEXT_UPDATE_INTERVAL
	if not _has_objective_target:
		_last_distance_text = ""
		distance_label.text = ""
	compass_panel.visible = true
	set_process(_has_objective_target)


func hide_objective() -> void:
	compass_panel.visible = false
	_objective_target_node = null
	_has_objective_target = false
	_last_distance_text = ""
	set_process(false)


func show_info_popup(title: String, body_text: String, portrait: Texture2D = null) -> void:
	info_title_label.text = title
	info_body_label.text = body_text
	if portrait != null:
		info_portrait.texture = portrait
		info_portrait.visible = true
	else:
		info_portrait.visible = false

	_info_opened_frame = Engine.get_process_frames()
	info_overlay.visible = true
	hide_interaction_prompt()
	if mobile_controls != null and mobile_controls.has_method("sync_popup_visibility"):
		mobile_controls.call("sync_popup_visibility")
	info_close_button.grab_focus()
	info_popup_opened.emit()


func close_info_popup() -> void:
	if not info_overlay.visible:
		return
	info_overlay.visible = false
	if mobile_controls != null and mobile_controls.has_method("sync_popup_visibility"):
		mobile_controls.call("sync_popup_visibility")
	info_popup_closed.emit()


func set_mobile_controls_visible(state: bool) -> void:
	if mobile_controls != null and mobile_controls.has_method("set_controls_visible"):
		mobile_controls.call("set_controls_visible", state)


func is_info_popup_open() -> bool:
	return info_overlay.visible


func is_any_panel_open() -> bool:
	if info_overlay != null and info_overlay.visible:
		return true
	if settings_panel != null and settings_panel.visible:
		return true
	if pause_menu != null and pause_menu.has_method("is_pause_open") and bool(pause_menu.call("is_pause_open")):
		return true
	if encyclopedia_panel != null and encyclopedia_panel.has_method("is_panel_open") and bool(encyclopedia_panel.call("is_panel_open")):
		return true
	if inventory_panel != null and inventory_panel.has_method("is_panel_open") and bool(inventory_panel.call("is_panel_open")):
		return true
	return false


func show_interaction_prompt(prompt_text: String = "[E] Berinteraksi") -> void:
	if info_overlay.visible:
		return
	interact_label.text = prompt_text
	interact_panel.visible = true


func hide_interaction_prompt() -> void:
	interact_panel.visible = false


func show_notification(message: String, duration: float = 2.8) -> void:
	notification_label.text = message
	notification_panel.visible = true
	notification_timer.stop()
	notification_timer.wait_time = duration
	notification_timer.start()


func _angle_to_compass_name(angle_rad: float) -> String:
	var deg: float = fposmod(rad_to_deg(angle_rad) + 360.0, 360.0)
	if deg >= 337.5 or deg < 22.5:
		return "Timur"
	if deg < 67.5:
		return "Tenggara"
	if deg < 112.5:
		return "Selatan"
	if deg < 157.5:
		return "Barat Daya"
	if deg < 202.5:
		return "Barat"
	if deg < 247.5:
		return "Barat Laut"
	if deg < 292.5:
		return "Utara"
	return "Timur Laut"


func flash_damage() -> void:
	if damage_flash == null:
		return
	if _damage_flash_tween != null and _damage_flash_tween.is_valid():
		_damage_flash_tween.kill()
	damage_flash.visible = true
	damage_flash.color = Color(0.95, 0.14, 0.12, 0.42)
	_damage_flash_tween = create_tween()
	_damage_flash_tween.tween_property(damage_flash, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_damage_flash_tween.tween_callback(func() -> void:
		if is_instance_valid(damage_flash):
			damage_flash.visible = false
	)


func _on_damage_taken(_amount: int, _remaining_hp: int, _source_pos: Vector2) -> void:
	flash_damage()


func _on_save_recovery_notice(message: String) -> void:
	if not message.is_empty():
		show_notification(message, 4.5)


func _on_hp_changed(new_hp: int) -> void:
	_update_hp_display(new_hp)


func _on_score_changed(_new_score: int) -> void:
	_update_score_display()


func _on_learning_score_updated(_final_score: float, _breakdown: Dictionary) -> void:
	_update_score_display()


func _on_lontar_collected(aksara_name: String) -> void:
	_update_lontar_display()
	var current_count: int = GameManager.collected_lontar.size()
	if current_count >= total_lontar_required:
		show_notification("Lontar '%s' ditemukan! (%d/%d) — Aktifkan balok Ra & Ka lalu periksa Prasasti!" % [aksara_name, current_count, total_lontar_required], 3.5)
	else:
		show_notification("Lontar '%s' ditemukan! (%d/%d)" % [aksara_name, current_count, total_lontar_required], 2.5)


func _update_hp_display(current_hp: int) -> void:
	for i: int in range(_heart_icons.size()):
		_heart_icons[i].texture = TEX_HEART_FULL if i < current_hp else TEX_HEART_EMPTY
	hp_label.text = "(%d/%d)" % [current_hp, GameManager.max_hp]


func _update_score_display(_ignored: int = 0) -> void:
	var final_s: float = AksaraLearningManager.get_final_score() if AksaraLearningManager != null else 0.0
	score_label.text = "Skor: %d / 100" % int(round(final_s))


func _update_lontar_display() -> void:
	var count: int = GameManager.collected_lontar.size()
	if count == 0:
		lontar_label.text = "Lontar: 0/%d [I]" % total_lontar_required
	else:
		var collected_text: String = ", ".join(GameManager.collected_lontar)
		lontar_label.text = "Lontar: %d/%d (%s) [I]" % [count, total_lontar_required, collected_text]


func _update_exploration_display() -> void:
	if exploration_label == null:
		return
	var summary: Dictionary = GameManager.get_level_collection_summary(GameManager.current_level)
	var exp_found: int = int(summary["exploration_found"])
	var exp_total: int = int(summary["exploration_total"])
	if exp_total <= 0:
		exploration_label.visible = false
		return
	exploration_label.visible = true
	if exp_found >= exp_total:
		exploration_label.text = "Eksplorasi: %d/%d ✓ (Lengkap!)" % [exp_found, exp_total]
		exploration_label.add_theme_color_override("font_color", Color(0.54, 1.0, 0.68, 1.0))
	else:
		exploration_label.text = "Eksplorasi: %d/%d (Mural/Rahasia)" % [exp_found, exp_total]
		exploration_label.add_theme_color_override("font_color", Color(0.76, 0.92, 1.0, 1.0))


func _on_notification_timer_timeout() -> void:
	notification_panel.visible = false


func _on_encyclopedia_button_pressed() -> void:
	if encyclopedia_panel != null and encyclopedia_panel.has_method("toggle_panel"):
		encyclopedia_panel.call("toggle_panel")


func _on_lontar_row_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if inventory_panel != null and inventory_panel.has_method("toggle_panel"):
				inventory_panel.call("toggle_panel")


func _on_audio_button_pressed() -> void:
	if settings_panel.visible:
		settings_panel.call("close_panel", true)
	else:
		settings_panel.call("open_panel")


func _on_pause_button_pressed() -> void:
	if pause_menu != null and pause_menu.has_method("toggle_pause"):
		pause_menu.call("toggle_pause")


func _on_pause_settings_requested() -> void:
	if settings_panel != null and settings_panel.has_method("open_panel"):
		settings_panel.call("open_panel")


func _on_settings_panel_closed() -> void:
	if pause_menu != null and pause_menu.has_method("is_pause_open") and bool(pause_menu.call("is_pause_open")):
		pause_menu.call("focus_primary_button")


func _on_pause_checkpoint_retry_requested() -> void:
	refresh_all()
	checkpoint_retry_requested.emit()


func _update_audio_button_display() -> void:
	if audio_button == null:
		return
	if AudioManager.is_muted:
		audio_button.text = "Suara: Bisu"
		audio_button.add_theme_color_override("font_color", Color(1.0, 0.58, 0.5, 1.0))
	else:
		audio_button.text = "Suara: On"
		audio_button.add_theme_color_override("font_color", Color(1.0, 0.92, 0.64, 1.0))


func _apply_safe_area_margins() -> void:
	var extra_left: float = 0.0
	var extra_right: float = 0.0
	var extra_top: float = 0.0
	var extra_bottom: float = 0.0

	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		var win_size: Vector2i = DisplayServer.window_get_size()
		var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
		var vp_rect: Rect2 = get_viewport().get_visible_rect()
		if win_size.x > 0 and win_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0 and vp_rect.size.x > 0.0 and vp_rect.size.y > 0.0:
			var scale_x: float = vp_rect.size.x / float(win_size.x)
			var scale_y: float = vp_rect.size.y / float(win_size.y)
			extra_left = clampf(float(safe_rect.position.x) * scale_x, 0.0, 72.0)
			extra_right = clampf(float(win_size.x - safe_rect.end.x) * scale_x, 0.0, 72.0)
			extra_top = clampf(float(safe_rect.position.y) * scale_y, 0.0, 48.0)
			extra_bottom = clampf(float(win_size.y - safe_rect.end.y) * scale_y, 0.0, 48.0)

	var left_m: float = maxf(SAFE_MARGIN_X, extra_left + 12.0)
	var right_m: float = maxf(SAFE_MARGIN_X, extra_right + 12.0)
	var top_m: float = maxf(SAFE_MARGIN_Y, extra_top + 10.0)
	var bottom_m: float = maxf(SAFE_MARGIN_Y + 4.0, extra_bottom + 12.0)

	if stats_panel != null:
		stats_panel.offset_left = left_m
		stats_panel.offset_top = top_m
		stats_panel.offset_right = left_m + 388.0
		stats_panel.offset_bottom = top_m + 136.0

	if pause_button != null:
		pause_button.offset_left = -(right_m + 88.0)
		pause_button.offset_top = top_m
		pause_button.offset_right = -right_m
		pause_button.offset_bottom = top_m + 38.0

	if audio_button != null:
		audio_button.offset_left = -(right_m + 192.0)
		audio_button.offset_top = top_m
		audio_button.offset_right = -(right_m + 94.0)
		audio_button.offset_bottom = top_m + 38.0

	if encyclopedia_button != null:
		encyclopedia_button.offset_left = -(right_m + 322.0)
		encyclopedia_button.offset_top = top_m
		encyclopedia_button.offset_right = -(right_m + 198.0)
		encyclopedia_button.offset_bottom = top_m + 38.0

	if compass_panel != null:
		compass_panel.offset_left = -(right_m + 370.0)
		compass_panel.offset_top = top_m + 46.0
		compass_panel.offset_right = -right_m
		compass_panel.offset_bottom = top_m + 150.0

	if notification_panel != null:
		notification_panel.offset_top = top_m
		notification_panel.offset_bottom = top_m + 60.0

	if interact_panel != null:
		interact_panel.offset_top = -(bottom_m + 52.0)
		interact_panel.offset_bottom = -bottom_m
