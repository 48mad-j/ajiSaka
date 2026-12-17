extends Control

const LEVEL_1_SCENE_PATH: String = "res://scenes/levels/level_1_majethi.tscn"
const MAIN_MENU_SCENE_PATH: String = "res://scenes/ui/main_menu.tscn"
const PASS_THRESHOLD_PERCENT: float = 75.0
const TEX_STAR_FULL: Texture2D = preload("res://assets/sprites/ui/star_full.png")
const TEX_STAR_EMPTY: Texture2D = preload("res://assets/sprites/ui/star_empty.png")

const AKSARA_ROWS: Array[Dictionary] = [
	{
		"letters": ["Ha", "Na", "Ca", "Ra", "Ka"],
		"meaning": "Baris 1: \"Ada utusan\""
	},
	{
		"letters": ["Da", "Ta", "Sa", "Wa", "La"],
		"meaning": "Baris 2: \"Saling berselisih\""
	},
	{
		"letters": ["Pa", "Dha", "Ja", "Ya", "Nya"],
		"meaning": "Baris 3: \"Sama-sama sakti\""
	},
	{
		"letters": ["Ma", "Ga", "Ba", "Tha", "Nga"],
		"meaning": "Baris 4: \"Sama-sama menjadi mayat\""
	}
]

@onready var aksara_grid: GridContainer = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/LontarPanel/HBoxContainer/AksaraGrid
@onready var meanings_vbox: VBoxContainer = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/LontarPanel/HBoxContainer/MeaningsVBox

@onready var pass_badge_panel: PanelContainer = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryRow/LearningStatusBox/VBox/PassBadgePanel
@onready var learning_status_label: Label = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryRow/LearningStatusBox/VBox/PassBadgePanel/LearningStatusLabel
@onready var learning_detail_label: Label = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryRow/LearningStatusBox/VBox/LearningDetailLabel

@onready var star_1: TextureRect = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryRow/GameScoreBox/VBoxContainer/StarsRow/Star1
@onready var star_2: TextureRect = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryRow/GameScoreBox/VBoxContainer/StarsRow/Star2
@onready var star_3: TextureRect = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryRow/GameScoreBox/VBoxContainer/StarsRow/Star3
@onready var stars_label: Label = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryRow/GameScoreBox/VBoxContainer/StarsRow/StarsLabel
@onready var final_score_label: Label = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryRow/GameScoreBox/VBoxContainer/FinalScoreLabel
@onready var status_label: Label = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryRow/GameScoreBox/VBoxContainer/StatusLabel
@onready var play_again_button: Button = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/ButtonRow/PlayAgainButton
@onready var hanacaraka_song_button: Button = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/ButtonRow/HanacarakaSongButton
@onready var credits_button: Button = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/ButtonRow/CreditsButton
@onready var main_menu_button: Button = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/ButtonRow/MainMenuButton
@onready var credits_panel: CanvasLayer = $CreditsPanel


func _ready() -> void:
	GameManager.set_state(GameManager.GameState.PLAYING)
	AudioManager.play_bgm("gamelan_bgm")
	if not GameManager.all_20_aksara_unlocked:
		GameManager.unlock_all_aksara()

	_populate_20_aksara_grid()
	_populate_learning_and_game_scores()

	play_again_button.pressed.connect(_on_play_again_pressed)
	hanacaraka_song_button.pressed.connect(_on_hanacaraka_song_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	if credits_panel != null:
		credits_panel.connect("panel_closed", _on_credits_closed)
	if AudioManager != null:
		if not AudioManager.aksara_voice_started.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_started.connect(_on_voice_state_changed)
		if not AudioManager.aksara_voice_finished.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_finished.connect(_on_voice_state_changed)
	_refresh_hanacaraka_song_button()
	play_again_button.grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if credits_panel != null and bool(credits_panel.call("is_panel_open")):
			credits_panel.call("close_panel", true)


func _exit_tree() -> void:
	if AudioManager != null:
		if AudioManager.aksara_voice_started.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_started.disconnect(_on_voice_state_changed)
		if AudioManager.aksara_voice_finished.is_connected(_on_voice_state_changed):
			AudioManager.aksara_voice_finished.disconnect(_on_voice_state_changed)
		if AudioManager.is_hanacaraka_playing():
			AudioManager.stop_aksara_voice()


func _populate_20_aksara_grid() -> void:
	for child: Node in aksara_grid.get_children():
		child.queue_free()
	for child: Node in meanings_vbox.get_children():
		child.queue_free()

	var tile_style: StyleBoxFlat = StyleBoxFlat.new()
	tile_style.bg_color = Color(0.24, 0.18, 0.11, 0.96)
	tile_style.border_width_left = 2
	tile_style.border_width_top = 2
	tile_style.border_width_right = 2
	tile_style.border_width_bottom = 2
	tile_style.border_color = Color(0.95, 0.78, 0.36, 1.0)
	tile_style.corner_radius_top_left = 6
	tile_style.corner_radius_top_right = 6
	tile_style.corner_radius_bottom_right = 6
	tile_style.corner_radius_bottom_left = 6
	tile_style.content_margin_left = 4.0
	tile_style.content_margin_right = 4.0
	tile_style.content_margin_top = 3.0
	tile_style.content_margin_bottom = 2.0

	var meaning_style: StyleBoxFlat = StyleBoxFlat.new()
	meaning_style.bg_color = Color(0.16, 0.12, 0.08, 0.92)
	meaning_style.border_width_left = 2
	meaning_style.border_width_top = 1
	meaning_style.border_width_right = 1
	meaning_style.border_width_bottom = 1
	meaning_style.border_color = Color(0.84, 0.68, 0.34, 0.9)
	meaning_style.corner_radius_top_left = 6
	meaning_style.corner_radius_top_right = 6
	meaning_style.corner_radius_bottom_right = 6
	meaning_style.corner_radius_bottom_left = 6
	meaning_style.content_margin_left = 14.0
	meaning_style.content_margin_right = 14.0

	for row_data: Dictionary in AKSARA_ROWS:
		var letters_raw: Array = row_data["letters"] as Array
		for letter_variant: Variant in letters_raw:
			var aksara_name: String = str(letter_variant)
			var tile_panel: PanelContainer = PanelContainer.new()
			tile_panel.custom_minimum_size = Vector2(86, 62)
			tile_panel.add_theme_stylebox_override("panel", tile_style)
			tile_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			tile_panel.gui_input.connect(_on_aksara_tile_gui_input.bind(aksara_name))

			var vbox: VBoxContainer = VBoxContainer.new()
			vbox.alignment = BoxContainer.ALIGNMENT_CENTER
			vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vbox.add_theme_constant_override("separation", 1)

			var glyph_rect: TextureRect = TextureRect.new()
			glyph_rect.custom_minimum_size = Vector2(36, 36)
			glyph_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			glyph_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			glyph_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			glyph_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			glyph_rect.texture = GameManager.get_aksara_texture(aksara_name, true)

			var letter_label: Label = Label.new()
			letter_label.text = aksara_name
			letter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			letter_label.add_theme_font_size_override("font_size", 13)
			letter_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.76, 1.0))

			vbox.add_child(glyph_rect)
			vbox.add_child(letter_label)
			tile_panel.add_child(vbox)
			aksara_grid.add_child(tile_panel)

		var meaning_panel: PanelContainer = PanelContainer.new()
		meaning_panel.custom_minimum_size = Vector2(370, 62)
		meaning_panel.add_theme_stylebox_override("panel", meaning_style)

		var meaning_label: Label = Label.new()
		meaning_label.text = str(row_data["meaning"])
		meaning_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		meaning_label.add_theme_font_size_override("font_size", 15)
		meaning_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.88, 1.0))

		meaning_panel.add_child(meaning_label)
		meanings_vbox.add_child(meaning_panel)


func _populate_learning_and_game_scores() -> void:
	var bd: Dictionary = AksaraLearningManager.get_score_breakdown()
	var quiz_pct: float = float(bd["quiz_percent"])
	var mastered_count: int = int(bd["mastered_count"])
	var passed_learning: bool = quiz_pct >= PASS_THRESHOLD_PERCENT

	# (1) Status Keberhasilan Belajar dari Kuis Evaluasi (>= 75% Lulus) + Jumlah Dikuasai
	var badge_sb: StyleBoxFlat = StyleBoxFlat.new()
	badge_sb.corner_radius_top_left = 8
	badge_sb.corner_radius_top_right = 8
	badge_sb.corner_radius_bottom_right = 8
	badge_sb.corner_radius_bottom_left = 8
	badge_sb.border_width_left = 2
	badge_sb.border_width_top = 2
	badge_sb.border_width_right = 2
	badge_sb.border_width_bottom = 2
	badge_sb.content_margin_left = 14.0
	badge_sb.content_margin_right = 14.0
	badge_sb.content_margin_top = 4.0
	badge_sb.content_margin_bottom = 4.0

	if passed_learning:
		badge_sb.bg_color = Color(0.14, 0.42, 0.24, 0.96)
		badge_sb.border_color = Color(0.46, 0.96, 0.62, 1.0)
		learning_status_label.text = "Lulus Evaluasi Belajar ✓"
	else:
		badge_sb.bg_color = Color(0.46, 0.24, 0.12, 0.96)
		badge_sb.border_color = Color(1.0, 0.72, 0.36, 1.0)
		learning_status_label.text = "Perlu Latihan Ulang"
	pass_badge_panel.add_theme_stylebox_override("panel", badge_sb)

	learning_detail_label.text = "Skor Kuis Evaluasi: %.0f%% (Ambang Lulus: ≥ %.0f%%)\nAksara Berstatus \"Dikuasai\": %d / 20" % [
		quiz_pct,
		PASS_THRESHOLD_PERCENT,
		mastered_count
	]

	# (2) Skor Akhir Permainan S (0-100), Rincian A/P/E, dan Kategori Predikat
	var final_stars: int = GameManager.calculate_final_stars()
	var stars: Array[TextureRect] = [star_1, star_2, star_3]
	for i: int in range(stars.size()):
		stars[i].texture = TEX_STAR_FULL if i < final_stars else TEX_STAR_EMPTY

	stars_label.text = "(%d/3 Bintang)" % final_stars
	final_score_label.text = "Skor Akhir (S): %.1f / 100 — %s" % [float(bd["S"]), str(bd["title"])]
	status_label.text = "A (Akurasi 50%%): %.1f%%  |  P (Penguasaan & Kuis 30%%): %.1f%%  |  E (Eksplorasi 20%%): %.1f%%" % [
		float(bd["A"]),
		float(bd["P"]),
		float(bd["E"])
	]


func _on_play_again_pressed() -> void:
	AudioManager.stop_aksara_voice()
	GameManager.start_new_game()
	get_tree().change_scene_to_file(LEVEL_1_SCENE_PATH)


func _on_hanacaraka_song_pressed() -> void:
	if AudioManager == null:
		return
	if AudioManager.is_hanacaraka_playing():
		AudioManager.stop_aksara_voice()
	else:
		AudioManager.play_hanacaraka_song()
	_refresh_hanacaraka_song_button()


func _on_voice_state_changed(_clip_id: String) -> void:
	_refresh_hanacaraka_song_button()


func _refresh_hanacaraka_song_button() -> void:
	if hanacaraka_song_button == null or AudioManager == null:
		return
	if AudioManager.is_hanacaraka_playing():
		hanacaraka_song_button.text = "■ Hentikan Hanacaraka"
	else:
		hanacaraka_song_button.text = "▶ Putar Lagu Hanacaraka"


func _on_credits_pressed() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("pickup")
	if credits_panel != null and credits_panel.has_method("open_panel"):
		credits_panel.call("open_panel")


func _on_credits_closed() -> void:
	if credits_button != null:
		credits_button.grab_focus()


func _on_main_menu_pressed() -> void:
	AudioManager.stop_aksara_voice()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func _on_aksara_tile_gui_input(event: InputEvent, aksara_name: String) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play_aksara_voice(aksara_name)
