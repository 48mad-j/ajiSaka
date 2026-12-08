extends Area2D

@onready var foliage_outer: Polygon2D = $FoliageOuter
@onready var status_label: Label = $StatusLabel


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	status_label.text = "Semak"


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if body.has_method("enter_stealth_bush"):
		body.call("enter_stealth_bush")
	else:
		body.set("is_hidden", true)
		body.modulate.a = 0.45

	foliage_outer.color = Color(0.16, 0.56, 0.24, 0.72)
	status_label.text = "[Tersembunyi]"
	status_label.add_theme_color_override("font_color", Color(0.62, 1.0, 0.7, 1.0))


func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if body.has_method("exit_stealth_bush"):
		body.call("exit_stealth_bush")
	else:
		body.set("is_hidden", false)
		body.modulate.a = 1.0

	foliage_outer.color = Color(0.14, 0.48, 0.2, 0.62)
	status_label.text = "Semak"
	status_label.add_theme_color_override("font_color", Color(0.84, 0.96, 0.84, 0.85))
