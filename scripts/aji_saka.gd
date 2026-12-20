extends CharacterBody2D

@export var move_speed: float = 160.0
@export var acceleration: float = 1800.0
@export var friction: float = 1600.0
@export var walk_anim_fps: float = 8.0

@export var dash_speed: float = 420.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 0.7
@export var default_invincibility_duration: float = 1.5
@export var knockback_speed: float = 250.0
@export var knockback_decay: float = 1300.0

const PUSH_DOT_THRESHOLD: float = 0.70
const PUSH_NORMAL_DOT_THRESHOLD: float = 0.65
const PUSH_HOLD_THRESHOLD: float = 0.08
const BODY_COLLIDER_OFFSET: Vector2 = Vector2(0.0, 10.0)

var can_move: bool = true
var is_invincible: bool = false
var is_hidden: bool = false
var is_dashing: bool = false
var invincibility_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var facing_direction: Vector2 = Vector2.DOWN
var carried_torch: Node2D = null

var _dash_timer: float = 0.0
var _dash_direction: Vector2 = Vector2.DOWN
var _move_velocity: Vector2 = Vector2.ZERO
var _knockback_velocity: Vector2 = Vector2.ZERO
var _ghost_spawn_timer: float = 0.0
var _blink_timer: float = 0.0
var _blink_dimmed: bool = false
var _bush_count: int = 0
var _anim_timer: float = 0.0
var _walk_frame: int = 0
var _facing_row: int = 0
var _torch_pickup_frame: int = -1
var _last_interact_consumed_frame: int = -1
var _push_target_stone: Node2D = null
var _push_hold_timer: float = 0.0

@onready var visual_node: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite2D
@onready var carry_point: Marker2D = $CarryPoint
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	if not is_in_group("player"):
		add_to_group("player")
	_apply_sprite_frame()


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_sync_carried_torch_position()

	if not can_move:
		_reset_push_state()
		velocity = Vector2.ZERO
		_move_velocity = Vector2.ZERO
		_knockback_velocity = Vector2.ZERO
		is_dashing = false
		_dash_timer = 0.0
		visual_node.scale = Vector2.ONE
		_walk_frame = 0
		_anim_timer = 0.0
		_apply_sprite_frame()
		return

	if _knockback_velocity.length_squared() > 0.25:
		_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	else:
		_knockback_velocity = Vector2.ZERO

	var input_vector: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if Input.is_action_just_pressed("dash") and not is_dashing and dash_cooldown_timer <= 0.0:
		_start_dash(input_vector)

	if is_dashing:
		_dash_timer -= delta
		_ghost_spawn_timer -= delta
		if _ghost_spawn_timer <= 0.0:
			_ghost_spawn_timer = 0.045
			_spawn_dash_ghost()

		velocity = _dash_direction * dash_speed + _knockback_velocity
		move_and_slide()
		_reset_push_state()

		if _dash_timer <= 0.0:
			_end_dash()
		return

	if input_vector.length_squared() > 0.0:
		var target_velocity: Vector2 = input_vector * move_speed
		_move_velocity = _move_velocity.move_toward(target_velocity, acceleration * delta)
		facing_direction = input_vector.normalized()
		_update_facing_row(facing_direction)
		_anim_timer += delta * walk_anim_fps
		if _anim_timer >= 1.0:
			_anim_timer -= 1.0
			_walk_frame = (_walk_frame + 1) % 4
		_apply_sprite_frame()
	else:
		_move_velocity = _move_velocity.move_toward(Vector2.ZERO, friction * delta)
		_walk_frame = 0
		_anim_timer = 0.0
		_apply_sprite_frame()

	velocity = _move_velocity + _knockback_velocity
	move_and_slide()
	_handle_push_block_collisions(delta, input_vector)
	_sync_carried_torch_position()


func _unhandled_input(event: InputEvent) -> void:
	if not can_move or not is_carrying_torch():
		return
	if event.is_action_pressed("interact"):
		call_deferred("_try_deferred_torch_drop", Engine.get_process_frames())


func _sync_carried_torch_position() -> void:
	if carried_torch != null and is_instance_valid(carried_torch) and carry_point != null:
		carried_torch.global_position = carry_point.global_position


func is_carrying_torch() -> bool:
	if carried_torch != null and not is_instance_valid(carried_torch):
		carried_torch = null
	return carried_torch != null


func mark_interact_consumed() -> void:
	_last_interact_consumed_frame = Engine.get_process_frames()


func pick_up_torch(torch_node: Node2D) -> bool:
	if torch_node == null or not is_instance_valid(torch_node):
		return false
	if is_carrying_torch():
		return false
	carried_torch = torch_node
	_torch_pickup_frame = Engine.get_process_frames()
	_last_interact_consumed_frame = _torch_pickup_frame
	_sync_carried_torch_position()
	return true


func drop_carried_torch() -> bool:
	if not is_carrying_torch():
		return false
	var drop_dir: Vector2 = facing_direction.normalized() if not facing_direction.is_zero_approx() else Vector2.DOWN
	var drop_pos: Vector2 = global_position + Vector2(0.0, 12.0)
	if not test_move(global_transform, drop_dir * 38.0):
		drop_pos = global_position + drop_dir * 38.0
	elif not test_move(global_transform, drop_dir * 18.0):
		drop_pos = global_position + drop_dir * 18.0
	var torch_ref: Node2D = carried_torch
	carried_torch = null
	if torch_ref.has_method("on_dropped"):
		torch_ref.call("on_dropped", drop_pos)
	else:
		torch_ref.global_position = drop_pos
	AudioManager.play_sfx("push_block")
	return true


func _try_deferred_torch_drop(press_frame: int) -> void:
	if not is_inside_tree() or not can_move or not is_carrying_torch():
		return
	if _last_interact_consumed_frame == press_frame or _torch_pickup_frame == press_frame:
		return
	drop_carried_torch()


func _update_timers(delta: float) -> void:
	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)

	if invincibility_timer > 0.0:
		invincibility_timer = maxf(0.0, invincibility_timer - delta)
		is_invincible = invincibility_timer > 0.0
		_blink_timer += delta
		if _blink_timer >= 0.1:
			_blink_timer = 0.0
			_blink_dimmed = not _blink_dimmed
		if is_invincible:
			visual_node.modulate = Color(1.0, 0.5, 0.5, 0.45) if _blink_dimmed else Color(1.0, 1.0, 1.0, 1.0)
		else:
			_blink_dimmed = false
			visual_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		is_invincible = false


func _start_dash(input_vector: Vector2) -> void:
	if input_vector.length_squared() > 0.0:
		_dash_direction = input_vector.normalized()
		facing_direction = _dash_direction
		_update_facing_row(facing_direction)
		_apply_sprite_frame()
	else:
		_dash_direction = facing_direction.normalized() if not facing_direction.is_zero_approx() else Vector2.DOWN

	is_dashing = true
	_dash_timer = dash_duration
	dash_cooldown_timer = dash_cooldown
	_ghost_spawn_timer = 0.0

	if absf(_dash_direction.x) >= absf(_dash_direction.y):
		visual_node.scale = Vector2(1.18, 0.86)
	else:
		visual_node.scale = Vector2(0.86, 1.18)

	if not is_invincible:
		visual_node.modulate = Color(0.82, 0.96, 1.0, 0.78)

	AudioManager.play_sfx("dash")
	_spawn_dash_ghost()


func _end_dash() -> void:
	is_dashing = false
	_dash_timer = 0.0
	visual_node.scale = Vector2.ONE
	if not is_invincible:
		visual_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_move_velocity = _dash_direction * (move_speed * 0.6)
	velocity = _move_velocity + _knockback_velocity


func _spawn_dash_ghost() -> void:
	if sprite == null or get_parent() == null:
		return
	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.hframes = sprite.hframes
	ghost.vframes = sprite.vframes
	ghost.frame_coords = sprite.frame_coords
	ghost.scale = sprite.scale
	ghost.global_position = sprite.global_position
	ghost.z_index = z_index - 1
	ghost.modulate = Color(0.62, 0.9, 1.0, 0.55)
	get_parent().add_child(ghost)

	var tween: Tween = ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.2)
	tween.tween_callback(ghost.queue_free)


func _reset_push_state() -> void:
	_push_target_stone = null
	_push_hold_timer = 0.0


func _handle_push_block_collisions(delta: float, input_vector: Vector2) -> void:
	# Batu HANYA boleh didorong jika pemain aktif menekan arah input menuju batu
	if input_vector.length_squared() < 0.04:
		_reset_push_state()
		return

	var input_dir: Vector2 = input_vector.normalized()
	var player_body_pos: Vector2 = global_position + BODY_COLLIDER_OFFSET
	var pushed_stone: Node2D = null

	for i: int in range(get_slide_collision_count()):
		var collision: KinematicCollision2D = get_slide_collision(i)
		var collider: Object = collision.get_collider()
		if collider == null or not (collider is Node2D):
			continue
		if not collider.has_method("try_push"):
			continue
		var stone: Node2D = collider as Node2D
		if bool(stone.get("is_locked")):
			continue

		var to_stone_vec: Vector2 = stone.global_position - player_body_pos
		if to_stone_vec.is_zero_approx():
			continue
		var to_stone: Vector2 = to_stone_vec.normalized()
		# Cek arah dari pemain ke batu: wajib mendorong lurus ke depan (>= 0.70), tidak pernah menarik/menyamping
		if to_stone.dot(input_dir) < PUSH_DOT_THRESHOLD:
			continue

		var normal_into_stone: Vector2 = -collision.get_normal()
		if normal_into_stone.dot(input_dir) < PUSH_NORMAL_DOT_THRESHOLD:
			continue

		var cardinal_dir: Vector2 = Vector2.ZERO
		if absf(to_stone.x) >= absf(to_stone.y):
			cardinal_dir.x = signf(to_stone.x)
		else:
			cardinal_dir.y = signf(to_stone.y)
		if cardinal_dir.dot(input_dir) < PUSH_DOT_THRESHOLD:
			continue

		pushed_stone = stone
		if _push_target_stone == stone:
			_push_hold_timer += delta
		else:
			_push_target_stone = stone
			_push_hold_timer = delta

		if _push_hold_timer >= PUSH_HOLD_THRESHOLD:
			stone.call("try_push", cardinal_dir, delta)
		break

	if pushed_stone == null:
		_reset_push_state()


func enter_stealth_bush() -> void:
	_bush_count += 1
	is_hidden = true
	modulate.a = 0.45


func exit_stealth_bush() -> void:
	_bush_count = maxi(0, _bush_count - 1)
	if _bush_count == 0:
		is_hidden = false
		modulate.a = 1.0


func reset_stealth() -> void:
	_bush_count = 0
	is_hidden = false
	modulate.a = 1.0


func set_movement_enabled(enabled: bool) -> void:
	can_move = enabled
	if not can_move:
		_reset_push_state()
		velocity = Vector2.ZERO
		is_dashing = false
		_dash_timer = 0.0
		visual_node.scale = Vector2.ONE
		if not is_invincible:
			visual_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_walk_frame = 0
		_apply_sprite_frame()


func set_facing_direction(dir: Vector2) -> void:
	if dir.is_zero_approx():
		return
	facing_direction = dir.normalized()
	_update_facing_row(facing_direction)
	_walk_frame = 0
	_apply_sprite_frame()


func set_camera_limits(left: int, top: int, right: int, bottom: int) -> void:
	if camera != null:
		camera.limit_left = left
		camera.limit_top = top
		camera.limit_right = right
		camera.limit_bottom = bottom


func tween_camera_limits(left: int, top: int, right: int, bottom: int, duration: float = 0.65) -> void:
	if camera == null:
		return
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(camera, "limit_left", left, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(camera, "limit_top", top, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(camera, "limit_right", right, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(camera, "limit_bottom", bottom, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func shake_camera(intensity: float = 10.0, duration: float = 0.5) -> void:
	if camera == null:
		return
	var elapsed: float = 0.0
	var step: float = 0.035
	while elapsed < duration:
		if not is_inside_tree() or camera == null:
			return
		var decay: float = 1.0 - (elapsed / duration)
		var mag: float = intensity * decay
		camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
		await get_tree().create_timer(step).timeout
		elapsed += step
	if is_inside_tree() and camera != null:
		camera.offset = Vector2.ZERO


func respawn_at_checkpoint(target_pos: Vector2) -> void:
	global_position = target_pos
	_reset_push_state()
	velocity = Vector2.ZERO
	_move_velocity = Vector2.ZERO
	_knockback_velocity = Vector2.ZERO
	is_dashing = false
	_dash_timer = 0.0
	dash_cooldown_timer = 0.0
	visual_node.scale = Vector2.ONE
	reset_stealth()
	_sync_carried_torch_position()


func apply_physical_damage(source_pos: Vector2, amount: int = 1) -> bool:
	if amount <= 0 or GameManager.hp <= 0:
		return false
	if is_invincible or invincibility_timer > 0.0:
		return false

	GameManager.take_damage(amount, source_pos)
	AudioManager.play_sfx("wrong")

	if GameManager.hp > 0:
		start_invincibility(default_invincibility_duration)
		var kb_dir: Vector2 = global_position - source_pos
		if kb_dir.is_zero_approx():
			kb_dir = -facing_direction if not facing_direction.is_zero_approx() else Vector2.LEFT
		else:
			kb_dir = kb_dir.normalized()
		_knockback_velocity = kb_dir * knockback_speed
		if is_dashing:
			_end_dash()
	return true


func start_invincibility(duration: float = 1.5) -> void:
	invincibility_timer = maxf(invincibility_timer, duration)
	is_invincible = invincibility_timer > 0.0
	_blink_timer = 0.0


func _update_facing_row(dir: Vector2) -> void:
	if absf(dir.x) > absf(dir.y):
		_facing_row = 2 if dir.x > 0.0 else 1
	else:
		_facing_row = 0 if dir.y >= 0.0 else 3


func _apply_sprite_frame() -> void:
	if sprite != null:
		sprite.frame_coords = Vector2i(_walk_frame, _facing_row)
