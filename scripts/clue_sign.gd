extends Area2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal clue_opened(title: String, clue_text: String, sign_node: Node)

@export var title: String = "Mural Kuno"
@export var world_label: String = ""
@export_multiline var clue_text: String = "Petunjuk kuno..."

var has_been_read: bool = false
var _player_in_range: Node2D = null

@onready var glow_poly: Polygon2D = $Glow
@onready var sign_label: Label = $SignLabel


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_visual()


func _unhandled_input(event: InputEvent) -> void:
	if _player_in_range == null or not is_instance_valid(_player_in_range):
		return
	if not event.is_action_pressed("interact"):
		return
	if not _can_player_interact():
		return

	get_viewport().set_input_as_handled()
	if _player_in_range.has_method("mark_interact_consumed"):
		_player_in_range.call("mark_interact_consumed")
	has_been_read = true
	_refresh_visual()
	GameManager.play_sfx("pickup")
	clue_opened.emit(title, clue_text, self)


func restore_read_state() -> void:
	has_been_read = true
	_refresh_visual()


func _refresh_visual() -> void:
	var display_label: String = world_label if not world_label.is_empty() else title
	if has_been_read:
		glow_poly.color = Color(0.38, 0.94, 0.56, 0.25)
		sign_label.text = "%s ✓" % display_label
		sign_label.add_theme_color_override("font_color", Color(0.64, 1.0, 0.72, 1.0))
	else:
		glow_poly.color = Color(1.0, 0.84, 0.34, 0.24)
		sign_label.text = display_label
		sign_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.64, 1.0))


func _can_player_interact() -> bool:
	var can_move_val: Variant = _player_in_range.get("can_move")
	if can_move_val is bool:
		return can_move_val
	return true


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_range = body
	if _can_player_interact():
		player_nearby_changed.emit(true, "[E] Baca %s" % title)


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		player_nearby_changed.emit(false, "")
