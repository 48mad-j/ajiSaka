extends Control

enum TitlePhase {
	INTRO_ANIM,
	LOADING_AND_TAP,
	ACTION_MENU
}

const OPENING_CUTSCENE_SCENE_PATH: String = "res://scenes/cutscenes/opening_cutscene.tscn"
const BOOT_SPLASH_BG_COLOR: Color = Color(0.09411765, 0.07450981, 0.16862746, 1.0)

const SAFE_MARGIN_X: float = 28.0
const SAFE_MARGIN_TOP_SETTINGS: float = 28.0
const SAFE_MARGIN_TOP_TITLE: float = 38.0
const SAFE_MARGIN_BOTTOM_PROMPT: float = 42.0
const SAFE_MARGIN_BOTTOM_ACTION: float = 24.0

const INTRO_FADE_DURATION: float = 0.8
const INTRO_TITLE_DURATION: float = 1.4
const LOADING_BAR_DURATION: float = 0.8

@onready var live_wallpaper: Control = $TitleLiveWallpaper
@onready var tap_catcher: Button = $TapCatcher

@onready var title_header_anchor: Control = $TitleHeaderAnchor
@onready var title_header_box: VBoxContainer = $TitleHeaderAnchor/TitleHeaderBox

@onready var bottom_phase2_dock: Control = $BottomPhase2Dock
@onready var loading_box: VBoxContainer = $BottomPhase2Dock/LoadingBox
@onready var loading_label: Label = $BottomPhase2Dock/LoadingBox/LoadingLabel
@onready var loading_bar: ProgressBar = $BottomPhase2Dock/LoadingBox/LoadingBar
@onready var tap_prompt_label: Label = $BottomPhase2Dock/TapPromptLabel

@onready var action_menu_dock: Control = $ActionMenuDock
@onready var recovery_notice_label: Label = $ActionMenuDock/ActionVBox/RecoveryNoticeLabel
@onready var action_bar_panel: PanelContainer = $ActionMenuDock/ActionVBox/ActionBarPanel
@onready var start_button: Button = $ActionMenuDock/ActionVBox/ActionBarPanel/ButtonRow/StartButton
@onready var continue_button: Button = $ActionMenuDock/ActionVBox/ActionBarPanel/ButtonRow/ContinueButton
@onready var encyclopedia_button: Button = $ActionMenuDock/ActionVBox/ActionBarPanel/ButtonRow/EncyclopediaButton
@onready var instructions_button: Button = $ActionMenuDock/ActionVBox/ActionBarPanel/ButtonRow/InstructionsButton
@onready var credits_button: Button = $ActionMenuDock/ActionVBox/ActionBarPanel/ButtonRow/CreditsButton
@onready var quit_button: Button = $ActionMenuDock/ActionVBox/ActionBarPanel/ButtonRow/QuitButton

@onready var credits_corner_button: Button = $CreditsCornerButton
@onready var settings_corner_button: Button = $SettingsCornerButton

@onready var instructions_overlay: ColorRect = $InstructionsOverlay
@onready var close_instructions_button: Button = $InstructionsOverlay/CenterContainer/InstructionsPanel/MarginContainer/VBoxContainer/CloseInstructionsButton
@onready var settings_panel: Control = $SettingsPanel
@onready var encyclopedia_panel: CanvasLayer = $EncyclopediaPanel
@onready var credits_panel: CanvasLayer = $CreditsPanel
@onready var intro_fade_overlay: ColorRect = $IntroFadeOverlay

var current_phase: TitlePhase = TitlePhase.INTRO_ANIM
var _tap_prompt_ready: bool = false
var _title_bob_enabled: bool = false
var _bob_time: float = 0.0
var _prompt_pulse_time: float = 0.0
var _title_base_top: float = SAFE_MARGIN_TOP_TITLE
var _action_dock_base_bottom: float = -SAFE_MARGIN_BOTTOM_ACTION
var _last_tap_msec: int = 0
var _phase_tween: Tween = null
var _intro_fade_tween: Tween = null
var _loading_tween: Tween = null
var _action_tween: Tween = null


func _ready() -> void:
	if get_tree() != null:
		get_tree().paused = false
	GameManager.set_state(GameManager.GameState.PLAYING)

	_setup_settings_gear_icon()
	_setup_credits_info_icon()

	# Initial states before Phase 1 starts
	instructions_overlay.visible = false
	settings_panel.visible = false
	recovery_notice_label.visible = false

	intro_fade_overlay.visible = true
	intro_fade_overlay.color = BOOT_SPLASH_BG_COLOR
	intro_fade_overlay.modulate = Color(1.0, 1.0, 1.0, 1.0)

	title_header_box.modulate = Color(1.0, 1.0, 1.0, 0.0)
	title_header_box.scale = Vector2(0.92, 0.92)

	bottom_phase2_dock.visible = false
	loading_box.visible = false
	loading_box.modulate.a = 1.0
	loading_bar.value = 0.0
	tap_prompt_label.visible = false
	tap_prompt_label.modulate.a = 0.0

	action_menu_dock.visible = false
	action_menu_dock.modulate.a = 0.0

	credits_corner_button.visible = false
	credits_corner_button.modulate.a = 0.0
	credits_corner_button.mouse_filter = Control.MOUSE_FILTER_STOP

	settings_corner_button.visible = false
	settings_corner_button.modulate.a = 0.0
	settings_corner_button.mouse_filter = Control.MOUSE_FILTER_STOP

	tap_catcher.visible = true
	tap_catcher.mouse_filter = Control.MOUSE_FILTER_STOP

	# Signals
	tap_catcher.pressed.connect(_on_tap_catcher_activated)
	tap_catcher.gui_input.connect(_on_tap_catcher_gui_input)
	credits_corner_button.pressed.connect(_on_credits_pressed)
	settings_corner_button.pressed.connect(_on_settings_pressed)

	start_button.pressed.connect(_on_start_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	encyclopedia_button.pressed.connect(_on_encyclopedia_pressed)
	instructions_button.pressed.connect(_on_instructions_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	close_instructions_button.pressed.connect(_on_close_instructions_pressed)

	settings_panel.connect("closed", _on_settings_closed)
	if encyclopedia_panel != null:
		encyclopedia_panel.set("allow_shortcut_toggle", false)
		encyclopedia_panel.connect("panel_closed", _on_encyclopedia_closed)
	if credits_panel != null:
		credits_panel.connect("panel_closed", _on_credits_closed)
	if SaveManager != null and not SaveManager.save_recovery_notice.is_connected(_on_save_recovery_notice):
		SaveManager.save_recovery_notice.connect(_on_save_recovery_notice)

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_margins):
		vp.size_changed.connect(_apply_safe_margins)
	_apply_safe_margins()
	_refresh_continue_button()

	# Center pivot on TitleHeaderBox after layout resolves
	call_deferred("_start_phase_1_intro")


func _exit_tree() -> void:
	_kill_tween(_phase_tween)
	_kill_tween(_intro_fade_tween)
	_kill_tween(_loading_tween)
	_kill_tween(_action_tween)
	if SaveManager != null and SaveManager.save_recovery_notice.is_connected(_on_save_recovery_notice):
		SaveManager.save_recovery_notice.disconnect(_on_save_recovery_notice)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_apply_safe_margins):
		vp.size_changed.disconnect(_apply_safe_margins)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_action()


func _process(delta: float) -> void:
	if _title_bob_enabled and title_header_anchor != null:
		_bob_time += delta
		var bob_offset: float = sin(_bob_time * 1.65) * 5.0
		title_header_anchor.offset_top = _title_base_top + bob_offset
		title_header_anchor.offset_bottom = _title_base_top + 224.0 + bob_offset

	if current_phase == TitlePhase.LOADING_AND_TAP and _tap_prompt_ready and tap_prompt_label.visible:
		_prompt_pulse_time += delta
		# Smooth pulsing alpha between 0.35 and 1.0
		tap_prompt_label.modulate.a = 0.675 + 0.325 * sin(_prompt_pulse_time * 3.1 + PI * 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if _handle_back_action():
			get_viewport().set_input_as_handled()
		return

	if _is_any_modal_open():
		return

	if current_phase == TitlePhase.INTRO_ANIM or (current_phase == TitlePhase.LOADING_AND_TAP and _tap_prompt_ready):
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_on_tap_catcher_activated()


func _handle_back_action() -> bool:
	if credits_panel != null and bool(credits_panel.call("is_panel_open")):
		credits_panel.call("close_panel", true)
		return true
	if instructions_overlay.visible:
		_on_close_instructions_pressed()
		return true
	if settings_panel.visible:
		settings_panel.call("close_panel", true)
		return true
	if encyclopedia_panel != null and bool(encyclopedia_panel.call("is_panel_open")):
		encyclopedia_panel.call("close_panel")
		return true
	if current_phase == TitlePhase.ACTION_MENU:
		_return_to_phase_2_from_action_menu()
		return true
	return false


func _is_any_modal_open() -> bool:
	if settings_panel.visible or instructions_overlay.visible:
		return true
	if encyclopedia_panel != null and bool(encyclopedia_panel.call("is_panel_open")):
		return true
	if credits_panel != null and bool(credits_panel.call("is_panel_open")):
		return true
	return false


# --- Phase 1: Intro Animation (~2.2s) ---

func _start_phase_1_intro() -> void:
	current_phase = TitlePhase.INTRO_ANIM
	_tap_prompt_ready = false
	_title_bob_enabled = false

	title_header_box.pivot_offset = title_header_box.size * 0.5
	title_header_anchor.offset_top = _title_base_top + 16.0
	title_header_anchor.offset_bottom = _title_base_top + 240.0

	# Fade-in main BGM cleanly via AudioManager
	AudioManager.play_bgm("gamelan_bgm", 1.2)

	# 0.8s fade-out from boot splash twilight color (#18132b)
	_kill_tween(_intro_fade_tween)
	_intro_fade_tween = create_tween()
	_intro_fade_tween.tween_property(intro_fade_overlay, "modulate:a", 0.0, INTRO_FADE_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_intro_fade_tween.tween_callback(func() -> void:
		if is_instance_valid(intro_fade_overlay):
			intro_fade_overlay.visible = false
	)

	# Title emblem & text fade-in + soft scale (0.92 -> 1.0) finishing around ~2.2s
	_kill_tween(_phase_tween)
	_phase_tween = create_tween()
	_phase_tween.tween_interval(0.35)
	_phase_tween.set_parallel(true)
	_phase_tween.tween_property(title_header_box, "modulate:a", 1.0, INTRO_TITLE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_phase_tween.tween_property(title_header_box, "scale", Vector2(1.0, 1.0), INTRO_TITLE_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_phase_tween.tween_property(title_header_anchor, "offset_top", _title_base_top, INTRO_TITLE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_phase_tween.tween_property(title_header_anchor, "offset_bottom", _title_base_top + 224.0, INTRO_TITLE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_phase_tween.chain().tween_interval(0.45)
	_phase_tween.tween_callback(_enter_phase_2_loading_and_tap)


func _skip_phase_1_to_phase_2() -> void:
	_kill_tween(_intro_fade_tween)
	_kill_tween(_phase_tween)
	intro_fade_overlay.modulate.a = 0.0
	intro_fade_overlay.visible = false
	title_header_box.modulate.a = 1.0
	title_header_box.scale = Vector2(1.0, 1.0)
	title_header_anchor.offset_top = _title_base_top
	title_header_anchor.offset_bottom = _title_base_top + 224.0
	_enter_phase_2_loading_and_tap()


# --- Phase 2: Loading Bar (~0.8s) -> "Tap di mana saja untuk memulai" + Corner Settings ---

func _enter_phase_2_loading_and_tap() -> void:
	if current_phase == TitlePhase.LOADING_AND_TAP:
		return
	current_phase = TitlePhase.LOADING_AND_TAP
	_title_bob_enabled = true
	_tap_prompt_ready = false
	if encyclopedia_panel != null:
		encyclopedia_panel.set("allow_shortcut_toggle", true)

	tap_catcher.visible = true
	tap_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	action_menu_dock.visible = false

	# Reveal top-right Credits ("i") & Settings gear buttons smoothly
	credits_corner_button.visible = true
	settings_corner_button.visible = true
	var gear_tw: Tween = create_tween()
	gear_tw.set_parallel(true)
	gear_tw.tween_property(credits_corner_button, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	gear_tw.tween_property(settings_corner_button, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Show short 0.8s loading progress bar, then cross-fade to "Tap di mana saja untuk memulai"
	bottom_phase2_dock.visible = true
	loading_box.visible = true
	loading_box.modulate.a = 0.0
	loading_bar.value = 0.0
	loading_label.text = "Memuat Aksara Medangkamulan..."
	tap_prompt_label.visible = false
	tap_prompt_label.modulate.a = 0.0

	_kill_tween(_loading_tween)
	_loading_tween = create_tween()
	_loading_tween.tween_property(loading_box, "modulate:a", 1.0, 0.16)
	_loading_tween.parallel().tween_property(loading_bar, "value", 100.0, LOADING_BAR_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_loading_tween.tween_property(loading_box, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD)
	_loading_tween.tween_callback(_show_tap_prompt)


func _show_tap_prompt() -> void:
	if current_phase != TitlePhase.LOADING_AND_TAP:
		return
	loading_box.visible = false
	tap_prompt_label.visible = true
	tap_prompt_label.modulate.a = 0.0
	_prompt_pulse_time = 0.0

	var prompt_tw: Tween = create_tween()
	prompt_tw.tween_property(tap_prompt_label, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	prompt_tw.tween_callback(func() -> void:
		if is_instance_valid(self) and current_phase == TitlePhase.LOADING_AND_TAP:
			_tap_prompt_ready = true
	)


# --- Phase 3: Compact Bottom Action Menu ---

func _enter_phase_3_action_menu() -> void:
	if current_phase == TitlePhase.ACTION_MENU:
		return
	current_phase = TitlePhase.ACTION_MENU
	_tap_prompt_ready = false

	# Soft confirmation SFX via AudioManager
	if not AudioManager.play_sfx("pickup"):
		AudioManager.play_sfx("correct")

	tap_catcher.visible = false
	tap_catcher.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_phase2_dock.visible = false
	tap_prompt_label.visible = false

	_refresh_continue_button()
	action_menu_dock.visible = true
	action_menu_dock.modulate.a = 0.0
	action_menu_dock.offset_bottom = _action_dock_base_bottom + 46.0
	action_menu_dock.offset_top = _action_dock_base_bottom + 46.0 - 138.0

	_kill_tween(_action_tween)
	_action_tween = create_tween()
	_action_tween.set_parallel(true)
	_action_tween.tween_property(action_menu_dock, "modulate:a", 1.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(action_menu_dock, "offset_bottom", _action_dock_base_bottom, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(action_menu_dock, "offset_top", _action_dock_base_bottom - 138.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(self) and is_instance_valid(start_button) and current_phase == TitlePhase.ACTION_MENU and not _is_any_modal_open():
			start_button.grab_focus()
	)


func _return_to_phase_2_from_action_menu() -> void:
	if current_phase != TitlePhase.ACTION_MENU:
		return
	current_phase = TitlePhase.LOADING_AND_TAP
	_tap_prompt_ready = false
	AudioManager.play_sfx("dash")

	_kill_tween(_action_tween)
	_action_tween = create_tween()
	_action_tween.set_parallel(true)
	_action_tween.tween_property(action_menu_dock, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_action_tween.tween_property(action_menu_dock, "offset_bottom", _action_dock_base_bottom + 36.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_action_tween.tween_property(action_menu_dock, "offset_top", _action_dock_base_bottom + 36.0 - 138.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_action_tween.chain().tween_callback(func() -> void:
		if not is_instance_valid(self) or not is_instance_valid(action_menu_dock):
			return
		action_menu_dock.visible = false
		bottom_phase2_dock.visible = true
		loading_box.visible = false
		tap_catcher.visible = true
		tap_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
		_show_tap_prompt()
	)


# --- Tap Catcher (Full-screen mouse & Android touch, never triggered by SettingsCornerButton) ---

func _on_tap_catcher_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			_on_tap_catcher_activated()


func _on_tap_catcher_activated() -> void:
	if _is_any_modal_open():
		return

	# Guard against double-firing when emulate_mouse_from_touch emits both Touch + MouseButton
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_tap_msec < 120:
		return
	_last_tap_msec = now_msec

	if current_phase == TitlePhase.INTRO_ANIM:
		_skip_phase_1_to_phase_2()
	elif current_phase == TitlePhase.LOADING_AND_TAP and _tap_prompt_ready:
		_enter_phase_3_action_menu()


# --- Action & Modal Button Handlers ---

func _refresh_continue_button() -> void:
	var has_save: bool = SaveManager != null and SaveManager.has_valid_save()
	continue_button.disabled = not has_save
	if has_save:
		continue_button.tooltip_text = "Lanjutkan petualangan dari simpanan terakhir"
	else:
		continue_button.tooltip_text = "Belum ada progres tersimpan"


func _on_start_pressed() -> void:
	AudioManager.play_sfx("correct")
	GameManager.start_new_game()
	get_tree().change_scene_to_file(OPENING_CUTSCENE_SCENE_PATH)


func _on_continue_pressed() -> void:
	if SaveManager == null or not SaveManager.has_valid_save():
		_refresh_continue_button()
		return
	AudioManager.play_sfx("correct")
	var ok: bool = GameManager.continue_saved_game()
	if not ok:
		_refresh_continue_button()


func _on_save_recovery_notice(message: String) -> void:
	if recovery_notice_label == null or message.is_empty():
		return
	recovery_notice_label.text = message
	recovery_notice_label.visible = true


func _on_encyclopedia_pressed() -> void:
	AudioManager.play_sfx("pickup")
	if encyclopedia_panel != null and encyclopedia_panel.has_method("open_panel"):
		encyclopedia_panel.call("open_panel", false)


func _on_encyclopedia_closed() -> void:
	if current_phase == TitlePhase.ACTION_MENU:
		encyclopedia_button.grab_focus()


func _on_instructions_pressed() -> void:
	AudioManager.play_sfx("pickup")
	instructions_overlay.visible = true
	close_instructions_button.grab_focus()


func _on_close_instructions_pressed() -> void:
	instructions_overlay.visible = false
	if current_phase == TitlePhase.ACTION_MENU:
		instructions_button.grab_focus()


func _on_settings_pressed() -> void:
	if current_phase == TitlePhase.INTRO_ANIM:
		return
	AudioManager.play_sfx("pickup")
	settings_panel.call("open_panel")


func _on_settings_closed() -> void:
	if current_phase == TitlePhase.ACTION_MENU:
		start_button.grab_focus()
	else:
		settings_corner_button.release_focus()


func _on_credits_pressed() -> void:
	if current_phase == TitlePhase.INTRO_ANIM:
		return
	AudioManager.play_sfx("pickup")
	if credits_panel != null and credits_panel.has_method("open_panel"):
		credits_panel.call("open_panel")


func _on_credits_closed() -> void:
	if current_phase == TitlePhase.ACTION_MENU:
		credits_button.grab_focus()
	else:
		credits_corner_button.release_focus()


func _on_quit_pressed() -> void:
	get_tree().quit()


# --- Responsive Safe Margins & Pixel-Gold Gear Icon ---

func _apply_safe_margins() -> void:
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
	var top_settings_m: float = maxf(SAFE_MARGIN_TOP_SETTINGS, extra_top + 12.0)
	_title_base_top = maxf(SAFE_MARGIN_TOP_TITLE, extra_top + 20.0)
	var bottom_prompt_m: float = maxf(SAFE_MARGIN_BOTTOM_PROMPT, extra_bottom + 24.0)
	_action_dock_base_bottom = -maxf(SAFE_MARGIN_BOTTOM_ACTION, extra_bottom + 14.0)

	if settings_corner_button != null:
		settings_corner_button.offset_left = -(right_m + 58.0)
		settings_corner_button.offset_right = -right_m
		settings_corner_button.offset_top = top_settings_m
		settings_corner_button.offset_bottom = top_settings_m + 58.0

	if credits_corner_button != null:
		var credits_right: float = right_m + 58.0 + 14.0
		credits_corner_button.offset_left = -(credits_right + 58.0)
		credits_corner_button.offset_right = -credits_right
		credits_corner_button.offset_top = top_settings_m
		credits_corner_button.offset_bottom = top_settings_m + 58.0

	if title_header_anchor != null and not _title_bob_enabled:
		title_header_anchor.offset_top = _title_base_top
		title_header_anchor.offset_bottom = _title_base_top + 224.0

	if bottom_phase2_dock != null:
		bottom_phase2_dock.offset_bottom = -bottom_prompt_m
		bottom_phase2_dock.offset_top = -(bottom_prompt_m + 78.0)

	if action_menu_dock != null:
		action_menu_dock.offset_left = left_m
		action_menu_dock.offset_right = -right_m
		if current_phase == TitlePhase.ACTION_MENU:
			action_menu_dock.offset_bottom = _action_dock_base_bottom
			action_menu_dock.offset_top = _action_dock_base_bottom - 138.0


func _setup_settings_gear_icon() -> void:
	if settings_corner_button == null:
		return
	settings_corner_button.icon = _make_pixel_gear_texture()
	settings_corner_button.text = ""
	settings_corner_button.tooltip_text = "Pengaturan Audio & Kontrol"


func _setup_credits_info_icon() -> void:
	if credits_corner_button == null:
		return
	credits_corner_button.icon = _make_pixel_info_texture()
	credits_corner_button.text = ""
	credits_corner_button.tooltip_text = "Kredit & Tim Pengembang"


func _make_pixel_info_texture() -> ImageTexture:
	var s: int = 32
	var img: Image = Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var col_gold: Color = Color(1.0, 0.89, 0.48, 1.0)
	var col_hi: Color = Color(1.0, 0.97, 0.76, 1.0)
	var col_outline: Color = Color(0.16, 0.1, 0.07, 1.0)
	var center: Vector2 = Vector2(15.5, 15.5)

	var mask: PackedByteArray = PackedByteArray()
	mask.resize(s * s)
	for y: int in range(s):
		for x: int in range(s):
			var d: Vector2 = Vector2(float(x), float(y)) - center
			var r: float = d.length()
			# Outer circle ring + crisp pixel letter "i" inside
			var in_ring: bool = (r <= 12.2 and r >= 9.6)
			var in_dot: bool = (x >= 14 and x <= 17 and y >= 8 and y <= 11)
			var in_stem: bool = (x >= 14 and x <= 17 and y >= 14 and y <= 22)
			var in_serif_top: bool = (x >= 12 and x <= 17 and y >= 14 and y <= 15)
			var in_serif_bot: bool = (x >= 12 and x <= 19 and y >= 21 and y <= 22)
			var inside: bool = in_ring or in_dot or in_stem or in_serif_top or in_serif_bot
			mask[y * s + x] = 1 if inside else 0

	for y: int in range(s):
		for x: int in range(s):
			if mask[y * s + x] == 1:
				var is_top_left: bool = (x + y < 30)
				img.set_pixel(x, y, col_hi if is_top_left and y < 14 else col_gold)
			else:
				var adj: bool = false
				for oy: int in range(-1, 2):
					for ox: int in range(-1, 2):
						var nx: int = x + ox
						var ny: int = y + oy
						if nx >= 0 and nx < s and ny >= 0 and ny < s and mask[ny * s + nx] == 1:
							adj = true
							break
					if adj:
						break
				if adj:
					img.set_pixel(x, y, col_outline)

	return ImageTexture.create_from_image(img)


func _make_pixel_gear_texture() -> ImageTexture:
	var s: int = 32
	var img: Image = Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var col_gold: Color = Color(1.0, 0.89, 0.48, 1.0)
	var col_hi: Color = Color(1.0, 0.97, 0.76, 1.0)
	var col_outline: Color = Color(0.16, 0.1, 0.07, 1.0)
	var center: Vector2 = Vector2(15.5, 15.5)

	# 8-tooth crisp pixel gear
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(s * s)
	for y: int in range(s):
		for x: int in range(s):
			var d: Vector2 = Vector2(float(x), float(y)) - center
			var r: float = d.length()
			var ang: float = atan2(d.y, d.x)
			var tooth: float = cos(ang * 8.0)
			var outer_r: float = 12.2 if tooth > 0.35 else 9.3
			var inside: bool = (r <= outer_r and r >= 4.2)
			mask[y * s + x] = 1 if inside else 0

	for y: int in range(s):
		for x: int in range(s):
			if mask[y * s + x] == 1:
				var is_top_left: bool = (x + y < 30)
				img.set_pixel(x, y, col_hi if is_top_left and y < 14 else col_gold)
			else:
				var adj: bool = false
				for oy: int in range(-1, 2):
					for ox: int in range(-1, 2):
						var nx: int = x + ox
						var ny: int = y + oy
						if nx >= 0 and nx < s and ny >= 0 and ny < s and mask[ny * s + nx] == 1:
							adj = true
							break
					if adj:
						break
				if adj:
					img.set_pixel(x, y, col_outline)

	return ImageTexture.create_from_image(img)


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()
