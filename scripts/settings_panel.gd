extends Control

signal closed()

@export var pause_tree_when_open: bool = false

var _did_pause_tree: bool = false
var _syncing_ui: bool = false

@onready var bgm_slider: HSlider = $CenterContainer/SettingsBox/MarginContainer/VBoxContainer/BgmSection/BgmSlider
@onready var bgm_percent_label: Label = $CenterContainer/SettingsBox/MarginContainer/VBoxContainer/BgmSection/BgmHeader/BgmPercentLabel
@onready var sfx_slider: HSlider = $CenterContainer/SettingsBox/MarginContainer/VBoxContainer/SfxSection/SfxSlider
@onready var sfx_percent_label: Label = $CenterContainer/SettingsBox/MarginContainer/VBoxContainer/SfxSection/SfxHeader/SfxPercentLabel
@onready var mute_check_button: CheckButton = $CenterContainer/SettingsBox/MarginContainer/VBoxContainer/MuteCheckButton
@onready var mobile_controls_check_button: CheckButton = $CenterContainer/SettingsBox/MarginContainer/VBoxContainer/MobileControlsCheckButton
@onready var test_sound_button: Button = $CenterContainer/SettingsBox/MarginContainer/VBoxContainer/ButtonRow/TestSoundButton
@onready var close_save_button: Button = $CenterContainer/SettingsBox/MarginContainer/VBoxContainer/ButtonRow/CloseSaveButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bgm_slider.value_changed.connect(_on_bgm_slider_changed)
	sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	mute_check_button.toggled.connect(_on_mute_toggled)
	mobile_controls_check_button.toggled.connect(_on_mobile_controls_toggled)
	test_sound_button.pressed.connect(_on_test_sound_pressed)
	close_save_button.pressed.connect(_on_close_save_pressed)
	GameManager.audio_settings_changed.connect(_sync_from_game_manager)
	_sync_from_game_manager()


func _exit_tree() -> void:
	if _did_pause_tree and get_tree() != null:
		get_tree().paused = false
		_did_pause_tree = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_panel(true)


func open_panel() -> void:
	_sync_from_game_manager()
	visible = true
	if pause_tree_when_open and get_tree() != null and not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true
	close_save_button.grab_focus()


func close_panel(save_changes: bool = true) -> void:
	if save_changes:
		GameManager.save_audio_settings()
	visible = false
	if _did_pause_tree and get_tree() != null:
		get_tree().paused = false
		_did_pause_tree = false
	closed.emit()


func _sync_from_game_manager() -> void:
	_syncing_ui = true
	bgm_slider.set_value_no_signal(GameManager.bgm_volume)
	sfx_slider.set_value_no_signal(GameManager.sfx_volume)
	mute_check_button.set_pressed_no_signal(GameManager.is_muted)
	mobile_controls_check_button.set_pressed_no_signal(GameManager.show_mobile_controls)
	_update_percent_labels()
	_syncing_ui = false


func _update_percent_labels() -> void:
	bgm_percent_label.text = "%d%%" % int(round(bgm_slider.value * 100.0))
	sfx_percent_label.text = "%d%%" % int(round(sfx_slider.value * 100.0))


func _on_bgm_slider_changed(new_val: float) -> void:
	if _syncing_ui:
		return
	_update_percent_labels()
	GameManager.set_bgm_volume(new_val)


func _on_sfx_slider_changed(new_val: float) -> void:
	if _syncing_ui:
		return
	_update_percent_labels()
	GameManager.set_sfx_volume(new_val)


func _on_mute_toggled(toggled_on: bool) -> void:
	if _syncing_ui:
		return
	GameManager.set_mute(toggled_on)


func _on_mobile_controls_toggled(toggled_on: bool) -> void:
	if _syncing_ui:
		return
	GameManager.set_show_mobile_controls(toggled_on)


func _on_test_sound_pressed() -> void:
	if not GameManager.play_sfx("correct"):
		GameManager.play_sfx("pickup")


func _on_close_save_pressed() -> void:
	close_panel(true)
