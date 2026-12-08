extends Area2D

signal plate_activated(is_active: bool)

@export var required_aksara: String = "Ra"

var is_activated: bool = false

@onready var pad_bg: ColorRect = $PadBg
@onready var pad_inner: ColorRect = $PadInner
@onready var plate_label: Label = $PlateLabel


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_refresh_visual()


func _refresh_visual() -> void:
	if is_activated:
		pad_bg.color = Color(0.16, 0.72, 0.34, 0.95)
		pad_inner.color = Color(0.4, 1.0, 0.56, 0.92)
		plate_label.text = "Plate %s [Aktif]" % required_aksara
		plate_label.add_theme_color_override("font_color", Color(0.56, 1.0, 0.68, 1.0))
	else:
		pad_bg.color = Color(0.32, 0.3, 0.26, 0.92)
		pad_inner.color = Color(0.52, 0.45, 0.32, 0.8)
		plate_label.text = "Plate: %s" % required_aksara
		plate_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.68, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if is_activated:
		return
	var block_aksara: Variant = body.get("aksara_label")
	if block_aksara is String and block_aksara == required_aksara:
		is_activated = true
		_refresh_visual()
		if body.has_method("lock_to_plate"):
			body.call("lock_to_plate", global_position)
		GameManager.play_sfx("correct")
		plate_activated.emit(true)
