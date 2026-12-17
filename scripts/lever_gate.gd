extends Node2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal gate_opened()

@export var gate_offset: Vector2 = Vector2(0, -140)
@export var gate_size: Vector2 = Vector2(180, 32)
@export var gate_label_text: String = "Pagar Candi"

var is_open: bool = false
var _player_in_range: Node2D = null

@onready var lever_zone: Area2D = $LeverZone
@onready var lever_arm: Polygon2D = $LeverZone/LeverArm
@onready var lever_knob: Polygon2D = $LeverZone/LeverArm/LeverKnob
@onready var lever_label: Label = $LeverZone/LeverLabel
@onready var gate_body: StaticBody2D = $GateBody
@onready var gate_bar_visual: ColorRect = $GateBody/GateBarVisual
@onready var gate_label: Label = $GateBody/GateLabel
@onready var gate_collision: CollisionShape2D = $GateBody/CollisionShape2D


func _ready() -> void:
	gate_body.position = gate_offset
	var rect_shape: RectangleShape2D = RectangleShape2D.new()
	rect_shape.size = gate_size
	gate_collision.shape = rect_shape

	gate_bar_visual.offset_left = -gate_size.x * 0.5
	gate_bar_visual.offset_right = gate_size.x * 0.5
	gate_bar_visual.offset_top = -gate_size.y * 0.5
	gate_bar_visual.offset_bottom = gate_size.y * 0.5
	gate_label.text = gate_label_text

	lever_zone.body_entered.connect(_on_lever_body_entered)
	lever_zone.body_exited.connect(_on_lever_body_exited)
	_apply_state(false)


func _unhandled_input(event: InputEvent) -> void:
	if is_open or _player_in_range == null or not is_instance_valid(_player_in_range):
		return
	if not event.is_action_pressed("interact"):
		return
	if not _can_player_interact():
		return

	get_viewport().set_input_as_handled()
	if _player_in_range.has_method("mark_interact_consumed"):
		_player_in_range.call("mark_interact_consumed")
	open_gate()


func open_gate() -> void:
	if is_open:
		return
	is_open = true
	gate_collision.set_deferred("disabled", true)
	player_nearby_changed.emit(false, "")
	GameManager.play_sfx("correct")
	_apply_state(true)
	gate_opened.emit()


func _apply_state(animated: bool) -> void:
	if is_open:
		lever_knob.color = Color(0.32, 0.98, 0.48, 1.0)
		lever_label.text = "Tuas Aktif ✓"
		lever_label.add_theme_color_override("font_color", Color(0.56, 1.0, 0.68, 1.0))
		gate_label.text = "%s [Terbuka]" % gate_label_text
		if animated:
			var tween: Tween = create_tween()
			tween.set_parallel(true)
			tween.tween_property(lever_arm, "rotation_degrees", 34.0, 0.22).set_trans(Tween.TRANS_BACK)
			tween.tween_property(gate_body, "modulate:a", 0.0, 0.35)
			tween.chain().tween_callback(func() -> void:
				if is_instance_valid(gate_body):
					gate_body.visible = false
			)
		else:
			lever_arm.rotation_degrees = 34.0
			gate_body.visible = false
	else:
		lever_arm.rotation_degrees = -34.0
		lever_knob.color = Color(0.95, 0.36, 0.26, 1.0)
		lever_label.text = "Tuas Pagar"
		lever_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62, 1.0))
		gate_body.visible = true
		gate_body.modulate.a = 1.0


func _can_player_interact() -> bool:
	var can_move_val: Variant = _player_in_range.get("can_move")
	if can_move_val is bool:
		return can_move_val
	return true


func _on_lever_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_range = body
	if not is_open and _can_player_interact():
		player_nearby_changed.emit(true, "[E] Tarik Tuas (%s)" % gate_label_text)


func _on_lever_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		player_nearby_changed.emit(false, "")
