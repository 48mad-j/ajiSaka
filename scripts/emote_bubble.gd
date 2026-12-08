extends Node2D

@onready var bubble_pivot: Node2D = $BubblePivot
@onready var bubble_fill: Polygon2D = $BubblePivot/BubbleFill
@onready var icon_label: Label = $BubblePivot/IconLabel

var _active_tween: Tween = null
var _emote_token: int = 0


func _ready() -> void:
	visible = false
	bubble_pivot.scale = Vector2.ONE


func show_emote(emote_text: String, duration: float = 1.6) -> void:
	_emote_token += 1
	var my_token: int = _emote_token

	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	icon_label.text = emote_text
	_apply_emote_style(emote_text)

	visible = true
	modulate = Color(1.0, 1.0, 1.0, 1.0)
	bubble_pivot.position = Vector2(0.0, 6.0)
	bubble_pivot.scale = Vector2(0.12, 0.12)

	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.tween_property(bubble_pivot, "scale", Vector2(1.18, 1.18), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(bubble_pivot, "position:y", -4.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.chain().tween_property(bubble_pivot, "scale", Vector2(1.0, 1.0), 0.1).set_trans(Tween.TRANS_SINE)
	_active_tween.parallel().tween_property(bubble_pivot, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_SINE)

	if duration > 0.0:
		await get_tree().create_timer(duration).timeout
		if not is_inside_tree() or my_token != _emote_token:
			return
		var fade_tween: Tween = create_tween()
		fade_tween.set_parallel(true)
		fade_tween.tween_property(self, "modulate:a", 0.0, 0.18)
		fade_tween.tween_property(bubble_pivot, "scale", Vector2(0.65, 0.65), 0.18)
		await fade_tween.finished
		if is_inside_tree() and my_token == _emote_token:
			visible = false
			modulate.a = 1.0
			bubble_pivot.scale = Vector2.ONE


func hide_emote() -> void:
	_emote_token += 1
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	visible = false
	modulate = Color(1.0, 1.0, 1.0, 1.0)
	bubble_pivot.scale = Vector2.ONE
	bubble_pivot.position = Vector2.ZERO


func _apply_emote_style(emote_text: String) -> void:
	match emote_text:
		"!":
			icon_label.add_theme_color_override("font_color", Color(0.9, 0.16, 0.12, 1.0))
			icon_label.add_theme_font_size_override("font_size", 26)
			bubble_fill.color = Color(1.0, 0.96, 0.86, 0.98)
		"?":
			icon_label.add_theme_color_override("font_color", Color(0.14, 0.44, 0.84, 1.0))
			icon_label.add_theme_font_size_override("font_size", 25)
			bubble_fill.color = Color(0.94, 0.97, 1.0, 0.98)
		"...":
			icon_label.add_theme_color_override("font_color", Color(0.36, 0.28, 0.42, 1.0))
			icon_label.add_theme_font_size_override("font_size", 22)
			bubble_fill.color = Color(0.95, 0.93, 0.96, 0.96)
		_:
			icon_label.add_theme_color_override("font_color", Color(0.28, 0.18, 0.08, 1.0))
			icon_label.add_theme_font_size_override("font_size", 22)
			bubble_fill.color = Color(0.99, 0.96, 0.88, 0.98)
