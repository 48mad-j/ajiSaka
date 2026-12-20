extends Area2D

signal attack_finished()

const DEFAULT_WARN_DURATION: float = 0.7
const DEFAULT_ACTIVE_DURATION: float = 0.25
const HIT_INVINCIBILITY_DURATION: float = 1.5

@onready var warning_root: Node2D = $WarningRoot
@onready var warning_base: ColorRect = $WarningRoot/WarningBase
@onready var warning_fill: ColorRect = $WarningRoot/WarningFill
@onready var border_top: ColorRect = $WarningRoot/BorderTop
@onready var border_bottom: ColorRect = $WarningRoot/BorderBottom
@onready var active_root: Node2D = $ActiveRoot
@onready var active_outer: ColorRect = $ActiveRoot/ActiveOuter
@onready var active_core: ColorRect = $ActiveRoot/ActiveCore
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _lane_length: float = 760.0
var _lane_width: float = 54.0
var _warn_duration: float = DEFAULT_WARN_DURATION
var _active_duration: float = DEFAULT_ACTIVE_DURATION
var _is_active_strike: bool = false
var _is_cancelled: bool = false
var _has_damaged_player: bool = false
var _pulse_time: float = 0.0
var _active_tween: Tween = null


func _ready() -> void:
	monitoring = false
	monitorable = false
	active_root.visible = false
	body_entered.connect(_on_body_entered)


func setup(
	origin: Vector2,
	direction: Vector2,
	length: float = 760.0,
	width: float = 54.0,
	warn_duration: float = DEFAULT_WARN_DURATION,
	active_duration: float = DEFAULT_ACTIVE_DURATION,
	play_sound: bool = true
) -> void:
	global_position = origin
	var norm_dir: Vector2 = direction.normalized() if not direction.is_zero_approx() else Vector2.LEFT
	rotation = norm_dir.angle()
	_lane_length = maxf(64.0, length)
	_lane_width = maxf(24.0, width)
	_warn_duration = maxf(0.1, warn_duration)
	_active_duration = maxf(0.08, active_duration)

	_apply_geometry()
	_run_telegraph_sequence(play_sound)


func cancel_attack() -> void:
	_is_cancelled = true
	_is_active_strike = false
	monitoring = false
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	queue_free()


func _process(delta: float) -> void:
	if _is_cancelled:
		return
	if warning_root.visible:
		_pulse_time += delta
		var pulse_a: float = 0.72 + 0.28 * sin(_pulse_time * 22.0)
		border_top.modulate.a = pulse_a
		border_bottom.modulate.a = pulse_a


func _physics_process(_delta: float) -> void:
	if _is_active_strike and not _has_damaged_player and not _is_cancelled:
		for body: Node2D in get_overlapping_bodies():
			_try_damage_player(body)


func _apply_geometry() -> void:
	var half_w: float = _lane_width * 0.5

	warning_base.position = Vector2(0.0, -half_w)
	warning_base.size = Vector2(_lane_length, _lane_width)

	warning_fill.position = Vector2(0.0, -half_w + 3.0)
	warning_fill.size = Vector2(0.0, _lane_width - 6.0)

	border_top.position = Vector2(0.0, -half_w)
	border_top.size = Vector2(_lane_length, 3.0)

	border_bottom.position = Vector2(0.0, half_w - 3.0)
	border_bottom.size = Vector2(_lane_length, 3.0)

	active_outer.position = Vector2(0.0, -half_w - 4.0)
	active_outer.size = Vector2(_lane_length, _lane_width + 8.0)

	active_core.position = Vector2(0.0, -half_w * 0.48)
	active_core.size = Vector2(_lane_length, _lane_width * 0.96)

	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(_lane_length, _lane_width * 0.84)
	collision_shape.shape = rect
	collision_shape.position = Vector2(_lane_length * 0.5, 0.0)


func _run_telegraph_sequence(play_sound: bool) -> void:
	if play_sound:
		GameManager.play_warning_sfx()

	warning_root.visible = true
	active_root.visible = false
	monitoring = false

	_active_tween = create_tween()
	_active_tween.tween_property(warning_fill, "size:x", _lane_length, _warn_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _active_tween.finished

	if _is_cancelled or not is_inside_tree():
		return

	# Active flame beam phase
	warning_root.visible = false
	active_root.visible = true
	active_root.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_is_active_strike = true
	monitoring = true
	GameManager.play_sfx("dash")

	await get_tree().physics_frame
	if _is_cancelled or not is_inside_tree():
		return
	for body: Node2D in get_overlapping_bodies():
		_try_damage_player(body)

	await get_tree().create_timer(_active_duration).timeout
	if _is_cancelled or not is_inside_tree():
		return

	_is_active_strike = false
	monitoring = false

	var fade_tween: Tween = create_tween()
	fade_tween.tween_property(active_root, "modulate:a", 0.0, 0.12)
	await fade_tween.finished
	if not _is_cancelled and is_inside_tree():
		attack_finished.emit()
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _is_active_strike and not _has_damaged_player and not _is_cancelled:
		_try_damage_player(body)


func _try_damage_player(body: Node2D) -> void:
	if _has_damaged_player or not body.is_in_group("player"):
		return

	var can_move_val: Variant = body.get("can_move")
	if can_move_val is bool and not can_move_val:
		return

	var is_inv_val: Variant = body.get("is_invincible")
	if is_inv_val is bool and is_inv_val:
		return

	var inv_timer_val: Variant = body.get("invincibility_timer")
	if (inv_timer_val is float or inv_timer_val is int) and float(inv_timer_val) > 0.0:
		return

	var damaged: bool = false
	if body.has_method("apply_physical_damage"):
		damaged = bool(body.call("apply_physical_damage", global_position, 1))
	else:
		GameManager.take_damage(1, global_position)
		AudioManager.play_sfx("wrong")
		if GameManager.hp > 0 and body.has_method("start_invincibility"):
			body.call("start_invincibility", HIT_INVINCIBILITY_DURATION)
		damaged = true

	if damaged:
		_has_damaged_player = true
