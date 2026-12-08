extends StaticBody2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal notification_requested(message: String)
signal prop_destroyed(prop_node: Node)

@export_enum("Guci", "SemakKering") var prop_type: String = "Guci"
@export_enum("Koin", "Petunjuk", "Kosong") var drop_type: String = "Koin"
@export var clue_text: String = ""

var is_destroyed: bool = false
var _player_in_range: Node2D = null

@onready var visual_root: Node2D = $Visual
@onready var guci_visual: Node2D = $Visual/GuciVisual
@onready var semak_visual: Node2D = $Visual/SemakKeringVisual
@onready var block_collision: CollisionShape2D = $CollisionShape2D
@onready var interact_zone: Area2D = $InteractZone


func _ready() -> void:
	_apply_visual_type()
	interact_zone.body_entered.connect(_on_body_entered)
	interact_zone.body_exited.connect(_on_body_exited)


func _apply_visual_type() -> void:
	var is_guci: bool = (prop_type == "Guci")
	guci_visual.visible = is_guci
	semak_visual.visible = not is_guci


func _unhandled_input(event: InputEvent) -> void:
	if is_destroyed or _player_in_range == null or not is_instance_valid(_player_in_range):
		return
	if not event.is_action_pressed("interact"):
		return
	if not _can_player_interact():
		return
	if _is_player_carrying_torch(_player_in_range):
		return

	get_viewport().set_input_as_handled()
	if _player_in_range.has_method("mark_interact_consumed"):
		_player_in_range.call("mark_interact_consumed")
	destroy_prop()


func destroy_prop() -> void:
	if is_destroyed:
		return
	is_destroyed = true
	_player_in_range = null
	block_collision.set_deferred("disabled", true)
	interact_zone.set_deferred("monitoring", false)
	player_nearby_changed.emit(false, "")

	if drop_type == "Koin":
		GameManager.add_score(25)
		GameManager.play_sfx("pickup")
		_spawn_floating_score("+25")
	elif drop_type == "Petunjuk":
		GameManager.play_sfx("correct")
		var msg: String = clue_text if not clue_text.is_empty() else "Petunjuk tersembunyi ditemukan!"
		notification_requested.emit(msg)
	else:
		GameManager.play_sfx("push_block")

	prop_destroyed.emit(self)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(visual_root, "scale", Vector2(1.28, 1.28), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(visual_root, "scale", Vector2(0.18, 0.18), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(visual_root, "modulate:a", 0.0, 0.22)
	await tween.finished
	if is_inside_tree():
		queue_free()


func _spawn_floating_score(text_val: String) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var lbl: Label = Label.new()
	lbl.text = text_val
	lbl.global_position = global_position + Vector2(-22.0, -34.0)
	lbl.z_index = 14
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.14, 0.07, 0.02, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	host.add_child(lbl)

	var tween: Tween = lbl.create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "global_position:y", lbl.global_position.y - 44.0, 0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.52).set_delay(0.28)
	tween.chain().tween_callback(lbl.queue_free)


func _is_player_carrying_torch(player: Node2D) -> bool:
	return player.has_method("is_carrying_torch") and bool(player.call("is_carrying_torch"))


func _can_player_interact() -> bool:
	var can_move_val: Variant = _player_in_range.get("can_move")
	if can_move_val is bool:
		return can_move_val
	return true


func _get_prompt_text() -> String:
	if prop_type == "Guci":
		return "[E / AKSI] Pecahkan Guci"
	return "[E / AKSI] Tebas Semak Kering"


func _on_body_entered(body: Node2D) -> void:
	if is_destroyed or not body.is_in_group("player"):
		return
	_player_in_range = body
	if _can_player_interact() and not _is_player_carrying_torch(body):
		player_nearby_changed.emit(true, _get_prompt_text())


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		player_nearby_changed.emit(false, "")
