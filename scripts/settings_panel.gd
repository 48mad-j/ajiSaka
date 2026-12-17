extends Control

signal closed()

@export var pause_tree_when_open: bool = false

var _did_pause_tree: bool = false
var _syncing_ui: bool = false

@onready var master_slider: HSlider = $CenterContainer/SettingsBox/MarginContainer/VBoxContainer/MasterSection/MasterSlider
@onready var master_percent_label: Label = $CenterContainer/SettingsBox/MarginContainer/VBoxContainer/MasterSection/MasterHeader/MasterPercentLabel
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
	master_slider.value_changed.connect(_on_master_slider_changed)
	bgm_slider.value_changed.connect(_on_bgm_slider_changed)
	sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	mute_check_button.toggled.connect(_on_mute_toggled)
	mobile_controls_check_button.toggled.connect(_on_mobile_controls_toggled)
	test_sound_button.pressed.connect(_on_test_sound_pressed)
	close_save_button.pressed.connect(_on_close_save_pressed)
	if AudioManager != null and not AudioManager.audio_settings_changed.is_connected(_sync_from_audio_manager):
		AudioManager.audio_settings_changed.connect(_sync_from_audio_manager)
	_sync_from_audio_manager()


func _exit_tree() -> void:
	if AudioManager != null and AudioManager.audio_settings_changed.is_connected(_sync_from_audio_manager):
		AudioManager.audio_settings_changed.disconnect(_sync_from_audio_manager)
	if _did_pause_tree and get_tree() != null:
		get_tree().paused = false
		_did_pause_tree = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close_panel(true)


func open_panel() -> void:
	_sync_from_audio_manager()
	visible = true
	if pause_tree_when_open and get_tree() != null and not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true
	close_save_button.grab_focus()


func close_panel(save_changes: bool = true) -> void:
	if save_changes:
		AudioManager.save_audio_settings()
	visible = false
	if _did_pause_tree and get_tree() != null:
		get_tree().paused = false
		_did_pause_tree = false
	closed.emit()


func _sync_from_audio_manager() -> void:
	_syncing_ui = true
	master_slider.set_value_no_signal(AudioManager.master_volume)
	bgm_slider.set_value_no_signal(AudioManager.bgm_volume)
	sfx_slider.set_value_no_signal(AudioManager.sfx_volume)
	mute_check_button.set_pressed_no_signal(AudioManager.is_muted)
	mobile_controls_check_button.set_pressed_no_signal(AudioManager.show_mobile_controls)
	_update_percent_labels()
	_syncing_ui = false


func _update_percent_labels() -> void:
	master_percent_label.text = "%d%%" % int(round(master_slider.value * 100.0))
	bgm_percent_label.text = "%d%%" % int(round(bgm_slider.value * 100.0))
	sfx_percent_label.text = "%d%%" % int(round(sfx_slider.value * 100.0))


func _on_master_slider_changed(new_val: float) -> void:
	if _syncing_ui:
		return
	_update_percent_labels()
	AudioManager.set_master_volume(new_val)


func _on_bgm_slider_changed(new_val: float) -> void:
	if _syncing_ui:
		return
	_update_percent_labels()
	AudioManager.set_bgm_volume(new_val)


func _on_sfx_slider_changed(new_val: float) -> void:
	if _syncing_ui:
		return
	_update_percent_labels()
	AudioManager.set_sfx_volume(new_val)


func _on_mute_toggled(toggled_on: bool) -> void:
	if _syncing_ui:
		return
	AudioManager.set_mute(toggled_on)


func _on_mobile_controls_toggled(toggled_on: bool) -> void:
	if _syncing_ui:
		return
	AudioManager.set_show_mobile_controls(toggled_on)


func _on_test_sound_pressed() -> void:
	if not AudioManager.play_sfx("correct"):
		AudioManager.play_sfx("pickup")


func _on_close_save_pressed() -> void:
	close_panel(true)
