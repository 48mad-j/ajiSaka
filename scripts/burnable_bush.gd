extends StaticBody2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal notification_requested(message: String)
signal bush_burned()

@export var bush_label: String = "Semak Berduri"
@export var bonus_score: int = 25

var is_burned: bool = false
var _player_in_range: Node2D = null

@onready var visual_root: Node2D = $Visual
@onready var block_collision: CollisionShape2D = $CollisionShape2D
@onready var detect_zone: Area2D = $DetectZone
@onready var label_node: Label = $Visual/BushLabel


func _ready() -> void:
	label_node.text = bush_label
	detect_zone.body_entered.connect(_on_detect_body_entered)
	detect_zone.body_exited.connect(_on_detect_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if is_burned or _player_in_range == null or not is_instance_valid(_player_in_range):
		return
	if not event.is_action_pressed("interact"):
		return
	if not _can_player_interact():
		return

	get_viewport().set_input_as_handled()
	if _player_in_range.has_method("mark_interact_consumed"):
		_player_in_range.call("mark_interact_consumed")

	if _is_player_carrying_torch(_player_in_range):
		_burn_bush()
	else:
		GameManager.play_sfx("wrong")
		notification_requested.emit("Butuh Obor Pusaka untuk membakar semak ini")


func _is_player_carrying_torch(player: Node2D) -> bool:
	return player.has_method("is_carrying_torch") and bool(player.call("is_carrying_torch"))


func _can_player_interact() -> bool:
	var can_move_val: Variant = _player_in_range.get("can_move")
	if can_move_val is bool:
		return can_move_val
	return true


func _on_detect_body_entered(body: Node2D) -> void:
	if is_burned or not body.is_in_group("player"):
		return
	_player_in_range = body
	if _is_player_carrying_torch(body):
		_burn_bush()
	else:
		player_nearby_changed.emit(true, "[E / AKSI] Semak Berduri (Butuh Obor Pusaka)")
		notification_requested.emit("Butuh Obor Pusaka untuk membakar semak ini")


func _on_detect_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		player_nearby_changed.emit(false, "")


func _burn_bush() -> void:
	if is_burned:
		return
	is_burned = true
	_player_in_range = null
	block_collision.set_deferred("disabled", true)
	detect_zone.set_deferred("monitoring", false)
	player_nearby_changed.emit(false, "")

	if bonus_score > 0:
		GameManager.add_score(bonus_score)
	GameManager.play_sfx("correct")
	notification_requested.emit("Semak berduri terbakar! Jalan rahasia terbuka! (+%d Skor)" % bonus_score if bonus_score > 0 else "Semak berduri terbakar! Jalan rahasia terbuka!")
	bush_burned.emit()

	visual_root.modulate = Color(1.6, 0.72, 0.22, 1.0)
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(visual_root, "scale", Vector2(1.24, 1.24), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(visual_root, "scale", Vector2(0.2, 0.2), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(visual_root, "modulate:a", 0.0, 0.3)
	await tween.finished
	if is_inside_tree():
		queue_free()
