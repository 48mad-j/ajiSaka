extends Control

const VICTORY_SCENE_PATH: String = "res://scenes/ui/victory_screen.tscn"
const PASS_THRESHOLD_PERCENT: float = 75.0
const POINTS_PER_CORRECT: int = 25

# 8 Soal Kuis Evaluasi Akhir (GDD Revisi 4 Bab 3.2 & 11):
# 2 Glyph + 2 Audio (termasuk kontras Da/Dha & Ta/Tha) + 2 Urutan/Makna Hanacaraka + 2 Moral Amanah & Komunikasi
const QUESTIONS: Array[Dictionary] = [
	{
		"type": "glyph",
		"category": "Pengenalan Bentuk Glyph (1/2)",
		"aksara": "Ca",
		"question": "1. Aksara Jawa manakah yang ditunjukkan oleh glyph di samping?",
		"options": ["Ha", "Ca", "Ra", "Ka"],
		"correct_index": 1,
		"explanation": "Glyph tersebut adalah Aksara 'Ca' (urutan ke-3 pada baris pertama Ha–Na–Ca–Ra–Ka)."
	},
	{
		"type": "glyph",
		"category": "Pengenalan Bentuk Glyph (2/2)",
		"aksara": "Dha",
		"question": "2. Perhatikan bentuk glyph di samping. Nama aksara apakah ini?",
		"options": ["Da", "Ta", "Dha", "Tha"],
		"correct_index": 2,
		"explanation": "Glyph tersebut adalah Aksara 'Dha' (retrofleks pada baris ke-3 Pa–Dha–Ja–Ya–Nya), berbeda bentuk dan bunyi dari 'Da'."
	},
	{
		"type": "audio",
		"category": "Pencocokan Audio Pelafalan (1/2 — Kontras Da/Dha)",
		"aksara": "Dha",
		"question": "3. Dengarkan audio pelafalan berikut! Aksara manakah yang diucapkan?",
		"options": [
			"Da (dental — lidah di gigi atas)",
			"Dha (retrofleks — lidah ditekuk ke langit-langit)",
			"Ta (dental ringan)",
			"Tha (retrofleks tebal)"
		],
		"correct_index": 1,
		"explanation": "Bunyi tebal/berat tersebut adalah 'Dha' (retrofleks), berbeda dari 'Da' yang lebih ringan (dental)."
	},
	{
		"type": "audio",
		"category": "Pencocokan Audio Pelafalan (2/2 — Kontras Ta/Tha)",
		"aksara": "Ta",
		"question": "4. Dengarkan audio pelafalan berikut! Aksara manakah yang sesuai?",
		"options": [
			"Ta (dental — ringan di ujung gigi atas)",
			"Tha (retrofleks — tebal ke langit-langit)",
			"Da (dental bersuara)",
			"Dha (retrofleks bersuara)"
		],
		"correct_index": 0,
		"explanation": "Bunyi ringan di pangkal gigi atas tersebut adalah 'Ta' (dental pada baris ke-2 Da–Ta–Sa–Wa–La)."
	},
	{
		"type": "text",
		"category": "Urutan Hanacaraka & Makna Legenda (1/2)",
		"aksara": "",
		"question": "5. Apa makna baris pertama \"Ha – Na – Ca – Ra – Ka\" dalam legenda Aji Saka?",
		"options": [
			"Saling berselisih",
			"Sama-sama sakti",
			"Ada utusan",
			"Sama-sama menjadi mayat"
		],
		"correct_index": 2,
		"explanation": "'Ha-Na-Ca-Ra-Ka' berarti 'Ada utusan', merujuk kepada dua abdi setia Aji Saka yaitu Dora dan Sembada."
	},
	{
		"type": "text",
		"category": "Urutan Hanacaraka & Makna Legenda (2/2)",
		"aksara": "",
		"question": "6. Manakah urutan 5 aksara yang tepat pada baris kedua yang bermakna \"Saling berselisih\"?",
		"options": [
			"Ha – Na – Ca – Ra – Ka",
			"Da – Ta – Sa – Wa – La",
			"Pa – Dha – Ja – Ya – Nya",
			"Ma – Ga – Ba – Tha – Nga"
		],
		"correct_index": 1,
		"explanation": "Baris ke-2 adalah 'Da – Ta – Sa – Wa – La' yang bermakna 'Saling berselisih'."
	},
	{
		"type": "text",
		"category": "Pesan Moral Kisah Aji Saka (1/2)",
		"aksara": "",
		"question": "7. Apa nilai keteladanan utama dari tokoh Sembada saat menjaga keris pusaka di Pulau Majethi?",
		"options": [
			"Amanah dan kesetiaan pada janji",
			"Keinginan menguasai pusaka sendiri",
			"Mudah menyerah saat mendapat perintah",
			"Mengabaikan pesan dari tuannya"
		],
		"correct_index": 0,
		"explanation": "Sembada teguh memegang pesan langsung Aji Saka — teladan amanah dan kesetiaan."
	},
	{
		"type": "text",
		"category": "Pesan Moral Kisah Aji Saka (2/2)",
		"aksara": "",
		"question": "8. Apa pelajaran terpenting dari kesalahpahaman antara Dora dan Sembada?",
		"options": [
			"Perintah sebaiknya tidak perlu dijelaskan",
			"Pentingnya komunikasi yang jelas dan utuh",
			"Pertikaian adalah cara terbaik membuktikan kesetiaan",
			"Utusan tidak perlu mendengarkan pihak lain"
		],
		"correct_index": 1,
		"explanation": "Dora dan Sembada sama-sama setia, namun pesan yang terputus memicu tragedi. Komunikasi yang jelas dan utuh mencegah salah paham."
	}
]

var _current_index: int = 0
var _correct_count: int = 0
var _answered_current: bool = false

@onready var progress_label: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/HeaderMetaRow/ProgressLabel
@onready var score_label: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/HeaderMetaRow/ScoreLabel
@onready var question_view: VBoxContainer = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView
@onready var glyph_frame: PanelContainer = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/QuestionBox/QuestionHBox/GlyphFrame
@onready var glyph_rect: TextureRect = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/QuestionBox/QuestionHBox/GlyphFrame/GlyphRect
@onready var category_badge: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/QuestionBox/QuestionHBox/QuestionVBox/CategoryBadge
@onready var question_label: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/QuestionBox/QuestionHBox/QuestionVBox/QuestionLabel
@onready var play_audio_button: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/QuestionBox/QuestionHBox/QuestionVBox/PlayAudioButton
@onready var option_button_1: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/OptionsContainer/OptionButton1
@onready var option_button_2: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/OptionsContainer/OptionButton2
@onready var option_button_3: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/OptionsContainer/OptionButton3
@onready var option_button_4: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/OptionsContainer/OptionButton4
@onready var feedback_label: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/FeedbackLabel
@onready var next_button: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/QuestionView/NextButton

@onready var recap_view: VBoxContainer = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/RecapView
@onready var recap_summary_label: Label = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/RecapView/RecapBox/RecapSummaryLabel
@onready var retry_quiz_button: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/RecapView/RecapButtons/RetryQuizButton
@onready var victory_button: Button = $CenterContainer/QuizPanel/MarginContainer/VBoxContainer/RecapView/RecapButtons/VictoryButton

var option_buttons: Array[Button] = []


func _ready() -> void:
	GameManager.set_state(GameManager.GameState.PLAYING)
	AudioManager.play_bgm("gamelan_bgm")
	option_buttons = [option_button_1, option_button_2, option_button_3, option_button_4]
	for i: int in range(option_buttons.size()):
		option_buttons[i].pressed.connect(_on_option_pressed.bind(i))

	play_audio_button.pressed.connect(_on_play_audio_pressed)
	next_button.pressed.connect(_on_next_pressed)
	retry_quiz_button.pressed.connect(_on_retry_quiz_pressed)
	victory_button.pressed.connect(_on_victory_pressed)

	_restart_quiz()


func _restart_quiz() -> void:
	_current_index = 0
	_correct_count = 0
	_answered_current = false
	question_view.visible = true
	recap_view.visible = false
	_show_question(0)


func _show_question(index: int) -> void:
	_current_index = index
	_answered_current = false

	var q: Dictionary = QUESTIONS[index]
	var q_type: String = str(q["type"])
	var q_aksara: String = str(q.get("aksara", ""))
	var options_raw: Array = q["options"] as Array

	progress_label.text = "Soal %d dari %d" % [index + 1, QUESTIONS.size()]
	score_label.text = "Benar: %d/%d  |  Ambang Lulus: ≥ %.0f%%" % [_correct_count, QUESTIONS.size(), PASS_THRESHOLD_PERCENT]
	category_badge.text = "Kategori: %s" % str(q["category"])
	question_label.text = str(q["question"])

	if q_type == "glyph" and not q_aksara.is_empty():
		glyph_rect.texture = GameManager.get_aksara_texture(q_aksara, true)
		glyph_frame.visible = true
		play_audio_button.visible = false
	elif q_type == "audio" and not q_aksara.is_empty():
		glyph_frame.visible = false
		play_audio_button.visible = true
		AudioManager.play_aksara_voice(q_aksara)
	else:
		glyph_frame.visible = false
		play_audio_button.visible = false

	var letters: Array[String] = ["A", "B", "C", "D"]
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
	next_button.text = "Soal Berikutnya" if index < QUESTIONS.size() - 1 else "Lihat Rekap Evaluasi Akhir"
	if q_type == "audio":
		play_audio_button.grab_focus()
	else:
		option_buttons[0].grab_focus()


func _on_play_audio_pressed() -> void:
	var q: Dictionary = QUESTIONS[_current_index]
	var q_aksara: String = str(q.get("aksara", ""))
	if not q_aksara.is_empty():
		AudioManager.play_aksara_voice(q_aksara)


func _on_option_pressed(option_index: int) -> void:
	if _answered_current:
		return
	_answered_current = true

	for btn: Button in option_buttons:
		btn.disabled = true

	var q: Dictionary = QUESTIONS[_current_index]
	var correct_idx: int = int(q["correct_index"])
	var explanation: String = str(q["explanation"])
	var q_aksara: String = str(q.get("aksara", ""))
	var options_raw: Array = q["options"] as Array
	var correct_answer_text: String = str(options_raw[correct_idx])
	var is_correct: bool = (option_index == correct_idx)

	if not q_aksara.is_empty():
		AksaraLearningManager.record_evaluation(q_aksara, is_correct, false, false)
		if str(q["type"]) == "glyph":
			AudioManager.play_aksara_voice(q_aksara)

	if is_correct:
		_correct_count += 1
		GameManager.add_score(POINTS_PER_CORRECT)
		AudioManager.play_sfx("correct")
		feedback_label.text = "Benar! %s" % explanation
		feedback_label.add_theme_color_override("font_color", Color(0.45, 0.96, 0.56, 1.0))
	else:
		AudioManager.play_sfx("wrong")
		feedback_label.text = "Belum tepat. Jawaban benar: \"%s\". %s" % [correct_answer_text, explanation]
		feedback_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.42, 1.0))

	score_label.text = "Benar: %d/%d  |  Ambang Lulus: ≥ %.0f%%" % [_correct_count, QUESTIONS.size(), PASS_THRESHOLD_PERCENT]
	next_button.visible = true
	next_button.grab_focus()


func _on_next_pressed() -> void:
	AudioManager.stop_aksara_voice()
	var next_index: int = _current_index + 1
	if next_index < QUESTIONS.size():
		_show_question(next_index)
	else:
		_show_recap()


func _show_recap() -> void:
	question_view.visible = false
	recap_view.visible = true

	var quiz_pct: float = AksaraLearningManager.record_quiz_score(_correct_count, QUESTIONS.size())
	var bd: Dictionary = AksaraLearningManager.get_score_breakdown()
	if SaveManager != null and GameManager.hp > 0:
		SaveManager.save_game()

	var passed: bool = quiz_pct >= PASS_THRESHOLD_PERCENT
	var pass_status_text: String = "LULUS EVALUASI BELAJAR ✓ (≥ 75%)" if passed else "PERLU LATIHAN ULANG (< 75%)"

	progress_label.text = "Rekap Kuis Evaluasi Akhir (8 Soal)"
	score_label.text = "Status: %s" % pass_status_text

	recap_summary_label.text = "%s\n\nJawaban Benar: %d / %d (%.0f%%)\nAksara Dikuasai: %d / 20\n\nSkor Akhir Permainan (S): %.1f / 100 — %s\n(Akurasi A 50%%: %.1f%%  |  Penguasaan & Kuis P 30%%: %.1f%%  |  Eksplorasi E 20%%: %.1f%%)" % [
		pass_status_text,
		_correct_count,
		QUESTIONS.size(),
		quiz_pct,
		int(bd["mastered_count"]),
		float(bd["S"]),
		str(bd["title"]),
		float(bd["A"]),
		float(bd["P"]),
		float(bd["E"])
	]
	victory_button.grab_focus()


func _on_retry_quiz_pressed() -> void:
	_restart_quiz()


func _on_victory_pressed() -> void:
	AudioManager.stop_aksara_voice()
	get_tree().change_scene_to_file(VICTORY_SCENE_PATH)
