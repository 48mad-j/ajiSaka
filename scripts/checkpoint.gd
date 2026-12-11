extends Area2D

signal checkpoint_activated(checkpoint_pos: Vector2, message: String)

@export var checkpoint_name: String = "Checkpoint"
@export var checkpoint_id: String = ""

var is_activated: bool = false
var _ready_physics_frame: int = 0

@onready var aura_circle: Polygon2D = $AuraCircle
@onready var obor_sprite: Sprite2D = $Visual/OborSprite
@onready var status_label: Label = $Visual/StatusLabel


func _ready() -> void:
	_ready_physics_frame = Engine.get_physics_frames()
	body_entered.connect(_on_body_entered)
	_refresh_visual()


func activate(silent: bool = false) -> void:
	is_activated = true
	var cid: String = checkpoint_id.strip_edges()
	if cid.is_empty():
		cid = "level%d_%s" % [GameManager.current_level, name.to_snake_case()]
	GameManager.set_checkpoint(global_position, cid, not silent)
	_refresh_visual()
	if not silent:
		checkpoint_activated.emit(global_position, "Checkpoint Tersimpan")


func _refresh_visual() -> void:
	if is_activated:
		obor_sprite.modulate = Color(0.78, 1.0, 0.82, 1.0)
		aura_circle.color = Color(0.24, 0.94, 0.44, 0.28)
		status_label.text = "%s\n[Tersimpan]" % checkpoint_name
		status_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.66, 1.0))
	else:
		obor_sprite.modulate = Color(0.75, 0.72, 0.68, 0.85)
		aura_circle.color = Color(0.84, 0.7, 0.34, 0.16)
		status_label.text = checkpoint_name
		status_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if Engine.get_physics_frames() <= _ready_physics_frame + 2:
		return
	if body.global_position.distance_to(global_position) > 140.0:
		return
	if not is_activated or not GameManager.checkpoint_pos.is_equal_approx(global_position):
		activate(false)
