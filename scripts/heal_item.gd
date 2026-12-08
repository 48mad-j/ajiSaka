extends Area2D

signal item_collected(healed: bool, message: String)

@export var item_label: String = "Ramuan Pemulih"
@export var bonus_score_when_full: int = 50

var _is_collected: bool = false
var _bob_time: float = 0.0

@onready var visual_node: Node2D = $Visual
@onready var name_label: Label = $Visual/NameLabel


func _ready() -> void:
	name_label.text = item_label
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_bob_time += delta
	visual_node.position.y = sin(_bob_time * 4.0) * 4.0


func _on_body_entered(body: Node2D) -> void:
	if _is_collected or not body.is_in_group("player"):
		return
	_is_collected = true

	var healed: bool = false
	var message: String = ""
	if GameManager.hp < GameManager.max_hp:
		GameManager.heal_hp(1)
		healed = true
		message = "%s ditemukan! +1 HP (%d/%d)" % [item_label, GameManager.hp, GameManager.max_hp]
	else:
		GameManager.add_score(bonus_score_when_full)
		message = "%s ditemukan! HP penuh — Bonus +%d Skor!" % [item_label, bonus_score_when_full]

	GameManager.play_sfx("pickup")
	item_collected.emit(healed, message)
	queue_free()
