extends Control

const VICTORY_SCENE_PATH: String = "res://scenes/ui/victory_screen.tscn"
const POINTS_PER_CORRECT: int = 50

const QUESTIONS: Array[Dictionary] = [
	{
		"question": "1. Nilai keteladanan dari tokoh Sembada saat menjaga pusaka Aji Saka?",
		"options": [
			"Amanah dan kesetiaan",
			"Keinginan menguasai pusaka sendiri",
			"Mudah menyerah saat mendapat perintah"
		],
		"correct_index": 0,
		"explanation": "Sembada teguh menjaga keris pusaka sesuai janji dan pesan langsung Aji Saka — teladan amanah dan kesetiaan."
	},
	{
		"question": "2. Pelajaran utama dari kesalahpahaman antara Dora dan Sembada?",
		"options": [
			"Perintah sebaiknya tidak perlu dijelaskan",
			"Pentingnya komunikasi yang jelas",
			"Pertikaian adalah cara terbaik menyelesaikan masalah"
		],
		"correct_index": 1,
		"explanation": "Dora dan Sembada sama-sama setia, namun pesan yang terputus memicu perselisihan. Komunikasi yang jelas mencegah salah paham."
	},
	{
		"question": "3. Apa makna baris pertama \"Ha-Na-Ca-Ra-Ka\" dalam legenda Aji Saka?",
		"options": [
			"Saling berselisih",
			"Sama-sama sakti",
			"Ada utusan"
		],
		"correct_index": 2,
		"explanation": "Baris pertama 'Ha-Na-Ca-Ra-Ka' berarti 'Ada utusan', merujuk pada utusan setia Aji Saka yaitu Dora dan Sembada."
	}
]

var _current_index: int = 0
var _correct_count: int = 0
var _quiz_score_earned: int = 0
var _answered_current: bool = false

@onready var progress_label: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/ProgressLabel
@onready var score_label: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/ScoreLabel
@onready var question_view: VBoxContainer = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView
@onready var question_label: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/QuestionBox/QuestionLabel
@onready var option_button_1: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/OptionsContainer/OptionButton1
@onready var option_button_2: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/OptionsContainer/OptionButton2
@onready var option_button_3: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/OptionsContainer/OptionButton3
@onready var feedback_label: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/FeedbackLabel
@onready var next_button: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/NextButton

@onready var recap_view: VBoxContainer = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/RecapView
@onready var recap_summary_label: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/RecapView/RecapBox/RecapSummaryLabel
@onready var victory_button: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/RecapView/VictoryButton

var option_buttons: Array[Button] = []


func _ready() -> void:
	GameManager.play_bgm("gamelan_bgm")
	option_buttons = [option_button_1, option_button_2, option_button_3]
	for i: int in range(option_buttons.size()):
		option_buttons[i].pressed.connect(_on_option_pressed.bind(i))

	next_button.pressed.connect(_on_next_pressed)
	victory_button.pressed.connect(_on_victory_pressed)

	question_view.visible = true
	recap_view.visible = false
	_show_question(0)


func _show_question(index: int) -> void:
	_current_index = index
	_answered_current = false

	var q: Dictionary = QUESTIONS[index]
	var options_raw: Array = q["options"]

	progress_label.text = "Kuis Refleksi — Pertanyaan %d dari %d" % [index + 1, QUESTIONS.size()]
	score_label.text = "Total Skor Saat Ini: %d" % GameManager.score
	question_label.text = str(q["question"])

	var letters: Array[String] = ["A", "B", "C"]
	for i: int in range(option_buttons.size()):
		var btn: Button = option_buttons[i]
		if i < options_raw.size():
			btn.text = "%s. %s" % [letters[i], str(options_raw[i])]
			btn.disabled = false
			btn.visible = true
		else:
			btn.visible = false

	feedback_label.text = "Pilih jawaban yang paling tepat."
	feedback_label.add_theme_color_override("font_color", Color(0.84, 0.9, 0.84, 1.0))

	next_button.visible = false
	next_button.text = "Pertanyaan Berikutnya" if index < QUESTIONS.size() - 1 else "Lihat Rekap Evaluasi"
	option_buttons[0].grab_focus()


func _on_option_pressed(option_index: int) -> void:
	if _answered_current:
		return
	_answered_current = true

	for btn: Button in option_buttons:
		btn.disabled = true

	var q: Dictionary = QUESTIONS[_current_index]
	var correct_idx: int = int(q["correct_index"])
	var explanation: String = str(q["explanation"])
	var options_raw: Array = q["options"]
	var correct_answer_text: String = str(options_raw[correct_idx])

	if option_index == correct_idx:
		_correct_count += 1
		_quiz_score_earned += POINTS_PER_CORRECT
		GameManager.add_score(POINTS_PER_CORRECT)
		GameManager.play_sfx("correct")
		score_label.text = "Total Skor Saat Ini: %d" % GameManager.score
		feedback_label.text = "Benar! (+%d Skor)\n%s" % [POINTS_PER_CORRECT, explanation]
		feedback_label.add_theme_color_override("font_color", Color(0.45, 0.96, 0.56, 1.0))
	else:
		GameManager.play_sfx("wrong")
		feedback_label.text = "Belum tepat. Jawaban yang benar: \"%s\".\n%s" % [correct_answer_text, explanation]
		feedback_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.42, 1.0))

	next_button.visible = true
	next_button.grab_focus()


func _on_next_pressed() -> void:
	var next_index: int = _current_index + 1
	if next_index < QUESTIONS.size():
		_show_question(next_index)
	else:
		_show_recap()


func _show_recap() -> void:
	question_view.visible = false
	recap_view.visible = true
	progress_label.text = "Rekap Evaluasi Kuis Refleksi"
	score_label.text = "Total Skor Saat Ini: %d" % GameManager.score

	var praise: String = ""
	if _correct_count == QUESTIONS.size():
		praise = "Luar biasa! Kamu memahami seluruh nilai amanah, komunikasi, dan makna legenda Aksara Jawa dengan sempurna."
	elif _correct_count >= 2:
		praise = "Bagus sekali! Kamu sudah memahami sebagian besar pesan moral dan filosofi kisah Aji Saka."
	else:
		praise = "Terima kasih telah menyelesaikan kuis! Mari ingat kembali makna 20 Aksara Jawa di layar berikutnya."

	recap_summary_label.text = "Jawaban Benar: %d / %d\nBonus Skor Kuis Refleksi: +%d\n\n%s" % [
		_correct_count,
		QUESTIONS.size(),
		_quiz_score_earned,
		praise
	]
	victory_button.grab_focus()


func _on_victory_pressed() -> void:
	get_tree().change_scene_to_file(VICTORY_SCENE_PATH)
