extends Area2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal notification_requested(message: String)
signal aksara_panel_requested()

const TEX_INACTIVE: Texture2D = preload("res://assets/sprites/props/prasasti_inactive.png")
const TEX_ACTIVE: Texture2D = preload("res://assets/sprites/props/prasasti_active.png")

@export var required_lontar: int = 3
@export var required_plates: int = 2

var is_solved: bool = false
var active_plates_count: int = 0
var _player_in_range: Node2D = null
var _pulse_time: float = 0.0

@onready var aura_circle: Polygon2D = $AuraCircle
@onready var prasasti_sprite: Sprite2D = $Visual/PrasastiSprite
@onready var status_label: Label = $Visual/StatusLabel


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if GameManager != null and not GameManager.lontar_collected.is_connected(_on_lontar_collected):
		GameManager.lontar_collected.connect(_on_lontar_collected)
	_refresh_visual_state()


func _exit_tree() -> void:
	if GameManager != null and GameManager.lontar_collected.is_connected(_on_lontar_collected):
		GameManager.lontar_collected.disconnect(_on_lontar_collected)


func _process(delta: float) -> void:
	_pulse_time += delta
	if is_solved:
		aura_circle.color = Color(0.35, 0.95, 0.55, 0.25 + 0.1 * sin(_pulse_time * 3.0))
	elif is_ready_to_open():
		aura_circle.color = Color(1.0, 0.85, 0.3, 0.24 + 0.12 * sin(_pulse_time * 4.5))
	else:
		aura_circle.color = Color(0.6, 0.65, 0.65, 0.12)
		set_process(false)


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

	if is_solved:
		notification_requested.emit("Segel Prasasti Majethi sudah terbuka!")
		return

	var has_lontars: bool = GameManager.has_all_lontar(required_lontar)
	var has_plates: bool = active_plates_count >= required_plates

	if not has_lontars and not has_plates:
		notification_requested.emit(
			"Kumpulkan %d lontar (Ha, Na, Ca) [%d/%d] & aktifkan %d Pressure Plate (Ra, Ka) [%d/%d] dahulu!" % [
				required_lontar,
				GameManager.collected_lontar.size(),
				required_lontar,
				required_plates,
				active_plates_count,
				required_plates
			]
		)
		return
	if not has_lontars:
		notification_requested.emit(
			"Kumpulkan %d gulungan lontar (Ha, Na, Ca) terlebih dahulu! (%d/%d)" % [
				required_lontar,
				GameManager.collected_lontar.size(),
				required_lontar
			]
		)
		return
	if not has_plates:
		notification_requested.emit(
			"Dorong balok batu 'Ra' & 'Ka' ke Pressure Plate yang cocok terlebih dahulu! (%d/%d)" % [
				active_plates_count,
				required_plates
			]
		)
		return

	player_nearby_changed.emit(false, "")
	aksara_panel_requested.emit()


func is_ready_to_open() -> bool:
	return GameManager.has_all_lontar(required_lontar) and active_plates_count >= required_plates


func set_active_plates_count(count: int) -> void:
	active_plates_count = count
	_refresh_visual_state()
	refresh_prompt_if_nearby()


func mark_as_solved() -> void:
	is_solved = true
	_refresh_visual_state()


func refresh_prompt_if_nearby() -> void:
	if _player_in_range != null and is_instance_valid(_player_in_range) and _can_player_interact():
		player_nearby_changed.emit(true, _get_prompt_text())


func _can_player_interact() -> bool:
	var can_move_val: Variant = _player_in_range.get("can_move")
	if can_move_val is bool:
		return can_move_val
	return true


func _get_prompt_text() -> String:
	if is_solved:
		return "[E] Prasasti (Terbuka)"
	if is_ready_to_open():
		return "[E] Buka Segel Prasasti"
	return "[E] Periksa Prasasti"


func _refresh_visual_state() -> void:
	if is_solved:
		prasasti_sprite.texture = TEX_ACTIVE
		status_label.text = "Prasasti Majethi\n[Terbuka]"
		status_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.68, 1.0))
		set_process(true)
	elif is_ready_to_open():
		prasasti_sprite.texture = TEX_ACTIVE
		status_label.text = "Prasasti Majethi\n[Siap Dibuka]"
		status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45, 1.0))
		set_process(true)
	else:
		prasasti_sprite.texture = TEX_INACTIVE
		status_label.text = "Prasasti Majethi\n(Plate: %d/%d)" % [active_plates_count, required_plates]
		status_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.86, 1.0))
		aura_circle.color = Color(0.6, 0.65, 0.65, 0.12)
		set_process(false)


func _on_lontar_collected(_aksara_name: String) -> void:
	_refresh_visual_state()
	refresh_prompt_if_nearby()


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_range = body
	if _can_player_interact():
		player_nearby_changed.emit(true, _get_prompt_text())


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		player_nearby_changed.emit(false, "")
