extends Control

const OPENING_CUTSCENE_SCENE_PATH: String = "res://scenes/cutscenes/opening_cutscene.tscn"

@onready var start_button: Button = $CenterContainer/MenuPanel/MarginContainer/VBoxContainer/ButtonContainer/StartButton
@onready var instructions_button: Button = $CenterContainer/MenuPanel/MarginContainer/VBoxContainer/ButtonContainer/InstructionsButton
@onready var settings_button: Button = $CenterContainer/MenuPanel/MarginContainer/VBoxContainer/ButtonContainer/SettingsButton
@onready var quit_button: Button = $CenterContainer/MenuPanel/MarginContainer/VBoxContainer/ButtonContainer/QuitButton
@onready var instructions_overlay: ColorRect = $InstructionsOverlay
@onready var close_instructions_button: Button = $InstructionsOverlay/CenterContainer/InstructionsPanel/MarginContainer/VBoxContainer/CloseInstructionsButton
@onready var settings_panel: Control = $SettingsPanel


func _ready() -> void:
	GameManager.play_bgm("gamelan_bgm")
	instructions_overlay.visible = false
	settings_panel.visible = false
	start_button.pressed.connect(_on_start_pressed)
	instructions_button.pressed.connect(_on_instructions_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	close_instructions_button.pressed.connect(_on_close_instructions_pressed)
	settings_panel.connect("closed", _on_settings_closed)
	start_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if instructions_overlay.visible and event.is_action_pressed("ui_cancel"):
		instructions_overlay.visible = false
		instructions_button.grab_focus()
		get_viewport().set_input_as_handled()


func _on_start_pressed() -> void:
	GameManager.start_new_game()
	get_tree().change_scene_to_file(OPENING_CUTSCENE_SCENE_PATH)


func _on_instructions_pressed() -> void:
	instructions_overlay.visible = true
	close_instructions_button.grab_focus()


func _on_close_instructions_pressed() -> void:
	instructions_overlay.visible = false
	instructions_button.grab_focus()


func _on_settings_pressed() -> void:
	settings_panel.call("open_panel")


func _on_settings_closed() -> void:
	settings_button.grab_focus()


func _on_quit_pressed() -> void:
	get_tree().quit()
