extends Control

signal dialogue_resolved(earned_score: int, mistakes: int)
signal branch_choice_selected(choice_id: String, npc_node: Node)
signal panel_closed()

const REWARD_SCORE: int = 150

const DIALOGUE_STAGES: Array[Dictionary] = [
	{
		"story": "Dora: \"Sembada, Tuan Aji Saka memerintahkanku mengambil keris pusaka ini kembali ke Medangkamulan!\"\n\nSembada: \"Tidak mungkin, Dora! Tuan Aji Saka berpesan tegas kepadaku agar tidak menyerahkan pusaka ini kepada siapa pun selain dirinya sendiri!\"\n\nNarator: Emosi keduanya memuncak karena merasa sama-sama memegang amanah. Bagaimana Aji Saka meredakan ketegangan ini?",
		"wise_text": "1) [Empati & Dengarkan] Tenangkan keduanya dahulu dan minta masing-masing menceritakan pesan yang mereka terima.",
		"blame_text": "2) [Salahkan Pihak] Tegur Sembada karena dianggap keras kepala dan menghalangi perintah Dora.",
		"wise_feedback": "Bagus! Emosi Dora & Sembada turun drastis (-50). Keduanya mau menurunkan senjata dan mendengarkan penjelasanmu.",
		"blame_feedback": "Kurang tepat! Menyalahkan salah satu pihak justru meningkatkan emosi mereka. Keduanya sama-sama setia pada pesan yang diterima — komunikasi yang jelas lebih dibutuhkan!"
	},
	{
		"story": "Dora: \"Jadi Tuan Aji Saka dulu memang berpesan langsung kepadamu, Sembada?\"\n\nSembada: \"Benar, Dora. Aku tidak bermaksud membangkang, aku hanya takut mengkhianati amanah Tuan kita.\"\n\nNarator: Sekarang keduanya siap mendengar. Bagaimana Aji Saka menyelesaikan kesalahpahaman ini agar mereka berdamai sepenuhnya?",
		"wise_text": "1) [Luruskan Amanah] Akui bahwa kesalahpahaman berasal dari pesan yang kurang utuh, hargai kesetiaan keduanya, dan damaikan mereka.",
		"blame_text": "2) [Marahi Keduanya] Salahkan Dora & Sembada karena terlalu cepat emosi dan tidak sabar menunggu.",
		"wise_feedback": "Luar biasa! Emosi mereda hingga 0 — Dora dan Sembada berdamai! Kesetiaan amanah harus selalu disertai komunikasi yang jelas. (+150 Skor)",
		"blame_feedback": "Kurang tepat! Memarahi utusan yang setia justru memicu kembali ketegangan. Komunikasi yang jernih dan saling menghargai adalah kunci perdamaian!"
	}
]

var _is_branch_mode: bool = false
var _branch_choices: Array[Dictionary] = []
var _active_npc: Node = null

var _is_resolved: bool = false
var _wrong_choices: int = 0
var _stage_index: int = 0
var _emotion_value: int = 100

@onready var title_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TitleLabel
@onready var dora_portrait: TextureRect = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/PortraitRow/DoraPortrait
@onready var keris_icon: TextureRect = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/PortraitRow/KerisIcon
@onready var sembada_portrait: TextureRect = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/PortraitRow/SembadaPortrait
@onready var npc_portrait: TextureRect = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/PortraitRow/NpcPortrait
@onready var emotion_box: VBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/EmotionBox
@onready var emotion_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/EmotionBox/EmotionHeader/EmotionLabel
@onready var stage_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/EmotionBox/EmotionHeader/StageLabel
@onready var emotion_bar: ProgressBar = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/EmotionBox/EmotionProgressBar
@onready var dialogue_text: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/StoryPanel/DialogueText
@onready var feedback_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/FeedbackLabel
@onready var wise_choice_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ChoiceContainer/WiseChoiceButton
@onready var hasty_choice_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ChoiceContainer/HastyChoiceButton
@onready var third_choice_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ChoiceContainer/ThirdChoiceButton
@onready var close_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/CloseButton

var _choice_buttons: Array[Button] = []


func _ready() -> void:
	_choice_buttons = [wise_choice_button, hasty_choice_button, third_choice_button]
	wise_choice_button.pressed.connect(_on_choice_button_pressed.bind(0))
	hasty_choice_button.pressed.connect(_on_choice_button_pressed.bind(1))
	third_choice_button.pressed.connect(_on_choice_button_pressed.bind(2))
	close_button.pressed.connect(_on_close_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if visible and (not _is_resolved or _is_branch_mode) and event.is_action_pressed("ui_cancel"):
		close_panel()
		get_viewport().set_input_as_handled()


func open_dialogue() -> void:
	_is_branch_mode = false
	_branch_choices.clear()
	_active_npc = null
	_is_resolved = false
	_wrong_choices = 0
	_stage_index = 0
	_emotion_value = 100

	title_label.text = "Perselisihan Dora & Sembada — Amanah Pusaka"
	dora_portrait.visible = true
	keris_icon.visible = true
	sembada_portrait.visible = true
	npc_portrait.visible = false
	emotion_box.visible = true

	wise_choice_button.visible = true
	hasty_choice_button.visible = true
	third_choice_button.visible = false
	wise_choice_button.disabled = false
	hasty_choice_button.disabled = false
	close_button.disabled = false

	_apply_stage(0, true)
	_update_emotion_ui(false)
	visible = true
	wise_choice_button.grab_focus()


func open_branching_dialogue(
	title_text: String,
	body_text: String,
	choices: Array[Dictionary],
	portrait_tex: Texture2D = null,
	npc_node: Node = null
) -> void:
	_is_branch_mode = true
	_branch_choices = choices.duplicate(true)
	_active_npc = npc_node
	_is_resolved = false

	title_label.text = title_text
	dora_portrait.visible = false
	keris_icon.visible = false
	sembada_portrait.visible = false
	if portrait_tex != null:
		npc_portrait.texture = portrait_tex
		npc_portrait.visible = true
	else:
		npc_portrait.visible = false
	emotion_box.visible = false

	dialogue_text.text = body_text
	feedback_label.text = "Pilih topik pembicaraan di bawah, atau tekan Tutup untuk melanjutkan petualangan." if not _branch_choices.is_empty() else "Tekan Tutup untuk melanjutkan petualangan."
	feedback_label.add_theme_color_override("font_color", Color(0.86, 0.92, 0.84, 1.0))

	for i: int in range(_choice_buttons.size()):
		var btn: Button = _choice_buttons[i]
		if i < _branch_choices.size():
			btn.text = str(_branch_choices[i].get("label", "Pilihan %d" % (i + 1)))
			btn.visible = true
			btn.disabled = false
		else:
			btn.visible = false

	close_button.disabled = false
	visible = true
	if not _branch_choices.is_empty():
		_choice_buttons[0].grab_focus()
	else:
		close_button.grab_focus()


func show_branch_reply(reply_text: String, feedback_text: String = "", color: Color = Color(0.56, 0.96, 0.64, 1.0)) -> void:
	if not reply_text.is_empty():
		dialogue_text.text = reply_text
	if not feedback_text.is_empty():
		feedback_label.text = feedback_text
		feedback_label.add_theme_color_override("font_color", color)


func close_panel() -> void:
	visible = false
	panel_closed.emit()


func _apply_stage(idx: int, reset_feedback: bool) -> void:
	_stage_index = clampi(idx, 0, DIALOGUE_STAGES.size() - 1)
	var data: Dictionary = DIALOGUE_STAGES[_stage_index]
	dialogue_text.text = str(data["story"])
	wise_choice_button.text = str(data["wise_text"])
	hasty_choice_button.text = str(data["blame_text"])
	stage_label.text = "Tahap Dialog %d/%d" % [_stage_index + 1, DIALOGUE_STAGES.size()]

	if reset_feedback:
		feedback_label.text = "Turunkan Meteran Emosi hingga 0 dengan pilihan komunikasi yang empatik!"
		feedback_label.add_theme_color_override("font_color", Color(0.84, 0.9, 0.84, 1.0))


func _update_emotion_ui(animated: bool) -> void:
	emotion_label.text = "Meteran Emosi Dora & Sembada: %d / 100" % _emotion_value

	var bar_fill: StyleBoxFlat = StyleBoxFlat.new()
	bar_fill.corner_radius_top_left = 4
	bar_fill.corner_radius_top_right = 4
	bar_fill.corner_radius_bottom_right = 4
	bar_fill.corner_radius_bottom_left = 4
	if _emotion_value >= 70:
		bar_fill.bg_color = Color(0.9, 0.24, 0.22, 1.0)
	elif _emotion_value > 0:
		bar_fill.bg_color = Color(0.95, 0.68, 0.22, 1.0)
	else:
		bar_fill.bg_color = Color(0.28, 0.9, 0.48, 1.0)
	emotion_bar.add_theme_stylebox_override("fill", bar_fill)

	if animated:
		var tween: Tween = create_tween()
		tween.tween_property(emotion_bar, "value", float(_emotion_value), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		emotion_bar.value = float(_emotion_value)


func _on_choice_button_pressed(choice_index: int) -> void:
	if _is_branch_mode:
		_handle_branch_choice(choice_index)
		return
	if choice_index == 0:
		_on_wise_choice_pressed()
	elif choice_index == 1:
		_on_hasty_choice_pressed()


func _handle_branch_choice(choice_index: int) -> void:
	if choice_index < 0 or choice_index >= _branch_choices.size():
		return
	var choice: Dictionary = _branch_choices[choice_index]
	var choice_id: String = str(choice.get("id", "choice_%d" % choice_index))
	var reply: String = str(choice.get("reply", ""))
	var feedback: String = str(choice.get("feedback", ""))
	var sfx_name: String = str(choice.get("sfx", "correct"))
	if not sfx_name.is_empty():
		GameManager.play_sfx(sfx_name)
	if not reply.is_empty() or not feedback.is_empty():
		show_branch_reply(reply, feedback)
	branch_choice_selected.emit(choice_id, _active_npc)
	if bool(choice.get("close_after", false)):
		close_panel()


func _on_wise_choice_pressed() -> void:
	if _is_resolved:
		return

	var data: Dictionary = DIALOGUE_STAGES[_stage_index]
	_emotion_value = maxi(0, _emotion_value - 50)
	_update_emotion_ui(true)

	if _emotion_value <= 0:
		_is_resolved = true
		wise_choice_button.disabled = true
		hasty_choice_button.disabled = true
		close_button.disabled = true

		GameManager.add_score(REWARD_SCORE)
		GameManager.play_sfx("correct")
		feedback_label.text = str(data["wise_feedback"])
		feedback_label.add_theme_color_override("font_color", Color(0.45, 0.96, 0.56, 1.0))

		await get_tree().create_timer(1.5).timeout
		if not is_inside_tree():
			return
		visible = false
		dialogue_resolved.emit(REWARD_SCORE, _wrong_choices)
	else:
		GameManager.play_sfx("correct")
		if _stage_index < DIALOGUE_STAGES.size() - 1:
			_apply_stage(_stage_index + 1, false)
			feedback_label.text = str(data["wise_feedback"])
		else:
			feedback_label.text = "Emosi mereka makin mereda (-50, tersisa %d)! Tegaskan sekali lagi sikap bijakmu agar keduanya berdamai sepenuhnya." % _emotion_value
		feedback_label.add_theme_color_override("font_color", Color(0.56, 0.96, 0.64, 1.0))
		wise_choice_button.grab_focus()


func _on_hasty_choice_pressed() -> void:
	if _is_resolved:
		return
	_wrong_choices += 1
	_emotion_value = mini(100, _emotion_value + 20)
	_update_emotion_ui(true)
	GameManager.play_sfx("wrong")

	var data: Dictionary = DIALOGUE_STAGES[_stage_index]
	feedback_label.text = str(data["blame_feedback"])
	feedback_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4, 1.0))


func _on_close_pressed() -> void:
	if _is_resolved and not _is_branch_mode:
		return
	close_panel()
