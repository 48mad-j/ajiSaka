extends CharacterBody2D

signal player_caught(remaining_hp: int)

@export var patrol_offset: Vector2 = Vector2(0, 260)
@export var speed: float = 100.0
@export var invincibility_duration: float = 1.5
@export var walk_anim_fps: float = 6.0

var patrol_enabled: bool = true

var _start_pos: Vector2 = Vector2.ZERO
var _end_pos: Vector2 = Vector2.ZERO
var _target_pos: Vector2 = Vector2.ZERO
var _anim_timer: float = 0.0
var _walk_frame: int = 0
var _facing_row: int = 0

@onready var detection_zone: Area2D = $DetectionZone
@onready var sprite: Sprite2D = $Visual/Sprite2D


func _ready() -> void:
	_start_pos = global_position
	_end_pos = _start_pos + patrol_offset
	_target_pos = _end_pos
	detection_zone.body_entered.connect(_on_detection_zone_body_entered)

	if not patrol_offset.is_zero_approx():
		var init_dir: Vector2 = patrol_offset.normalized()
		detection_zone.rotation = init_dir.angle()
		_update_facing_row(init_dir)
		_apply_sprite_frame()


func _physics_process(delta: float) -> void:
	if not patrol_enabled:
		velocity = Vector2.ZERO
		_walk_frame = 0
		_apply_sprite_frame()
		return

	if not patrol_offset.is_zero_approx():
		var to_target: Vector2 = _target_pos - global_position
		var dist: float = to_target.length()
		var step_dist: float = speed * delta

		if dist <= step_dist + 2.0:
			global_position = _target_pos
			_target_pos = _start_pos if _target_pos.is_equal_approx(_end_pos) else _end_pos
			var next_dir: Vector2 = (_target_pos - global_position).normalized()
			if not next_dir.is_zero_approx():
				detection_zone.rotation = next_dir.angle()
				_update_facing_row(next_dir)
			velocity = Vector2.ZERO
		else:
			var move_dir: Vector2 = to_target / dist
			detection_zone.rotation = move_dir.angle()
			_update_facing_row(move_dir)
			velocity = move_dir * speed
			move_and_slide()

		_anim_timer += delta * walk_anim_fps
		if _anim_timer >= 1.0:
			_anim_timer -= 1.0
			_walk_frame = (_walk_frame + 1) % 4
		_apply_sprite_frame()

	for body: Node2D in detection_zone.get_overlapping_bodies():
		if _try_catch_player(body):
			break


func set_patrol_enabled(enabled: bool) -> void:
	patrol_enabled = enabled
	if not patrol_enabled:
		velocity = Vector2.ZERO


func _update_facing_row(dir: Vector2) -> void:
	if absf(dir.x) > absf(dir.y):
		_facing_row = 2 if dir.x > 0.0 else 1
	else:
		_facing_row = 0 if dir.y >= 0.0 else 3


func _apply_sprite_frame() -> void:
	if sprite != null:
		sprite.frame_coords = Vector2i(_walk_frame, _facing_row)


func _on_detection_zone_body_entered(body: Node2D) -> void:
	_try_catch_player(body)


func _try_catch_player(body: Node2D) -> bool:
	if not patrol_enabled:
		return false
	if not body.is_in_group("player"):
		return false

	var is_hidden_val: Variant = body.get("is_hidden")
	if is_hidden_val is bool and is_hidden_val:
		return false

	var can_move_val: Variant = body.get("can_move")
	if can_move_val is bool and not can_move_val:
		return false

	var is_invincible_val: Variant = body.get("is_invincible")
	if is_invincible_val is bool and is_invincible_val:
		return false

	var inv_timer_val: Variant = body.get("invincibility_timer")
	if (inv_timer_val is float or inv_timer_val is int) and float(inv_timer_val) > 0.0:
		return false

	var damaged: bool = false
	if body.has_method("apply_physical_damage"):
		damaged = bool(body.call("apply_physical_damage", global_position, 1))
	else:
		GameManager.take_damage(1, global_position)
		AudioManager.play_sfx("wrong")
		if GameManager.hp > 0 and body.has_method("start_invincibility"):
			body.call("start_invincibility", invincibility_duration)
		damaged = true

	if not damaged:
		return false

	# GDD Revisi 4 Bab 10: Selama HP > 0, JANGAN pindahkan AjiSaka kembali ke checkpoint.
	player_caught.emit(GameManager.hp)
	return true
