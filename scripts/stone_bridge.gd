extends StaticBody2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal bridge_puzzle_requested()

var is_unlocked: bool = false
var _player_in_range: Node2D = null

@onready var blocker_collision: CollisionShape2D = $BlockerCollision
@onready var broken_visual: Node2D = $BrokenVisual
@onready var repaired_visual: Node2D = $RepairedVisual
@onready var interact_zone: Area2D = $InteractZone


func _ready() -> void:
	interact_zone.body_entered.connect(_on_interact_zone_body_entered)
	interact_zone.body_exited.connect(_on_interact_zone_body_exited)
	_apply_visual_state()


func _unhandled_input(event: InputEvent) -> void:
	if is_unlocked or _player_in_range == null or not is_instance_valid(_player_in_range):
		return
	if not event.is_action_pressed("interact"):
		return
	if not _can_player_interact():
		return

	get_viewport().set_input_as_handled()
	if _player_in_range.has_method("mark_interact_consumed"):
		_player_in_range.call("mark_interact_consumed")
	player_nearby_changed.emit(false, "")
	bridge_puzzle_requested.emit()


func unlock_bridge() -> void:
	if is_unlocked:
		return
	is_unlocked = true
	blocker_collision.set_deferred("disabled", true)
	_apply_visual_state()
	player_nearby_changed.emit(false, "")


func refresh_prompt_if_nearby() -> void:
	if not is_unlocked and _player_in_range != null and is_instance_valid(_player_in_range) and _can_player_interact():
		player_nearby_changed.emit(true, "[E] Buka Segel Jembatan Batu")


func _apply_visual_state() -> void:
	broken_visual.visible = not is_unlocked
	repaired_visual.visible = is_unlocked


func _can_player_interact() -> bool:
	var can_move_val: Variant = _player_in_range.get("can_move")
	if can_move_val is bool:
		return can_move_val
	return true


func _on_interact_zone_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_range = body
	if not is_unlocked and _can_player_interact():
		player_nearby_changed.emit(true, "[E] Buka Segel Jembatan Batu")


func _on_interact_zone_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		player_nearby_changed.emit(false, "")
