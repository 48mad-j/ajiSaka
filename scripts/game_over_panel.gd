extends CanvasLayer

signal retry_requested()

const MAIN_MENU_SCENE_PATH: String = "res://scenes/ui/main_menu.tscn"

@onready var root_control: Control = $RootControl
@onready var detail_label: Label = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/DetailLabel
@onready var retry_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/RetryButton
@onready var main_menu_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/MainMenuButton


func _ready() -> void:
	root_control.visible = false
	retry_button.pressed.connect(_on_retry_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	GameManager.game_over.connect(_on_game_over)


func _on_game_over() -> void:
	var player: Node = get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_movement_enabled"):
		player.call("set_movement_enabled", false)

	detail_label.text = "HP Aji Saka telah habis (0/%d).\nKoleksi Lontar tetap aman (%d/%d). Kamu akan kembali ke checkpoint terakhir." % [
		GameManager.max_hp,
		GameManager.collected_lontar.size(),
		GameManager.LEVEL_1_REQUIRED_LONTAR
	]
	root_control.visible = true
	retry_button.grab_focus()


func _on_retry_pressed() -> void:
	GameManager.reset_hp_for_retry()
	root_control.visible = false

	var player: Node = get_tree().get_first_node_in_group("player")
	if player != null:
		if player.has_method("respawn_at_checkpoint"):
			player.call("respawn_at_checkpoint", GameManager.checkpoint_pos)
		elif player is Node2D:
			(player as Node2D).global_position = GameManager.checkpoint_pos
		if player.has_method("set_movement_enabled"):
			player.call("set_movement_enabled", true)
		if player.has_method("start_invincibility"):
			player.call("start_invincibility", 1.5)

	retry_requested.emit()


func _on_main_menu_pressed() -> void:
	root_control.visible = false
	GameManager.play_bgm("gamelan_bgm")
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
