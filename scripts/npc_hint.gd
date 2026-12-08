extends Area2D

signal player_nearby_changed(is_nearby: bool, prompt_text: String)
signal hint_opened(npc_name: String, hint_text: String, portrait: Texture2D)

const SHEET_FEMALE: Texture2D = preload("res://assets/sprites/characters/penduduk_wanita_spritesheet.png")
const SHEET_MALE: Texture2D = preload("res://assets/sprites/characters/penduduk_pria_spritesheet.png")
const PORTRAIT_FEMALE: Texture2D = preload("res://assets/sprites/portraits/penduduk_wanita_portrait.png")
const PORTRAIT_MALE: Texture2D = preload("res://assets/sprites/portraits/penduduk_pria_portrait.png")

@export var npc_name: String = "Warga Desa"
@export_multiline var hint_text: String = "Hati-hati di perjalanan!"
@export var use_female_sprite: bool = true

var _player_in_range: Node2D = null
var _bob_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var badge_label: Label = $BadgeLabel
@onready var name_label: Label = $NameLabel


func _ready() -> void:
	sprite.texture = SHEET_FEMALE if use_female_sprite else SHEET_MALE
	name_label.text = npc_name
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	_bob_time += delta
	badge_label.position.y = -76.0 + sin(_bob_time * 4.5) * 3.0


func _unhandled_input(event: InputEvent) -> void:
	if _player_in_range == null or not is_instance_valid(_player_in_range):
		return
	if not event.is_action_pressed("interact"):
		return
	if not _can_player_interact():
		return

	get_viewport().set_input_as_handled()
	GameManager.play_sfx("click")
	var portrait: Texture2D = PORTRAIT_FEMALE if use_female_sprite else PORTRAIT_MALE
	hint_opened.emit(npc_name, hint_text, portrait)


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
		player_nearby_changed.emit(true, "[E] Bicara dengan %s" % npc_name)


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		player_nearby_changed.emit(false, "")
