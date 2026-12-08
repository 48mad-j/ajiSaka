extends Area2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal torch_picked_up()
signal torch_dropped()

@export var torch_label: String = "Obor Pusaka"

var is_carried: bool = false
var _player_in_range: Node2D = null
var _flicker_time: float = 0.0

@onready var flame_outer: Polygon2D = $Visual/FlameOuter
@onready var flame_inner: Polygon2D = $Visual/FlameInner
@onready var glow_halo: Polygon2D = $Visual/GlowHalo
@onready var status_label: Label = $StatusLabel


func _ready() -> void:
	status_label.text = torch_label
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	_flicker_time += delta
	var flicker: float = sin(_flicker_time * 16.0) * 0.1 + sin(_flicker_time * 27.0) * 0.06
	flame_outer.scale = Vector2(1.0 + flicker * 0.5, 1.0 + flicker)
	flame_inner.scale = Vector2(1.0 - flicker * 0.4, 1.0 + flicker * 0.8)
	glow_halo.modulate.a = 0.24 + 0.08 * sin(_flicker_time * 11.0)


func _unhandled_input(event: InputEvent) -> void:
	if is_carried or _player_in_range == null or not is_instance_valid(_player_in_range):
		return
	if not event.is_action_pressed("interact"):
		return
	if not _can_player_interact():
		return
	if _player_in_range.has_method("is_carrying_torch") and bool(_player_in_range.call("is_carrying_torch")):
		return

	get_viewport().set_input_as_handled()
	_pick_up_by(_player_in_range)


func _pick_up_by(player: Node2D) -> void:
	if is_carried or not player.has_method("pick_up_torch"):
		return
	if not bool(player.call("pick_up_torch", self)):
		return
	is_carried = true
	z_index = 5
	status_label.visible = false
	player_nearby_changed.emit(false, "")
	GameManager.play_sfx("pickup")
	torch_picked_up.emit()


func on_dropped(drop_pos: Vector2) -> void:
	is_carried = false
	global_position = drop_pos
	z_index = 2
	status_label.visible = true
	torch_dropped.emit()
	call_deferred("_refresh_prompt_after_drop")


func _refresh_prompt_after_drop() -> void:
	if is_carried or not is_inside_tree():
		return
	for body: Node2D in get_overlapping_bodies():
		if body.is_in_group("player"):
			_player_in_range = body
			if _can_player_interact():
				player_nearby_changed.emit(true, "[E / AKSI] Angkat %s" % torch_label)
			return


func _can_player_interact() -> bool:
	var can_move_val: Variant = _player_in_range.get("can_move")
	if can_move_val is bool:
		return can_move_val
	return true


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_range = body
	if not is_carried and _can_player_interact():
		if not (body.has_method("is_carrying_torch") and bool(body.call("is_carrying_torch"))):
			player_nearby_changed.emit(true, "[E / AKSI] Angkat %s" % torch_label)


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		player_nearby_changed.emit(false, "")
