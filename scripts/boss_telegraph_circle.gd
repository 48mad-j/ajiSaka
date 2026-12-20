extends Area2D

signal attack_finished()

const DEFAULT_WARN_DURATION: float = 0.7
const DEFAULT_ACTIVE_DURATION: float = 0.25
const HIT_INVINCIBILITY_DURATION: float = 1.5
const CIRCLE_SEGMENTS: int = 28

@onready var warning_root: Node2D = $WarningRoot
@onready var outer_ring: Polygon2D = $WarningRoot/OuterRing
@onready var warning_area: Polygon2D = $WarningRoot/WarningArea
@onready var fill_circle: Polygon2D = $WarningRoot/FillCircle
@onready var active_root: Node2D = $ActiveRoot
@onready var active_outer: Polygon2D = $ActiveRoot/ActiveOuter
@onready var active_core: Polygon2D = $ActiveRoot/ActiveCore
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _radius: float = 68.0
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
	center_pos: Vector2,
	radius: float = 68.0,
	warn_duration: float = DEFAULT_WARN_DURATION,
	active_duration: float = DEFAULT_ACTIVE_DURATION,
	play_sound: bool = true
) -> void:
	global_position = center_pos
	_radius = maxf(28.0, radius)
	_warn_duration = maxf(0.1, warn_duration)
	_active_duration = maxf(0.08, active_duration)

	_apply_circle_geometry()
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
		outer_ring.modulate.a = 0.68 + 0.32 * sin(_pulse_time * 22.0)


func _physics_process(_delta: float) -> void:
	if _is_active_strike and not _has_damaged_player and not _is_cancelled:
		for body: Node2D in get_overlapping_bodies():
			_try_damage_player(body)


func _make_circle_polygon(rad: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(CIRCLE_SEGMENTS)
	for i: int in range(CIRCLE_SEGMENTS):
		var angle: float = TAU * float(i) / float(CIRCLE_SEGMENTS)
		pts[i] = Vector2(cos(angle) * rad, sin(angle) * rad)
	return pts


func _apply_circle_geometry() -> void:
	outer_ring.polygon = _make_circle_polygon(_radius + 3.0)
	warning_area.polygon = _make_circle_polygon(_radius)
	fill_circle.polygon = _make_circle_polygon(_radius)
	fill_circle.scale = Vector2(0.05, 0.05)

	active_outer.polygon = _make_circle_polygon(_radius + 6.0)
	active_core.polygon = _make_circle_polygon(_radius * 0.56)

	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = _radius * 0.88
	collision_shape.shape = shape


func _run_telegraph_sequence(play_sound: bool) -> void:
	if play_sound:
		GameManager.play_warning_sfx()

	warning_root.visible = true
	active_root.visible = false
	monitoring = false

	_active_tween = create_tween()
	_active_tween.tween_property(fill_circle, "scale", Vector2.ONE, _warn_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _active_tween.finished

	if _is_cancelled or not is_inside_tree():
		return

	# Active flame burst phase
	warning_root.visible = false
	active_root.visible = true
	active_root.scale = Vector2(0.85, 0.85)
	active_root.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_is_active_strike = true
	monitoring = true
	GameManager.play_sfx("dash")

	var pop_tween: Tween = create_tween()
	pop_tween.tween_property(active_root, "scale", Vector2(1.06, 1.06), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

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
