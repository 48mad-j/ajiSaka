extends Area2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal picked_up(aksara_name: String)

@export var aksara_name: String = "Ha"
@export var pickup_on_close_touch: bool = true
@export var touch_pickup_distance: float = 24.0

var _player_in_range: Node2D = null
var _is_collected: bool = false
var _bob_time: float = 0.0

@onready var visual_node: Node2D = $Visual
@onready var aksara_label: Label = $Visual/AksaraLabel


func _ready() -> void:
	aksara_label.text = aksara_name
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	_bob_time += delta
	visual_node.position.y = sin(_bob_time * 3.6) * 4.0

	if _is_collected or _player_in_range == null or not is_instance_valid(_player_in_range):
		return

	if pickup_on_close_touch and _can_player_interact():
		if global_position.distance_to(_player_in_range.global_position) <= touch_pickup_distance:
			_collect()


func _unhandled_input(event: InputEvent) -> void:
	if _is_collected or _player_in_range == null or not is_instance_valid(_player_in_range):
		return
	if event.is_action_pressed("interact") and _can_player_interact():
		get_viewport().set_input_as_handled()
		if _player_in_range.has_method("mark_interact_consumed"):
			_player_in_range.call("mark_interact_consumed")
		_collect()


func _can_player_interact() -> bool:
	var can_move_val: Variant = _player_in_range.get("can_move")
	if can_move_val is bool:
		return can_move_val
	return true


func _on_body_entered(body: Node2D) -> void:
	if _is_collected or not body.is_in_group("player"):
		return
	_player_in_range = body
	player_nearby_changed.emit(true, "[E] Ambil Lontar '%s'" % aksara_name)


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		player_nearby_changed.emit(false, "")


func _collect() -> void:
	if _is_collected:
		return
	_is_collected = true
	_player_in_range = null
	player_nearby_changed.emit(false, "")
	GameManager.collect_lontar(aksara_name)
	picked_up.emit(aksara_name)
	queue_free()
