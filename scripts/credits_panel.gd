extends CanvasLayer

signal panel_opened()
signal panel_closed()

const AUTO_SCROLL_SPEED: float = 35.0
const INITIAL_START_DELAY: float = 0.85
const MANUAL_PAUSE_DURATION: float = 3.2
const BOTTOM_HOLD_DURATION: float = 2.6
const SAFE_MARGIN_TOP: float = 28.0
const SAFE_MARGIN_RIGHT: float = 28.0
const CLOSE_BTN_WIDTH: float = 140.0
const CLOSE_BTN_HEIGHT: float = 52.0

@onready var root_control: Control = $RootControl
@onready var backdrop: ColorRect = $RootControl/Backdrop
@onready var credits_box: PanelContainer = $RootControl/CenterContainer/CreditsBox
@onready var credits_scroll: ScrollContainer = $RootControl/CenterContainer/CreditsBox/MarginContainer/VBoxContainer/ScrollWell/CreditsScroll
@onready var scroll_hint_label: Label = $RootControl/CenterContainer/CreditsBox/MarginContainer/VBoxContainer/ScrollHintLabel
@onready var close_button: Button = $RootControl/CloseButton

var _scroll_f: float = 0.0
var _start_delay_timer: float = 0.0
var _manual_pause_timer: float = 0.0
var _bottom_hold_timer: float = 0.0
var _is_pointer_holding: bool = false
var _is_auto_step: bool = false
var _last_hint_state: int = -1
var _fade_tween: Tween = null
var _reset_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_control.visible = false
	root_control.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	close_button.mouse_filter = Control.MOUSE_FILTER_STOP

	close_button.pressed.connect(_on_close_button_pressed)
	credits_scroll.gui_input.connect(_on_scroll_gui_input)
	credits_scroll.scroll_started.connect(_on_scroll_started)
	credits_scroll.scroll_ended.connect(_on_scroll_ended)

	var vbar: VScrollBar = credits_scroll.get_v_scroll_bar()
	if vbar != null:
		vbar.value_changed.connect(_on_vbar_value_changed)

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_margins):
		vp.size_changed.connect(_apply_safe_margins)
	set_process(false)
	_apply_safe_margins()


func _exit_tree() -> void:
	_kill_tween(_fade_tween)
	_kill_tween(_reset_tween)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_apply_safe_margins):
		vp.size_changed.disconnect(_apply_safe_margins)


func _notification(what: int) -> void:
	# Only handle Android Back internally when running standalone; MainMenu & VictoryScreen own their Back stack.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and root_control != null and root_control.visible:
		if get_tree() != null and get_parent() == get_tree().root:
			close_panel(true)


func _unhandled_input(event: InputEvent) -> void:
	if root_control == null or not root_control.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close_panel(true)


func _process(delta: float) -> void:
	if root_control == null or not root_control.visible:
		return
	if _reset_tween != null and _reset_tween.is_valid():
		return

	var dt: float = minf(delta, 0.05)

	if _is_pointer_holding:
		_sync_scroll_accumulator()
		_update_hint_text(true)
		return

	if _manual_pause_timer > 0.0:
		_manual_pause_timer = maxf(0.0, _manual_pause_timer - dt)
		_sync_scroll_accumulator()
		_update_hint_text(true)
		return

	if _start_delay_timer > 0.0:
		_start_delay_timer = maxf(0.0, _start_delay_timer - dt)
		_update_hint_text(false)
		return

	var max_scroll: float = _get_max_scroll()
	if max_scroll <= 1.0:
		_update_hint_text(false)
		return

	_update_hint_text(false)

	if _scroll_f >= max_scroll - 0.5:
		_bottom_hold_timer += dt
		if _bottom_hold_timer >= BOTTOM_HOLD_DURATION:
			_bottom_hold_timer = 0.0
			_smooth_reset_to_top()
		return

	_bottom_hold_timer = 0.0
	_scroll_f = minf(_scroll_f + AUTO_SCROLL_SPEED * dt, max_scroll)
	_apply_auto_scroll(_scroll_f)


func is_panel_open() -> bool:
	return root_control != null and root_control.visible


func open_panel() -> void:
	if root_control == null:
		return
	if root_control.visible:
		return

	_kill_tween(_fade_tween)
	_kill_tween(_reset_tween)

	_scroll_f = 0.0
	_start_delay_timer = INITIAL_START_DELAY
	_manual_pause_timer = 0.0
	_bottom_hold_timer = 0.0
	_is_pointer_holding = false

	_apply_safe_margins()
	root_control.visible = true
	root_control.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_apply_auto_scroll(0.0)
	call_deferred("_apply_auto_scroll", 0.0)
	_last_hint_state = -1
	_update_hint_text(false)
	set_process(true)

	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(root_control, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	close_button.grab_focus()
	panel_opened.emit()


func close_panel(play_sfx: bool = true) -> void:
	if root_control == null or not root_control.visible:
		return

	_kill_tween(_fade_tween)
	_kill_tween(_reset_tween)
	_is_pointer_holding = false

	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("pickup")

	root_control.visible = false
	set_process(false)
	panel_closed.emit()


func pause_auto_scroll(duration: float = MANUAL_PAUSE_DURATION) -> void:
	_kill_tween(_reset_tween)
	_manual_pause_timer = maxf(_manual_pause_timer, duration)
	_bottom_hold_timer = 0.0
	_sync_scroll_accumulator()
	_update_hint_text(true)


func _on_close_button_pressed() -> void:
	close_panel(true)


func _on_scroll_started() -> void:
	pause_auto_scroll(MANUAL_PAUSE_DURATION)


func _on_scroll_ended() -> void:
	_is_pointer_holding = false
	pause_auto_scroll(MANUAL_PAUSE_DURATION)


func _on_vbar_value_changed(new_val: float) -> void:
	if _is_auto_step:
		return
	_kill_tween(_reset_tween)
	_scroll_f = new_val
	_manual_pause_timer = MANUAL_PAUSE_DURATION
	_bottom_hold_timer = 0.0
	_update_hint_text(true)


func _on_scroll_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		_is_pointer_holding = touch.pressed
		pause_auto_scroll(MANUAL_PAUSE_DURATION)
	elif event is InputEventScreenDrag:
		_is_pointer_holding = true
		pause_auto_scroll(MANUAL_PAUSE_DURATION)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			pause_auto_scroll(MANUAL_PAUSE_DURATION)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_is_pointer_holding = mb.pressed
			pause_auto_scroll(MANUAL_PAUSE_DURATION)
	elif event is InputEventPanGesture:
		pause_auto_scroll(MANUAL_PAUSE_DURATION)


func _smooth_reset_to_top() -> void:
	_kill_tween(_reset_tween)
	_reset_tween = create_tween()
	_reset_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_reset_tween.tween_method(_apply_auto_scroll, _scroll_f, 0.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_reset_tween.tween_callback(func() -> void:
		if not is_instance_valid(self):
			return
		_scroll_f = 0.0
		_start_delay_timer = INITIAL_START_DELAY
	)


func _apply_auto_scroll(target_val: float) -> void:
	if credits_scroll == null:
		return
	_is_auto_step = true
	_scroll_f = target_val
	credits_scroll.scroll_vertical = int(round(target_val))
	_is_auto_step = false


func _sync_scroll_accumulator() -> void:
	if credits_scroll != null:
		_scroll_f = float(credits_scroll.scroll_vertical)


func _get_max_scroll() -> float:
	if credits_scroll == null:
		return 0.0
	var vbar: VScrollBar = credits_scroll.get_v_scroll_bar()
	if vbar == null:
		return 0.0
	return maxf(0.0, vbar.max_value - vbar.page)


func _update_hint_text(is_paused_manual: bool) -> void:
	if scroll_hint_label == null:
		return
	var next_state: int = 1 if is_paused_manual else 0
	if next_state == _last_hint_state:
		return
	_last_hint_state = next_state
	if is_paused_manual:
		scroll_hint_label.text = "Gulir manual aktif (jeda otomatis sebentar)  •  Geser layar / Scroll mouse  •  Esc / Tutup"
	else:
		scroll_hint_label.text = "Gulir otomatis aktif  •  Sentuh & geser atau scroll mouse untuk membaca manual  •  Esc / Tutup"


func _apply_safe_margins() -> void:
	var extra_right: float = 0.0
	var extra_top: float = 0.0

	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		var win_size: Vector2i = DisplayServer.window_get_size()
		var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
		var vp: Viewport = get_viewport()
		var vp_rect: Rect2 = vp.get_visible_rect() if vp != null else Rect2()
		if win_size.x > 0 and win_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0 and vp_rect.size.x > 0.0 and vp_rect.size.y > 0.0:
			var scale_x: float = vp_rect.size.x / float(win_size.x)
			var scale_y: float = vp_rect.size.y / float(win_size.y)
			extra_right = clampf(float(win_size.x - safe_rect.end.x) * scale_x, 0.0, 72.0)
			extra_top = clampf(float(safe_rect.position.y) * scale_y, 0.0, 48.0)

	var right_m: float = maxf(SAFE_MARGIN_RIGHT, extra_right + 12.0)
	var top_m: float = maxf(SAFE_MARGIN_TOP, extra_top + 12.0)

	if close_button != null:
		close_button.offset_left = -(right_m + CLOSE_BTN_WIDTH)
		close_button.offset_right = -right_m
		close_button.offset_top = top_m
		close_button.offset_bottom = top_m + CLOSE_BTN_HEIGHT

	if credits_box != null:
		var vp2: Viewport = get_viewport()
		var vp_size: Vector2 = vp2.get_visible_rect().size if vp2 != null else Vector2(1280.0, 720.0)
		var target_w: float = clampf(vp_size.x - 420.0, 740.0, 860.0)
		var target_h: float = clampf(vp_size.y - 112.0, 520.0, 616.0)
		credits_box.custom_minimum_size = Vector2(target_w, target_h)


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()
