extends CanvasLayer

const MODAL_NODE_NAMES: PackedStringArray = [
	"AksaraPanel",
	"DialoguePanel",
	"SettingsPanel",
	"CreditsPanel",
	"LevelCompletePanel",
	"BossIntroPanel",
	"InfoOverlay",
	"PauseMenu"
]

# Ergonomic Thumb-Arc Layout Constants (16:9 PC & 20:9 Android Landscape)
const LEFT_EDGE_MARGIN: float = 122.0       # 115-130 px from left edge
const LEFT_BOTTOM_MARGIN: float = 92.0      # 85-100 px from bottom edge
const RIGHT_EDGE_MARGIN: float = 108.0      # AKSI: 105-120 px from right edge
const RIGHT_BOTTOM_MARGIN: float = 86.0     # AKSI: 80-95 px from bottom edge

const JOYSTICK_DIAMETER: int = 160          # Outer ring diameter 155-165 px (radius 80)
const JOYSTICK_RADIUS: float = 80.0
const KNOB_DIAMETER: int = 62               # Knob ~62 px
const MAX_KNOB_OFFSET: float = 56.0
const JOYSTICK_DEADZONE: float = 0.15
const JOYSTICK_HIT_RADIUS: float = 112.0

const INTERACT_DIAMETER: int = 100          # Primary AKSI diameter 96-104 px
const DASH_DIAMETER: int = 80               # Secondary DASH diameter 76-82 px
# RightActionAnchor (212x100):
# DASH at (0,2) -> 240px from right, 104px from bottom (within 225-240 & 95-110);
# AKSI at (112,0) -> 108px from right, 86px from bottom (within 105-120 & 80-95);
# Clear edge-to-edge gap = 32.3 px (within 30-36 px)!
const RIGHT_ANCHOR_SIZE: Vector2 = Vector2(212.0, 100.0)

const REST_ALPHA: float = 0.75
const PRESSED_ALPHA: float = 1.0
const PRESSED_SCALE: Vector2 = Vector2(0.92, 0.92)
const MOVE_ACTIONS: PackedStringArray = ["move_left", "move_right", "move_up", "move_down"]

@onready var root_control: Control = $RootControl
@onready var left_pad_anchor: Control = $RootControl/LeftPadAnchor
@onready var joystick_base: TextureRect = $RootControl/LeftPadAnchor/JoystickBase
@onready var joystick_knob: TextureRect = $RootControl/LeftPadAnchor/JoystickKnob
@onready var right_action_anchor: Control = $RootControl/RightActionAnchor
@onready var dash_button: TextureRect = $RootControl/RightActionAnchor/DashButton
@onready var interact_button: TextureRect = $RootControl/RightActionAnchor/InteractButton

var _manual_visible: bool = true
var _popup_hidden: bool = false
var _tracked_modals: Array[Control] = []

var _joy_tex_base: ImageTexture = null
var _joy_tex_knob_idle: ImageTexture = null
var _joy_tex_knob_active: ImageTexture = null
var _aksi_tex_normal: ImageTexture = null
var _aksi_tex_pressed: ImageTexture = null
var _dash_tex_normal: ImageTexture = null
var _dash_tex_pressed: ImageTexture = null

# Multi-touch independent trackers (-1 = released, -2 = PC mouse simulation)
var _joy_touch_index: int = -1
var _aksi_touch_index: int = -1
var _dash_touch_index: int = -1
var _joy_vector: Vector2 = Vector2.ZERO
var _joy_owned_actions: Dictionary = {}
var _popup_check_timer: float = 0.0
const POPUP_CHECK_INTERVAL: float = 0.10


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_procedural_textures()
	_reset_visual_states()

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
	_update_responsive_margins()

	if AudioManager != null and not AudioManager.mobile_controls_changed.is_connected(_on_mobile_controls_setting_changed):
		AudioManager.mobile_controls_changed.connect(_on_mobile_controls_setting_changed)
	call_deferred("_cache_scene_modals")
	set_process(AudioManager != null and AudioManager.show_mobile_controls)
	_apply_visibility()


func _exit_tree() -> void:
	_release_all_controls()
	if AudioManager != null and AudioManager.mobile_controls_changed.is_connected(_on_mobile_controls_setting_changed):
		AudioManager.mobile_controls_changed.disconnect(_on_mobile_controls_setting_changed)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.disconnect(_on_viewport_size_changed)


func _process(delta: float) -> void:
	if AudioManager == null or not AudioManager.show_mobile_controls:
		if visible:
			_apply_visibility()
		set_process(false)
		return

	_popup_check_timer += delta
	if _popup_check_timer >= POPUP_CHECK_INTERVAL:
		_popup_check_timer = 0.0
		var blocked: bool = _is_any_blocking_popup_open()
		if blocked != _popup_hidden:
			_popup_hidden = blocked
			_apply_visibility()

	# Smooth spring-back of joystick knob when released
	if _joy_touch_index == -1 and joystick_knob != null:
		var rest_pos: Vector2 = _get_knob_rest_local_pos()
		if joystick_knob.position.distance_squared_to(rest_pos) > 0.25:
			joystick_knob.position = joystick_knob.position.lerp(rest_pos, minf(1.0, delta * 20.0))
		else:
			joystick_knob.position = rest_pos


func _input(event: InputEvent) -> void:
	if not visible or not root_control.visible:
		return

	# 1. Real Touchscreen Multi-Touch (Android / iOS / Touch Laptop)
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		var pos: Vector2 = _to_canvas_pos(touch.position)
		if touch.pressed:
			if _try_begin_control_press(touch.index, pos):
				get_viewport().set_input_as_handled()
		else:
			if _try_end_control_press(touch.index):
				get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _joy_touch_index:
			_update_joystick_from_pos(_to_canvas_pos(drag.position))
			get_viewport().set_input_as_handled()
		return

	# 2. PC Mouse Testing Simulation (ignore synthetic emulated mouse events from touchscreens)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var pos: Vector2 = _to_canvas_pos(mb.position)
		if mb.pressed:
			if _try_begin_control_press(-2, pos):
				get_viewport().set_input_as_handled()
		else:
			if _try_end_control_press(-2):
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if _joy_touch_index == -2:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			if mm.device == InputEvent.DEVICE_ID_EMULATION:
				return
			_update_joystick_from_pos(_to_canvas_pos(mm.position))
			get_viewport().set_input_as_handled()


func get_virtual_move_vector() -> Vector2:
	return _joy_vector


func set_controls_visible(state: bool) -> void:
	_manual_visible = state
	_apply_visibility()


func refresh_modal_cache() -> void:
	_cache_scene_modals()
	_popup_hidden = _is_any_blocking_popup_open()
	_apply_visibility()


func sync_popup_visibility() -> void:
	var blocked: bool = _is_any_blocking_popup_open()
	if blocked != _popup_hidden:
		_popup_hidden = blocked
		_apply_visibility()


func _on_mobile_controls_setting_changed(enabled: bool) -> void:
	set_process(enabled)
	_popup_check_timer = 0.0
	_popup_hidden = _is_any_blocking_popup_open()
	_apply_visibility()


func _on_viewport_size_changed() -> void:
	_update_responsive_margins()


func _update_responsive_margins() -> void:
	var extra_left: float = 0.0
	var extra_right: float = 0.0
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
			extra_bottom = clampf(float(win_size.y - safe_rect.end.y) * scale_y, 0.0, 48.0)

	var left_m: float = maxf(LEFT_EDGE_MARGIN, extra_left + 72.0)
	var left_bottom_m: float = maxf(LEFT_BOTTOM_MARGIN, extra_bottom + 62.0)
	var right_m: float = maxf(RIGHT_EDGE_MARGIN, extra_right + 68.0)
	var right_bottom_m: float = maxf(RIGHT_BOTTOM_MARGIN, extra_bottom + 56.0)

	if left_pad_anchor != null:
		left_pad_anchor.offset_left = left_m
		left_pad_anchor.offset_right = left_m + float(JOYSTICK_DIAMETER)
		left_pad_anchor.offset_top = -(left_bottom_m + float(JOYSTICK_DIAMETER))
		left_pad_anchor.offset_bottom = -left_bottom_m

	if right_action_anchor != null:
		right_action_anchor.offset_left = -(right_m + RIGHT_ANCHOR_SIZE.x)
		right_action_anchor.offset_right = -right_m
		right_action_anchor.offset_top = -(right_bottom_m + RIGHT_ANCHOR_SIZE.y)
		right_action_anchor.offset_bottom = -right_bottom_m


func _apply_visibility() -> void:
	var should_show: bool = AudioManager.show_mobile_controls and _manual_visible and not _popup_hidden
	if not should_show:
		_release_all_controls()
	visible = should_show
	if root_control != null:
		root_control.visible = should_show


# --- Touch / Mouse Hit-Testing & Virtual Input Handling ---

func _to_canvas_pos(screen_pos: Vector2) -> Vector2:
	return root_control.get_global_transform_with_canvas().affine_inverse() * screen_pos


func _try_begin_control_press(pointer_id: int, canvas_pos: Vector2) -> bool:
	# Check AKSI first (primary right thumb button)
	if _aksi_touch_index == -1 and _is_point_in_circle_control(interact_button, canvas_pos, 1.12):
		_aksi_touch_index = pointer_id
		_set_action_button_visual(interact_button, _aksi_tex_pressed, true)
		_send_action_event("interact", true)
		return true

	# Check DASH (curved left-top of AKSI)
	if _dash_touch_index == -1 and _is_point_in_circle_control(dash_button, canvas_pos, 1.12):
		_dash_touch_index = pointer_id
		_set_action_button_visual(dash_button, _dash_tex_pressed, true)
		_send_action_event("dash", true)
		return true

	# Check Left Virtual Joystick (generous hit radius around ring center)
	if _joy_touch_index == -1:
		var joy_center: Vector2 = _get_joystick_center_canvas()
		if canvas_pos.distance_to(joy_center) <= JOYSTICK_HIT_RADIUS:
			_joy_touch_index = pointer_id
			_set_joystick_active_visual(true)
			_update_joystick_from_pos(canvas_pos)
			return true

	return false


func _try_end_control_press(pointer_id: int) -> bool:
	var handled: bool = false
	if _joy_touch_index == pointer_id:
		_joy_touch_index = -1
		_joy_vector = Vector2.ZERO
		_release_joystick_owned_actions()
		_set_joystick_active_visual(false)
		handled = true

	if _aksi_touch_index == pointer_id:
		_aksi_touch_index = -1
		_set_action_button_visual(interact_button, _aksi_tex_normal, false)
		_send_action_event("interact", false)
		handled = true

	if _dash_touch_index == pointer_id:
		_dash_touch_index = -1
		_set_action_button_visual(dash_button, _dash_tex_normal, false)
		_send_action_event("dash", false)
		handled = true

	return handled


func _update_joystick_from_pos(canvas_pos: Vector2) -> void:
	var center: Vector2 = _get_joystick_center_canvas()
	var raw_offset: Vector2 = canvas_pos - center
	var clamped_offset: Vector2 = raw_offset.limit_length(MAX_KNOB_OFFSET)

	if joystick_knob != null:
		joystick_knob.position = _get_knob_rest_local_pos() + clamped_offset

	var normalized_mag: float = clamped_offset.length() / MAX_KNOB_OFFSET
	if normalized_mag < JOYSTICK_DEADZONE:
		_joy_vector = Vector2.ZERO
	else:
		var scaled_mag: float = clampf((normalized_mag - JOYSTICK_DEADZONE) / (1.0 - JOYSTICK_DEADZONE), 0.0, 1.0)
		_joy_vector = clamped_offset.normalized() * scaled_mag

	_sync_joystick_actions()


func _sync_joystick_actions() -> void:
	var strengths: Dictionary = {
		"move_left": clampf(-_joy_vector.x, 0.0, 1.0),
		"move_right": clampf(_joy_vector.x, 0.0, 1.0),
		"move_up": clampf(-_joy_vector.y, 0.0, 1.0),
		"move_down": clampf(_joy_vector.y, 0.0, 1.0)
	}
	for act: String in MOVE_ACTIONS:
		var s: float = float(strengths[act])
		if s > 0.01:
			Input.action_press(act, s)
			_joy_owned_actions[act] = true
		elif bool(_joy_owned_actions.get(act, false)):
			Input.action_release(act)
			_joy_owned_actions.erase(act)


func _release_joystick_owned_actions() -> void:
	for act: String in MOVE_ACTIONS:
		if bool(_joy_owned_actions.get(act, false)):
			Input.action_release(act)
	_joy_owned_actions.clear()


func _release_all_controls() -> void:
	_joy_touch_index = -1
	_joy_vector = Vector2.ZERO
	_release_joystick_owned_actions()

	if _aksi_touch_index != -1:
		_aksi_touch_index = -1
		_send_action_event("interact", false)
	if _dash_touch_index != -1:
		_dash_touch_index = -1
		_send_action_event("dash", false)

	_reset_visual_states()


func _get_joystick_center_canvas() -> Vector2:
	if left_pad_anchor == null:
		return Vector2.ZERO
	return left_pad_anchor.get_global_rect().position + left_pad_anchor.size * 0.5


func _get_knob_rest_local_pos() -> Vector2:
	var rest_offset: float = (float(JOYSTICK_DIAMETER) - float(KNOB_DIAMETER)) * 0.5
	return Vector2(rest_offset, rest_offset)


func _is_point_in_circle_control(ctrl: Control, canvas_pos: Vector2, radius_mult: float = 1.0) -> bool:
	if ctrl == null or not ctrl.visible:
		return false
	var rect: Rect2 = ctrl.get_global_rect()
	var center: Vector2 = rect.position + rect.size * 0.5
	var radius: float = minf(rect.size.x, rect.size.y) * 0.5 * radius_mult
	return canvas_pos.distance_to(center) <= radius


func _send_action_event(action_name: String, pressed: bool) -> void:
	if action_name.is_empty():
		return
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action_name
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)


# --- Visual Feedback (Rest Alpha 0.75 -> Pressed Alpha 1.0 & Scale 0.92) ---

func _reset_visual_states() -> void:
	if joystick_base != null:
		joystick_base.modulate = Color(1.0, 1.0, 1.0, REST_ALPHA)
	if joystick_knob != null:
		joystick_knob.texture = _joy_tex_knob_idle
		joystick_knob.position = _get_knob_rest_local_pos()
		joystick_knob.scale = Vector2.ONE
		joystick_knob.modulate = Color(1.0, 1.0, 1.0, REST_ALPHA)
	if interact_button != null:
		interact_button.texture = _aksi_tex_normal
		interact_button.scale = Vector2.ONE
		interact_button.modulate = Color(1.0, 1.0, 1.0, REST_ALPHA)
	if dash_button != null:
		dash_button.texture = _dash_tex_normal
		dash_button.scale = Vector2.ONE
		dash_button.modulate = Color(1.0, 1.0, 1.0, REST_ALPHA)


func _set_joystick_active_visual(active: bool) -> void:
	var target_alpha: float = PRESSED_ALPHA if active else REST_ALPHA
	var target_scale: Vector2 = Vector2(0.94, 0.94) if active else Vector2.ONE
	if joystick_base != null:
		var tw_b: Tween = create_tween()
		tw_b.tween_property(joystick_base, "modulate:a", target_alpha, 0.08)
	if joystick_knob != null:
		joystick_knob.texture = _joy_tex_knob_active if active else _joy_tex_knob_idle
		var tw_k: Tween = create_tween()
		tw_k.set_parallel(true)
		tw_k.tween_property(joystick_knob, "modulate:a", target_alpha, 0.08)
		tw_k.tween_property(joystick_knob, "scale", target_scale, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_action_button_visual(btn: TextureRect, tex: ImageTexture, pressed: bool) -> void:
	if btn == null:
		return
	btn.texture = tex
	var target_alpha: float = PRESSED_ALPHA if pressed else REST_ALPHA
	var target_scale: Vector2 = PRESSED_SCALE if pressed else Vector2.ONE
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(btn, "modulate:a", target_alpha, 0.07)
	tw.tween_property(btn, "scale", target_scale, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _setup_procedural_textures() -> void:
	_joy_tex_base = _create_circle_texture(
		JOYSTICK_DIAMETER,
		Color(0.14, 0.09, 0.05, 0.42),
		Color(0.94, 0.78, 0.36, 0.78),
		Color(1.0, 0.92, 0.64, 0.22),
		3.0
	)
	_joy_tex_knob_idle = _create_circle_texture(
		KNOB_DIAMETER,
		Color(0.32, 0.21, 0.10, 0.84),
		Color(0.98, 0.84, 0.42, 0.96),
		Color(1.0, 0.96, 0.74, 0.36),
		3.0
	)
	_joy_tex_knob_active = _create_circle_texture(
		KNOB_DIAMETER,
		Color(0.62, 0.43, 0.16, 0.95),
		Color(1.0, 0.95, 0.66, 1.0),
		Color(1.0, 0.99, 0.85, 0.5),
		3.5
	)

	_aksi_tex_normal = _create_circle_texture(
		INTERACT_DIAMETER,
		Color(0.32, 0.2, 0.09, 0.84),
		Color(0.98, 0.82, 0.36, 0.95),
		Color(1.0, 0.94, 0.68, 0.32),
		3.5
	)
	_aksi_tex_pressed = _create_circle_texture(
		INTERACT_DIAMETER,
		Color(0.68, 0.48, 0.16, 0.96),
		Color(1.0, 0.96, 0.7, 1.0),
		Color(1.0, 0.99, 0.86, 0.5),
		4.0
	)

	_dash_tex_normal = _create_circle_texture(
		DASH_DIAMETER,
		Color(0.14, 0.23, 0.28, 0.84),
		Color(0.74, 0.9, 0.84, 0.94),
		Color(0.86, 0.96, 1.0, 0.28),
		3.0
	)
	_dash_tex_pressed = _create_circle_texture(
		DASH_DIAMETER,
		Color(0.24, 0.52, 0.6, 0.96),
		Color(0.92, 0.99, 1.0, 1.0),
		Color(0.96, 1.0, 1.0, 0.48),
		3.5
	)

	joystick_base.texture = _joy_tex_base
	joystick_knob.texture = _joy_tex_knob_idle
	interact_button.texture = _aksi_tex_normal
	dash_button.texture = _dash_tex_normal


func _create_circle_texture(
	diameter: int,
	fill_color: Color,
	border_color: Color,
	inner_ring_color: Color,
	border_width: float = 3.0
) -> ImageTexture:
	var img: Image = Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var center: float = float(diameter - 1) * 0.5
	var radius: float = float(diameter) * 0.5 - 1.0
	var inner_border_r: float = radius - border_width
	var highlight_outer_r: float = inner_border_r - 1.5
	var highlight_inner_r: float = highlight_outer_r - 2.0

	for y: int in range(diameter):
		var dy: float = float(y) - center
		var v_grad: float = lerpf(0.07, -0.07, float(y) / float(maxi(1, diameter - 1)))
		for x: int in range(diameter):
			var dx: float = float(x) - center
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > radius + 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue

			var edge_alpha: float = clampf(radius + 0.75 - dist, 0.0, 1.0)
			var col: Color
			if dist >= inner_border_r:
				col = border_color
				col.a *= edge_alpha
			elif dist >= highlight_inner_r and dist <= highlight_outer_r:
				col = Color(
					clampf(fill_color.r + inner_ring_color.r * inner_ring_color.a, 0.0, 1.0),
					clampf(fill_color.g + inner_ring_color.g * inner_ring_color.a, 0.0, 1.0),
					clampf(fill_color.b + inner_ring_color.b * inner_ring_color.a, 0.0, 1.0),
					clampf(fill_color.a + inner_ring_color.a * 0.45, 0.0, 1.0)
				)
			else:
				col = Color(
					clampf(fill_color.r + v_grad, 0.0, 1.0),
					clampf(fill_color.g + v_grad, 0.0, 1.0),
					clampf(fill_color.b + v_grad, 0.0, 1.0),
					fill_color.a
				)
			img.set_pixel(x, y, col)

	return ImageTexture.create_from_image(img)


# --- Modal Auto-Hide Tracking ---

func _cache_scene_modals() -> void:
	_tracked_modals.clear()
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		return
	_collect_modals_recursive(scene_root)


func _collect_modals_recursive(node: Node) -> void:
	if node == self:
		return
	if node is Control:
		var ctrl: Control = node as Control
		if MODAL_NODE_NAMES.has(ctrl.name):
			_tracked_modals.append(ctrl)
		elif ctrl.name == "RootControl" and ctrl.get_parent() != null and (
			ctrl.get_parent().name == "GameOverPanel"
			or ctrl.get_parent().name == "PauseMenu"
			or ctrl.get_parent().name == "EncyclopediaPanel"
			or ctrl.get_parent().name == "InventoryPanel"
			or ctrl.get_parent().name == "CreditsPanel"
		):
			_tracked_modals.append(ctrl)
	for child: Node in node.get_children():
		_collect_modals_recursive(child)


func _is_any_blocking_popup_open() -> bool:
	if get_tree() != null and get_tree().paused:
		return true
	for modal: Control in _tracked_modals:
		if is_instance_valid(modal) and modal.visible:
			return true
	return false
