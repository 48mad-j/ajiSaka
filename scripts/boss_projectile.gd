extends Area2D

var velocity: Vector2 = Vector2(-300.0, 0.0)
var arena_bounds: Rect2 = Rect2(-120.0, -120.0, 2600.0, 1700.0)
var hit_invincibility_duration: float = 1.5

var _pulse_time: float = 0.0

@onready var core_visual: Node2D = $Visual


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func launch(start_pos: Vector2, direction: Vector2, speed: float, custom_bounds: Rect2 = Rect2()) -> void:
	global_position = start_pos
	var norm_dir: Vector2 = direction.normalized() if not direction.is_zero_approx() else Vector2.LEFT
	velocity = norm_dir * speed
	rotation = velocity.angle()
	if custom_bounds.has_area():
		arena_bounds = custom_bounds


func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	_pulse_time += delta
	var s: float = 1.0 + 0.12 * sin(_pulse_time * 18.0)
	core_visual.scale = Vector2(s, s)

	if not arena_bounds.has_point(global_position):
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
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

	if body.has_method("apply_physical_damage"):
		body.call("apply_physical_damage", global_position, 1)
	else:
		GameManager.take_damage(1, global_position)
		AudioManager.play_sfx("wrong")
		if GameManager.hp > 0 and body.has_method("start_invincibility"):
			body.call("start_invincibility", hit_invincibility_duration)

	queue_free()
