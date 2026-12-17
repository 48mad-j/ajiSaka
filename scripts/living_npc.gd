extends CharacterBody2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal dialogue_requested(npc_node: Node)

@export var npc_id: String = ""
@export var npc_name: String = "Warga Desa"
@export var sprite_texture: Texture2D = null
@export var portrait_texture: Texture2D = null
@export_range(0, 3) var facing_row: int = 0
@export var initial_emote: String = ""
@export_multiline var ambient_text_before: String = ""
@export_multiline var ambient_text_after: String = ""
@export_multiline var dialogue_before: String = ""
@export_multiline var dialogue_after: String = ""
@export var completion_flag: String = ""

var mission_completed: bool = false

var _player_in_interact: Node2D = null
var _player_in_ambient: bool = false
var _base_sprite_y: float = -4.0
var _idle_tween: Tween = null
var _ambient_tween: Tween = null

@onready var sprite: Sprite2D = $Visual/Sprite2D
@onready var name_label: Label = $NameLabel
@onready var emote_bubble: Node2D = $EmoteBubble
@onready var ambient_panel: PanelContainer = $AmbientBubble
@onready var ambient_label: Label = $AmbientBubble/AmbientLabel
@onready var interact_zone: Area2D = $InteractZone
@onready var ambient_zone: Area2D = $AmbientZone


func _ready() -> void:
	name_label.text = npc_name
	if sprite_texture != null:
		sprite.texture = sprite_texture
	sprite.frame_coords = Vector2i(0, clampi(facing_row, 0, 3))
	_base_sprite_y = sprite.position.y

	ambient_panel.visible = false
	ambient_panel.modulate.a = 0.0

	if not initial_emote.is_empty():
		set_emote(initial_emote)

	if DialogueManager != null:
		if not DialogueManager.flag_changed.is_connected(_on_dialogue_flag_changed):
			DialogueManager.flag_changed.connect(_on_dialogue_flag_changed)
		if not completion_flag.strip_edges().is_empty() and bool(DialogueManager.get_flag(completion_flag, false)):
			set_mission_completed(true)
			clear_emote()

	interact_zone.body_entered.connect(_on_interact_body_entered)
	interact_zone.body_exited.connect(_on_interact_body_exited)
	ambient_zone.body_entered.connect(_on_ambient_body_entered)
	ambient_zone.body_exited.connect(_on_ambient_body_exited)

	_start_idle_bob()


func _exit_tree() -> void:
	if _idle_tween != null and _idle_tween.is_valid():
		_idle_tween.kill()
	if _ambient_tween != null and _ambient_tween.is_valid():
		_ambient_tween.kill()
	if DialogueManager != null and DialogueManager.flag_changed.is_connected(_on_dialogue_flag_changed):
		DialogueManager.flag_changed.disconnect(_on_dialogue_flag_changed)


func _start_idle_bob() -> void:
	if _idle_tween != null and _idle_tween.is_valid():
		_idle_tween.kill()
	_idle_tween = create_tween()
	_idle_tween.set_loops()
	_idle_tween.tween_property(sprite, "position:y", _base_sprite_y - 2.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tween.tween_property(sprite, "position:y", _base_sprite_y + 0.5, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _unhandled_input(event: InputEvent) -> void:
	if _player_in_interact == null or not is_instance_valid(_player_in_interact):
		return
	if not event.is_action_pressed("interact"):
		return
	if not _can_player_interact():
		return

	get_viewport().set_input_as_handled()
	if _player_in_interact.has_method("mark_interact_consumed"):
		_player_in_interact.call("mark_interact_consumed")
	_face_toward(_player_in_interact.global_position)
	dialogue_requested.emit(self)


func set_emote(emote_text: String) -> void:
	if emote_bubble == null:
		return
	if emote_text.is_empty():
		emote_bubble.call("hide_emote")
	else:
		emote_bubble.call("show_emote", emote_text, 0.0)


func clear_emote() -> void:
	if emote_bubble != null:
		emote_bubble.call("hide_emote")


func set_mission_completed(done: bool) -> void:
	mission_completed = done
	if _player_in_ambient:
		var active_ambient: String = get_active_ambient_text()
		if not active_ambient.is_empty():
			ambient_label.text = active_ambient
			_show_ambient_bubble()
		else:
			_hide_ambient_bubble()


func _on_dialogue_flag_changed(flag_name: String, value: Variant) -> void:
	if completion_flag.strip_edges().is_empty():
		return
	if flag_name == completion_flag.strip_edges():
		var is_done: bool = bool(value)
		set_mission_completed(is_done)
		if is_done:
			clear_emote()


func get_active_dialogue() -> String:
	if mission_completed and not dialogue_after.is_empty():
		return dialogue_after
	return dialogue_before


func get_active_ambient_text() -> String:
	if mission_completed and not ambient_text_after.is_empty():
		return ambient_text_after
	return ambient_text_before


func _face_toward(target_pos: Vector2) -> void:
	var dir: Vector2 = target_pos - global_position
	if dir.is_zero_approx():
		return
	var row: int = 0
	if absf(dir.x) > absf(dir.y):
		row = 2 if dir.x > 0.0 else 1
	else:
		row = 0 if dir.y >= 0.0 else 3
	sprite.frame_coords = Vector2i(0, row)


func _show_ambient_bubble() -> void:
	var txt: String = get_active_ambient_text()
	if txt.is_empty():
		return
	ambient_label.text = txt
	ambient_panel.visible = true
	if _ambient_tween != null and _ambient_tween.is_valid():
		_ambient_tween.kill()
	_ambient_tween = create_tween()
	_ambient_tween.tween_property(ambient_panel, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)


func _hide_ambient_bubble() -> void:
	if not ambient_panel.visible:
		return
	if _ambient_tween != null and _ambient_tween.is_valid():
		_ambient_tween.kill()
	_ambient_tween = create_tween()
	_ambient_tween.tween_property(ambient_panel, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE)
	_ambient_tween.tween_callback(func() -> void:
		if is_instance_valid(ambient_panel) and not _player_in_ambient:
			ambient_panel.visible = false
	)


func _can_player_interact() -> bool:
	var can_move_val: Variant = _player_in_interact.get("can_move")
	if can_move_val is bool:
		return can_move_val
	return true


func _on_interact_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_interact = body
	if _can_player_interact():
		player_nearby_changed.emit(true, "[E / AKSI] Bicara dengan %s" % npc_name)


func _on_interact_body_exited(body: Node2D) -> void:
	if body == _player_in_interact:
		_player_in_interact = null
		player_nearby_changed.emit(false, "")


func _on_ambient_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_ambient = true
	_show_ambient_bubble()


func _on_ambient_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_ambient = false
	_hide_ambient_bubble()
