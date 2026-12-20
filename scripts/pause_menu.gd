extends CanvasLayer

signal pause_opened()
signal pause_closed()
signal settings_requested()
signal checkpoint_retry_requested()

const MAIN_MENU_SCENE_PATH: String = "res://scenes/ui/main_menu.tscn"
const BLOCKING_MODAL_NAMES: PackedStringArray = [
	"AksaraPanel",
	"DialoguePanel",
	"SettingsPanel",
	"LevelCompletePanel",
	"BossIntroPanel",
	"InfoOverlay"
]

@onready var root_control: Control = $RootControl
@onready var subtitle_label: Label = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/SubtitleLabel
@onready var resume_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonContainer/ResumeButton
@onready var settings_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonContainer/SettingsButton
@onready var retry_checkpoint_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonContainer/RetryCheckpointButton
@onready var main_menu_button: Button = $RootControl/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonContainer/MainMenuButton

var _did_pause_tree: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_control.visible = false
	resume_button.pressed.connect(_on_resume_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	retry_checkpoint_button.pressed.connect(_on_retry_checkpoint_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)


func _exit_tree() -> void:
	if _did_pause_tree and get_tree() != null:
		get_tree().paused = false
		_did_pause_tree = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return

	if root_control.visible:
		if _is_settings_panel_open():
			return
		get_viewport().set_input_as_handled()
		close_pause()
		return

	if _is_blocked_by_other_modal():
		return

	get_viewport().set_input_as_handled()
	open_pause()


func is_pause_open() -> bool:
	return root_control.visible


func toggle_pause() -> void:
	if root_control.visible:
		if not _is_settings_panel_open():
			close_pause()
	else:
		if not _is_blocked_by_other_modal():
			open_pause()


func open_pause() -> void:
	if root_control.visible:
		return

	var level_names: Dictionary = {
		1: "Level 1 — Pulau Majethi",
		2: "Level 2 — Desa Medangkamulan",
		3: "Level 3 — Istana Medangkamulan"
	}
	var lvl_title: String = str(level_names.get(GameManager.current_level, "Level %d" % GameManager.current_level))
	var final_s: int = int(round(AksaraLearningManager.get_final_score())) if AksaraLearningManager != null else 0
	subtitle_label.text = "%s  |  HP: %d/%d  |  Skor: %d/100" % [lvl_title, GameManager.hp, GameManager.max_hp, final_s]

	root_control.visible = true
	if get_tree() != null and not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true
	GameManager.set_state(GameManager.GameState.PAUSED)
	resume_button.grab_focus()
	pause_opened.emit()


func close_pause() -> void:
	if not root_control.visible:
		return
	root_control.visible = false
	if get_tree() != null:
		get_tree().paused = false
	_did_pause_tree = false
	if GameManager.state == GameManager.GameState.PAUSED:
		GameManager.set_state(GameManager.GameState.PLAYING)
	pause_closed.emit()


func focus_primary_button() -> void:
	if root_control.visible:
		resume_button.grab_focus()


func _on_resume_pressed() -> void:
	close_pause()


func _on_settings_pressed() -> void:
	settings_requested.emit()


func _on_retry_checkpoint_pressed() -> void:
	close_pause()
	GameManager.reset_hp_for_retry()

	var player: Node = get_tree().get_first_node_in_group("player")
	if player != null:
		if GameManager.checkpoint_pos != Vector2.ZERO:
			if player.has_method("respawn_at_checkpoint"):
				player.call("respawn_at_checkpoint", GameManager.checkpoint_pos)
			elif player is Node2D:
				(player as Node2D).global_position = GameManager.checkpoint_pos
		if player.has_method("set_movement_enabled"):
			player.call("set_movement_enabled", true)
		if player.has_method("start_invincibility"):
			player.call("start_invincibility", 1.5)

	checkpoint_retry_requested.emit()


func _on_main_menu_pressed() -> void:
	if GameManager.hp > 0 and SaveManager != null:
		SaveManager.save_game()
	root_control.visible = false
	if get_tree() != null:
		get_tree().paused = false
	_did_pause_tree = false
	GameManager.set_state(GameManager.GameState.PLAYING)
	AudioManager.play_bgm("gamelan_bgm")
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func _is_settings_panel_open() -> bool:
	var scene_root: Node = get_tree().current_scene if get_tree() != null else null
	if scene_root == null:
		return false
	return _has_visible_named_control(scene_root, PackedStringArray(["SettingsPanel"]))


func _is_blocked_by_other_modal() -> bool:
	if GameManager.state == GameManager.GameState.GAMEOVER or GameManager.state == GameManager.GameState.CUTSCENE:
		return true
	var scene_root: Node = get_tree().current_scene if get_tree() != null else null
	if scene_root == null:
		return false
	return _has_visible_blocking_node(scene_root)


func _has_visible_named_control(node: Node, names: PackedStringArray) -> bool:
	if node == self:
		return false
	if node is Control:
		var ctrl: Control = node as Control
		if names.has(ctrl.name) and ctrl.visible:
			return true
	for child: Node in node.get_children():
		if _has_visible_named_control(child, names):
			return true
	return false


func _has_visible_blocking_node(node: Node) -> bool:
	if node == self:
		return false
	if node is Control:
		var ctrl: Control = node as Control
		if ctrl.name == "AksaraPanel" and ctrl.visible:
			var allow_close_val: Variant = ctrl.get("allow_close")
			if allow_close_val is bool and allow_close_val:
				return true
		elif BLOCKING_MODAL_NAMES.has(ctrl.name) and ctrl.visible:
			return true
		if ctrl.name == "RootControl" and ctrl.get_parent() != null:
			var p_name: String = ctrl.get_parent().name
			if (p_name == "GameOverPanel" or p_name == "EncyclopediaPanel" or p_name == "InventoryPanel") and ctrl.visible:
				return true
	for child: Node in node.get_children():
		if _has_visible_blocking_node(child):
			return true
	return false
