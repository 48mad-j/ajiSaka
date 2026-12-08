extends Control

const LEVEL_1_SCENE_PATH: String = "res://scenes/levels/level_1_majethi.tscn"
const MAIN_MENU_SCENE_PATH: String = "res://scenes/ui/main_menu.tscn"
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
		"meaning": "Baris 4: \"Sama-sama menjadi bangkai\""
	}
]

@onready var aksara_grid: GridContainer = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/LontarPanel/HBoxContainer/AksaraGrid
@onready var meanings_vbox: VBoxContainer = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/LontarPanel/HBoxContainer/MeaningsVBox
@onready var star_1: TextureRect = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryBox/VBoxContainer/StarsRow/Star1
@onready var star_2: TextureRect = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryBox/VBoxContainer/StarsRow/Star2
@onready var star_3: TextureRect = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryBox/VBoxContainer/StarsRow/Star3
@onready var stars_label: Label = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryBox/VBoxContainer/StarsRow/StarsLabel
@onready var final_score_label: Label = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryBox/VBoxContainer/FinalScoreLabel
@onready var status_label: Label = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/SummaryBox/VBoxContainer/StatusLabel
@onready var play_again_button: Button = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/ButtonRow/PlayAgainButton
@onready var main_menu_button: Button = $CenterContainer/VictoryPanel/MarginContainer/VBoxContainer/ButtonRow/MainMenuButton


func _ready() -> void:
	GameManager.play_bgm("gamelan_bgm")
	if not GameManager.all_20_aksara_unlocked:
		GameManager.unlock_all_aksara()

	_populate_20_aksara_grid()
	_populate_score_and_stars()

	play_again_button.pressed.connect(_on_play_again_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	play_again_button.grab_focus()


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
	tile_style.content_margin_top = 4.0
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
		var letters_raw: Array = row_data["letters"]
		for letter_variant: Variant in letters_raw:
			var aksara_name: String = str(letter_variant)
			var tile_panel: PanelContainer = PanelContainer.new()
			tile_panel.custom_minimum_size = Vector2(88, 66)
			tile_panel.add_theme_stylebox_override("panel", tile_style)
			tile_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			tile_panel.gui_input.connect(_on_aksara_tile_gui_input.bind(aksara_name))

			var vbox: VBoxContainer = VBoxContainer.new()
			vbox.alignment = BoxContainer.ALIGNMENT_CENTER
			vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vbox.add_theme_constant_override("separation", 1)

			var glyph_rect: TextureRect = TextureRect.new()
			glyph_rect.custom_minimum_size = Vector2(38, 38)
			glyph_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			glyph_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			glyph_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			glyph_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			glyph_rect.texture = GameManager.get_aksara_texture(aksara_name, true)

			var letter_label: Label = Label.new()
			letter_label.text = aksara_name
			letter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			letter_label.add_theme_font_size_override("font_size", 14)
			letter_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.76, 1.0))

			vbox.add_child(glyph_rect)
			vbox.add_child(letter_label)
			tile_panel.add_child(vbox)
			aksara_grid.add_child(tile_panel)

		var meaning_panel: PanelContainer = PanelContainer.new()
		meaning_panel.custom_minimum_size = Vector2(360, 66)
		meaning_panel.add_theme_stylebox_override("panel", meaning_style)

		var meaning_label: Label = Label.new()
		meaning_label.text = str(row_data["meaning"])
		meaning_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		meaning_label.add_theme_font_size_override("font_size", 16)
		meaning_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.88, 1.0))

		meaning_panel.add_child(meaning_label)
		meanings_vbox.add_child(meaning_panel)


func _populate_score_and_stars() -> void:
	var final_stars: int = GameManager.calculate_final_stars()
	var stars: Array[TextureRect] = [star_1, star_2, star_3]
	for i: int in range(stars.size()):
		stars[i].texture = TEX_STAR_FULL if i < final_stars else TEX_STAR_EMPTY

	var summary: Dictionary = GameManager.get_total_collection_summary()
	stars_label.text = "(%d/3 Bintang)" % final_stars
	final_score_label.text = "Total Skor Akhir: %d" % GameManager.score
	var aksara_status: String = "20/20 Aksara Jawa Terbuka" if GameManager.all_20_aksara_unlocked else "Terkunci"
	status_label.text = "%s  |  Lontar: %d/%d  |  Mural/Prasasti: %d/%d  |  Rahasia/Pedupaan: %d/%d  |  Sisa HP: %d/%d" % [
		aksara_status,
		int(summary["lontar_found"]),
		int(summary["lontar_total"]),
		int(summary["clues_found"]),
		int(summary["clues_total"]),
		int(summary["secrets_found"]),
		int(summary["secrets_total"]),
		GameManager.hp,
		GameManager.max_hp
	]


func _on_play_again_pressed() -> void:
	GameManager.start_new_game()
	get_tree().change_scene_to_file(LEVEL_1_SCENE_PATH)


func _on_main_menu_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func _on_aksara_tile_gui_input(event: InputEvent, aksara_name: String) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			GameManager.play_aksara_voice(aksara_name)
