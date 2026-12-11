extends CharacterBody2D

@export var aksara_label: String = "Ra"
@export var push_speed: float = 128.0

var is_locked: bool = false

var _initial_position: Vector2 = Vector2.ZERO
var _sfx_cooldown: float = 0.0

@onready var block_sprite: Sprite2D = $Visual/BlockSprite
@onready var label_node: Label = $Visual/AksaraLabel


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_initial_position = global_position
	label_node.text = aksara_label
	var tex: Texture2D = GameManager.get_aksara_texture(aksara_label, false)
	if tex != null:
		block_sprite.texture = tex


func reset_position() -> bool:
	if is_locked:
		return false
	global_position = _initial_position
	velocity = Vector2.ZERO
	return true


func _physics_process(delta: float) -> void:
	if _sfx_cooldown > 0.0:
		_sfx_cooldown = maxf(0.0, _sfx_cooldown - delta)
	# Heavy puzzle stone NEVER moves on its own or carries residual momentum.
	velocity = Vector2.ZERO


func try_push(direction: Vector2, delta: float) -> bool:
	if is_locked or direction.is_zero_approx() or delta <= 0.0:
		return false

	var cardinal: Vector2 = Vector2.ZERO
	if absf(direction.x) >= absf(direction.y):
		cardinal.x = signf(direction.x)
	else:
		cardinal.y = signf(direction.y)

	if cardinal.is_zero_approx():
		return false

	var step: Vector2 = cardinal * push_speed * delta
	# Test collision against walls, trees, boulders, closed gates, other stones, and bounds
	if test_move(global_transform, step):
		var snug_step: Vector2 = step * 0.45
		if not test_move(global_transform, snug_step):
			var snug_col: KinematicCollision2D = move_and_collide(snug_step)
			if snug_col == null:
				return true
		velocity = Vector2.ZERO
		return false

	var moved_col: KinematicCollision2D = move_and_collide(step)
	var moved_ok: bool = (moved_col == null)
	if moved_ok and _sfx_cooldown <= 0.0:
		_sfx_cooldown = 0.32
		GameManager.play_sfx("push_block")
	return moved_ok


func push(direction: Vector2, delta: float = 0.016) -> void:
	try_push(direction, delta)


func lock_to_plate(target_position: Vector2) -> void:
	if is_locked:
		return
	is_locked = true
	velocity = Vector2.ZERO
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	z_index = 0

	var active_tex: Texture2D = GameManager.get_aksara_texture(aksara_label, true)
	if active_tex != null:
		block_sprite.texture = active_tex

	label_node.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65, 1.0))
	AudioManager.play_aksara_voice(aksara_label)

	var tween: Tween = create_tween()
	tween.tween_property(self, "global_position", target_position, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
