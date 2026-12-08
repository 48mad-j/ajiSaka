extends CanvasLayer

signal info_popup_opened()
signal info_popup_closed()

const TEX_HEART_FULL: Texture2D = preload("res://assets/sprites/ui/heart_full.png")
const TEX_HEART_EMPTY: Texture2D = preload("res://assets/sprites/ui/heart_empty.png")
const SAFE_MARGIN_X: float = 32.0
const SAFE_MARGIN_Y: float = 28.0

@export var total_lontar_required: int = 3

@onready var root_control: Control = $RootControl
@onready var stats_panel: PanelContainer = $RootControl/StatsPanel
@onready var heart_icon_1: TextureRect = $RootControl/StatsPanel/VBoxContainer/HpRow/Heart1
@onready var heart_icon_2: TextureRect = $RootControl/StatsPanel/VBoxContainer/HpRow/Heart2
@onready var heart_icon_3: TextureRect = $RootControl/StatsPanel/VBoxContainer/HpRow/Heart3
@onready var hp_label: Label = $RootControl/StatsPanel/VBoxContainer/HpRow/HpLabel
@onready var score_label: Label = $RootControl/StatsPanel/VBoxContainer/ScoreRow/ScoreLabel
@onready var lontar_label: Label = $RootControl/StatsPanel/VBoxContainer/LontarRow/LontarLabel
@onready var exploration_label: Label = $RootControl/StatsPanel/VBoxContainer/ExplorationRow/ExplorationLabel
@onready var audio_button: Button = $RootControl/AudioButton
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
@onready var settings_panel: Control = $SettingsLayer/SettingsPanel

var _heart_icons: Array[TextureRect] = []
var _objective_target_node: Node2D = null
var _objective_target_pos: Vector2 = Vector2.ZERO
var _has_objective_target: bool = false
var _info_opened_frame: int = -1


func _ready() -> void:
	_heart_icons = [heart_icon_1, heart_icon_2, heart_icon_3]
	compass_panel.visible = false
	interact_panel.visible = false
	notification_panel.visible = false
	info_overlay.visible = false
	notification_timer.timeout.connect(_on_notification_timer_timeout)
	info_close_button.pressed.connect(close_info_popup)
	audio_button.pressed.connect(_on_audio_button_pressed)
	settings_panel.visible = false

	GameManager.hp_changed.connect(_on_hp_changed)
	GameManager.score_changed.connect(_on_score_changed)
	GameManager.lontar_collected.connect(_on_lontar_collected)
	GameManager.collection_updated.connect(_update_exploration_display)
	GameManager.audio_settings_changed.connect(_update_audio_button_display)

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_area_margins):
		vp.size_changed.connect(_apply_safe_area_margins)

	_apply_safe_area_margins()
	_update_audio_button_display()
	refresh_all()


func _process(delta: float) -> void:
	if not compass_panel.visible or not _has_objective_target:
		return

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not is_instance_valid(player):
		return

	var target_pos: Vector2 = _objective_target_pos
	if _objective_target_node != null:
		if is_instance_valid(_objective_target_node):
			target_pos = _objective_target_node.global_position
		else:
			_objective_target_node = null

	var to_target: Vector2 = target_pos - player.global_position
	var dist_px: float = to_target.length()
	if dist_px > 6.0:
		var desired_angle: float = to_target.angle()
		arrow_pivot.rotation = lerp_angle(arrow_pivot.rotation, desired_angle, minf(1.0, delta * 14.0))

	if dist_px < 95.0:
		distance_label.text = "Tujuan tepat di dekatmu!"
	else:
		var steps_m: int = maxi(1, int(round(dist_px / 32.0)))
		var dir_text: String = _angle_to_compass_name(to_target.angle())
		distance_label.text = "Jarak ~%d m (%s)" % [steps_m, dir_text]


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
	_update_score_display(GameManager.score)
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
	if not _has_objective_target:
		distance_label.text = ""
	compass_panel.visible = true


func hide_objective() -> void:
	compass_panel.visible = false
	_objective_target_node = null
	_has_objective_target = false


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
	info_close_button.grab_focus()
	info_popup_opened.emit()


func close_info_popup() -> void:
	if not info_overlay.visible:
		return
	info_overlay.visible = false
	info_popup_closed.emit()


func set_mobile_controls_visible(state: bool) -> void:
	if mobile_controls != null and mobile_controls.has_method("set_controls_visible"):
		mobile_controls.call("set_controls_visible", state)


func is_info_popup_open() -> bool:
	return info_overlay.visible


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


func _on_hp_changed(new_hp: int) -> void:
	_update_hp_display(new_hp)


func _on_score_changed(new_score: int) -> void:
	_update_score_display(new_score)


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
	var tutorial_suffix: String = " [Tutorial]" if GameManager.is_tutorial_mode else ""
	hp_label.text = "(%d/%d)%s" % [current_hp, GameManager.max_hp, tutorial_suffix]


func _update_score_display(current_score: int) -> void:
	score_label.text = "Skor: %d" % current_score


func _update_lontar_display() -> void:
	var count: int = GameManager.collected_lontar.size()
	if count == 0:
		lontar_label.text = "Lontar: 0/%d" % total_lontar_required
	else:
		var collected_text: String = ", ".join(GameManager.collected_lontar)
		lontar_label.text = "Lontar: %d/%d (%s)" % [count, total_lontar_required, collected_text]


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


func _on_audio_button_pressed() -> void:
	if settings_panel.visible:
		settings_panel.call("close_panel", true)
	else:
		settings_panel.call("open_panel")


func _update_audio_button_display() -> void:
	if audio_button == null:
		return
	if GameManager.is_muted:
		audio_button.text = "Suara: Bisu"
		audio_button.add_theme_color_override("font_color", Color(1.0, 0.58, 0.5, 1.0))
	else:
		audio_button.text = "Suara: Aktif"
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
		stats_panel.offset_right = left_m + 376.0
		stats_panel.offset_bottom = top_m + 136.0

	if audio_button != null:
		audio_button.offset_left = -(right_m + 124.0)
		audio_button.offset_top = top_m
		audio_button.offset_right = -right_m
		audio_button.offset_bottom = top_m + 38.0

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
