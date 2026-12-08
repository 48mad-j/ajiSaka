extends CanvasLayer

const MODAL_NODE_NAMES: PackedStringArray = [
	"AksaraPanel",
	"DialoguePanel",
	"SettingsPanel",
	"LevelCompletePanel",
	"BossIntroPanel",
	"InfoOverlay"
]

const DPAD_DIAMETER: int = 76
const DPAD_BASE_DIAMETER: int = 236
const INTERACT_DIAMETER: int = 104
const DASH_DIAMETER: int = 86
const BASE_EDGE_MARGIN: float = 36.0
const RIGHT_ANCHOR_SIZE: Vector2 = Vector2(236.0, 200.0)

@onready var root_control: Control = $RootControl
@onready var left_pad_anchor: Control = $RootControl/LeftPadAnchor
@onready var right_action_anchor: Control = $RootControl/RightActionAnchor
@onready var dpad_base_ring: TextureRect = $RootControl/LeftPadAnchor/DPadBaseRing
@onready var up_button: TouchScreenButton = $RootControl/LeftPadAnchor/UpButton
@onready var down_button: TouchScreenButton = $RootControl/LeftPadAnchor/DownButton
@onready var left_button: TouchScreenButton = $RootControl/LeftPadAnchor/LeftButton
@onready var right_button: TouchScreenButton = $RootControl/LeftPadAnchor/RightButton
@onready var interact_button: TouchScreenButton = $RootControl/RightActionAnchor/InteractButton
@onready var dash_button: TouchScreenButton = $RootControl/RightActionAnchor/DashButton

var _manual_visible: bool = true
var _popup_hidden: bool = false
var _dpad_buttons: Array[TouchScreenButton] = []
var _all_buttons: Array[TouchScreenButton] = []
var _tracked_modals: Array[Control] = []

var _mouse_dragging: bool = false
var _mouse_active_dpad_action: String = ""
var _mouse_active_button_action: String = ""
var _mouse_pressed_button: TouchScreenButton = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dpad_buttons = [up_button, down_button, left_button, right_button]
	_all_buttons = [up_button, down_button, left_button, right_button, interact_button, dash_button]

	_setup_procedural_textures()
	_configure_touch_buttons()

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
	_update_responsive_margins()

	GameManager.mobile_controls_changed.connect(_on_mobile_controls_setting_changed)
	call_deferred("_cache_scene_modals")
	_apply_visibility()


func _exit_tree() -> void:
	_release_mouse_actions()


func _process(_delta: float) -> void:
	if not GameManager.show_mobile_controls:
		if visible:
			_apply_visibility()
		return

	var blocked: bool = _is_any_blocking_popup_open()
	if blocked != _popup_hidden:
		_popup_hidden = blocked
		_apply_visibility()


func _input(event: InputEvent) -> void:
	if not visible or not root_control.visible:
		return
	# Native TouchScreenButton handles real touchscreens and Emulate Touch From Mouse.
	# On PC without Emulate Touch From Mouse, provide click/drag simulation so users
	# can test D-Pad (with passby slide), AKSI, and DASH directly with a mouse.
	if DisplayServer.is_touchscreen_available():
		return
	if bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false)):
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			var hit_btn: TouchScreenButton = _find_button_at_point(mb.position)
			if hit_btn != null:
				_mouse_dragging = true
				_press_mouse_button(hit_btn)
				get_viewport().set_input_as_handled()
		else:
			if _mouse_dragging:
				_mouse_dragging = false
				_release_mouse_actions()
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _mouse_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if not _mouse_active_dpad_action.is_empty():
			var hovered_dpad: TouchScreenButton = _find_dpad_button_at_point(mm.position)
			if hovered_dpad != null and hovered_dpad.action != _mouse_active_dpad_action:
				_press_mouse_button(hovered_dpad)
			elif hovered_dpad == null:
				_release_mouse_actions()
				_mouse_dragging = true
			get_viewport().set_input_as_handled()


func set_controls_visible(state: bool) -> void:
	_manual_visible = state
	_apply_visibility()


func refresh_modal_cache() -> void:
	_cache_scene_modals()
	_popup_hidden = _is_any_blocking_popup_open()
	_apply_visibility()


func _on_mobile_controls_setting_changed(_enabled: bool) -> void:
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

	var left_m: float = maxf(BASE_EDGE_MARGIN, extra_left + 16.0)
	var right_m: float = maxf(BASE_EDGE_MARGIN, extra_right + 16.0)
	var bottom_m: float = maxf(BASE_EDGE_MARGIN, extra_bottom + 14.0)

	if left_pad_anchor != null:
		left_pad_anchor.offset_left = left_m
		left_pad_anchor.offset_right = left_m + float(DPAD_BASE_DIAMETER)
		left_pad_anchor.offset_top = -(bottom_m + float(DPAD_BASE_DIAMETER))
		left_pad_anchor.offset_bottom = -bottom_m

	if right_action_anchor != null:
		right_action_anchor.offset_left = -(right_m + RIGHT_ANCHOR_SIZE.x)
		right_action_anchor.offset_right = -right_m
		right_action_anchor.offset_top = -(bottom_m + RIGHT_ANCHOR_SIZE.y)
		right_action_anchor.offset_bottom = -bottom_m


func _apply_visibility() -> void:
	var should_show: bool = GameManager.show_mobile_controls and _manual_visible and not _popup_hidden
	if not should_show:
		_release_mouse_actions()
		_release_all_virtual_actions()
	visible = should_show
	if root_control != null:
		root_control.visible = should_show


func _setup_procedural_textures() -> void:
	dpad_base_ring.texture = _create_circle_texture(
		DPAD_BASE_DIAMETER,
		Color(0.14, 0.09, 0.05, 0.28),
		Color(0.9, 0.74, 0.34, 0.44),
		Color(1.0, 0.9, 0.62, 0.14),
		3.0
	)

	var dpad_normal: ImageTexture = _create_circle_texture(
		DPAD_DIAMETER,
		Color(0.22, 0.14, 0.08, 0.58),
		Color(0.95, 0.78, 0.36, 0.8),
		Color(1.0, 0.92, 0.64, 0.25),
		3.0
	)
	var dpad_pressed: ImageTexture = _create_circle_texture(
		DPAD_DIAMETER,
		Color(0.56, 0.39, 0.14, 0.88),
		Color(1.0, 0.94, 0.6, 0.98),
		Color(1.0, 0.98, 0.82, 0.42),
		3.5
	)
	for btn: TouchScreenButton in _dpad_buttons:
		btn.texture_normal = dpad_normal
		btn.texture_pressed = dpad_pressed

	interact_button.texture_normal = _create_circle_texture(
		INTERACT_DIAMETER,
		Color(0.32, 0.2, 0.09, 0.64),
		Color(0.98, 0.82, 0.36, 0.88),
		Color(1.0, 0.94, 0.68, 0.3),
		3.5
	)
	interact_button.texture_pressed = _create_circle_texture(
		INTERACT_DIAMETER,
		Color(0.68, 0.48, 0.16, 0.92),
		Color(1.0, 0.96, 0.7, 1.0),
		Color(1.0, 0.99, 0.86, 0.48),
		4.0
	)

	dash_button.texture_normal = _create_circle_texture(
		DASH_DIAMETER,
		Color(0.16, 0.22, 0.26, 0.64),
		Color(0.76, 0.88, 0.78, 0.86),
		Color(0.86, 0.96, 1.0, 0.26),
		3.0
	)
	dash_button.texture_pressed = _create_circle_texture(
		DASH_DIAMETER,
		Color(0.28, 0.5, 0.58, 0.92),
		Color(0.9, 0.98, 1.0, 1.0),
		Color(0.95, 1.0, 1.0, 0.46),
		3.5
	)


func _configure_touch_buttons() -> void:
	for btn: TouchScreenButton in _dpad_buttons:
		btn.passby_press = true
		btn.shape_centered = true
		btn.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = float(DPAD_DIAMETER) * 0.54
		btn.shape = circle

	interact_button.passby_press = false
	interact_button.shape_centered = true
	interact_button.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	var interact_shape: CircleShape2D = CircleShape2D.new()
	interact_shape.radius = float(INTERACT_DIAMETER) * 0.52
	interact_button.shape = interact_shape

	dash_button.passby_press = false
	dash_button.shape_centered = true
	dash_button.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	var dash_shape: CircleShape2D = CircleShape2D.new()
	dash_shape.radius = float(DASH_DIAMETER) * 0.52
	dash_button.shape = dash_shape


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
		elif ctrl.name == "RootControl" and ctrl.get_parent() != null and ctrl.get_parent().name == "GameOverPanel":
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


func _find_button_at_point(screen_pos: Vector2) -> TouchScreenButton:
	for btn: TouchScreenButton in _all_buttons:
		if _is_point_inside_button(btn, screen_pos):
			return btn
	return null


func _find_dpad_button_at_point(screen_pos: Vector2) -> TouchScreenButton:
	for btn: TouchScreenButton in _dpad_buttons:
		if _is_point_inside_button(btn, screen_pos):
			return btn
	return null


func _is_point_inside_button(btn: TouchScreenButton, screen_pos: Vector2) -> bool:
	if btn == null or btn.texture_normal == null:
		return false
	var tex_size: Vector2 = btn.texture_normal.get_size()
	var origin_pos: Vector2 = btn.get_global_transform_with_canvas().origin
	var center: Vector2 = origin_pos + tex_size * 0.5
	var radius: float = tex_size.x * 0.54
	if btn.shape is CircleShape2D:
		radius = (btn.shape as CircleShape2D).radius
	return screen_pos.distance_to(center) <= radius


func _send_action_event(action_name: String, pressed: bool) -> void:
	if action_name.is_empty():
		return
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action_name
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)


func _press_mouse_button(btn: TouchScreenButton) -> void:
	var action_name: String = btn.action
	if action_name.is_empty():
		return

	if _mouse_pressed_button != null and _mouse_pressed_button != btn:
		_mouse_pressed_button.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if _dpad_buttons.has(btn):
		if not _mouse_active_dpad_action.is_empty() and _mouse_active_dpad_action != action_name:
			_send_action_event(_mouse_active_dpad_action, false)
		_mouse_active_dpad_action = action_name
		_send_action_event(action_name, true)
	else:
		if not _mouse_active_button_action.is_empty() and _mouse_active_button_action != action_name:
			_send_action_event(_mouse_active_button_action, false)
		_mouse_active_button_action = action_name
		_send_action_event(action_name, true)

	_mouse_pressed_button = btn
	btn.modulate = Color(1.22, 1.15, 0.95, 1.0)


func _release_mouse_actions() -> void:
	if not _mouse_active_dpad_action.is_empty():
		_send_action_event(_mouse_active_dpad_action, false)
		_mouse_active_dpad_action = ""
	if not _mouse_active_button_action.is_empty():
		_send_action_event(_mouse_active_button_action, false)
		_mouse_active_button_action = ""
	if _mouse_pressed_button != null and is_instance_valid(_mouse_pressed_button):
		_mouse_pressed_button.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_mouse_pressed_button = null
	_mouse_dragging = false


func _release_all_virtual_actions() -> void:
	for btn: TouchScreenButton in _all_buttons:
		if btn != null and btn.is_pressed() and not btn.action.is_empty():
			_send_action_event(btn.action, false)
