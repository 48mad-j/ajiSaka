extends Area2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal notification_requested(message: String)
signal brazier_lit(brazier_node: Node)

@export var brazier_name: String = "Pedupaan Kuno"
@export var reward_score: int = 50

var is_lit: bool = false
var _player_in_range: Node2D = null
var _flicker_time: float = 0.0

@onready var flame_group: Node2D = $Visual/FlameGroup
@onready var flame_outer: Polygon2D = $Visual/FlameGroup/FlameOuter
@onready var flame_inner: Polygon2D = $Visual/FlameGroup/FlameInner
@onready var warm_aura: Polygon2D = $Visual/FlameGroup/WarmAura
@onready var torch_light: PointLight2D = $Visual/TorchLight
@onready var status_label: Label = $Visual/StatusLabel


func _ready() -> void:
	flame_group.visible = false
	_refresh_label()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	if not is_lit:
		return
	_flicker_time += delta
	var f: float = sin(_flicker_time * 15.0) * 0.1 + sin(_flicker_time * 24.0) * 0.05
	flame_outer.scale = Vector2(1.0 + f * 0.5, 1.0 + f)
	flame_inner.scale = Vector2(1.0 - f * 0.4, 1.0 + f * 0.8)
	warm_aura.modulate.a = 0.25 + 0.08 * sin(_flicker_time * 9.0)


func _unhandled_input(event: InputEvent) -> void:
	if is_lit or _player_in_range == null or not is_instance_valid(_player_in_range):
		return
	if not event.is_action_pressed("interact"):
		return
	if not _can_player_interact():
		return

	get_viewport().set_input_as_handled()
	if _player_in_range.has_method("mark_interact_consumed"):
		_player_in_range.call("mark_interact_consumed")

	if _is_player_carrying_torch(_player_in_range):
		light_brazier()
	else:
		GameManager.play_sfx("wrong")
		notification_requested.emit("Bawa Obor Pusaka untuk menyalakan %s!" % brazier_name)


func light_brazier() -> void:
	if is_lit:
		return
	is_lit = true
	flame_group.visible = true
	if torch_light != null and torch_light.has_method("ignite"):
		torch_light.call("ignite", 0.55)
	_refresh_label()
	player_nearby_changed.emit(false, "")

	GameManager.add_score(reward_score)
	GameManager.play_sfx("correct")
	_spawn_floating_text("+%d" % reward_score)
	notification_requested.emit("%s berhasil dinyalakan! (+%d Skor)" % [brazier_name, reward_score])
	brazier_lit.emit(self)

	flame_group.scale = Vector2(0.2, 0.2)
	var tween: Tween = create_tween()
	tween.tween_property(flame_group, "scale", Vector2(1.2, 1.2), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(flame_group, "scale", Vector2.ONE, 0.12)


func restore_lit_visual() -> void:
	is_lit = true
	flame_group.visible = true
	flame_group.scale = Vector2.ONE
	if torch_light != null and torch_light.has_method("ignite"):
		torch_light.call("ignite", 0.05)
	_refresh_label()


func _refresh_label() -> void:
	if is_lit:
		status_label.text = "%s\n[Menyala]" % brazier_name
		status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.46, 1.0))
	else:
		status_label.text = "%s\n[Padam]" % brazier_name
		status_label.add_theme_color_override("font_color", Color(0.82, 0.8, 0.76, 0.92))


func _spawn_floating_text(text_val: String) -> void:
	var lbl: Label = Label.new()
	lbl.text = text_val
	lbl.position = Vector2(-28.0, -56.0)
	lbl.z_index = 12
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)

	var tween: Tween = lbl.create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 42.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.75).set_delay(0.2)
	tween.chain().tween_callback(lbl.queue_free)


func _is_player_carrying_torch(player: Node2D) -> bool:
	return player.has_method("is_carrying_torch") and bool(player.call("is_carrying_torch"))


func _can_player_interact() -> bool:
	var can_move_val: Variant = _player_in_range.get("can_move")
	if can_move_val is bool:
		return can_move_val
	return true


func _on_body_entered(body: Node2D) -> void:
	if is_lit or not body.is_in_group("player"):
		return
	_player_in_range = body
	if _is_player_carrying_torch(body):
		light_brazier()
	else:
		player_nearby_changed.emit(true, "[E / AKSI] %s (Butuh Obor Pusaka)" % brazier_name)


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		player_nearby_changed.emit(false, "")
