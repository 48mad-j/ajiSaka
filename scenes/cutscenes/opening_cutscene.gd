extends Node2D

const LEVEL_1_SCENE_PATH: String = "res://scenes/levels/level_1_majethi.tscn"
const TILESET_MAJETHI_TEX: Texture2D = preload("res://assets/tilesets/tileset_majethi.png")
const TILESET_DESA_TEX: Texture2D = preload("res://assets/tilesets/tileset_desa.png")

const PORTRAIT_AJI_SAKA: Texture2D = preload("res://assets/sprites/portraits/aji_saka_portrait.png")
const PORTRAIT_DORA: Texture2D = preload("res://assets/sprites/portraits/dora_portrait.png")
const PORTRAIT_SEMBADA: Texture2D = preload("res://assets/sprites/portraits/sembada_portrait.png")
const PORTRAIT_REFUGEE: Texture2D = preload("res://assets/sprites/portraits/penduduk_pria_portrait.png")

const TYPEWRITER_CPS: float = 58.0
const ADVANCE_DEBOUNCE_MSEC: int = 150
const SAFE_MARGIN_X: float = 32.0
const SAFE_MARGIN_Y: float = 28.0

const CUTSCENE_BEATS: Array[Dictionary] = [
	# SC-01 — Pulau Majethi (Senja Hangat): Perkenalan Aji Saka, Dora, dan Sembada
	{
		"scene": 1,
		"speaker": "Narator",
		"portrait": "",
		"text": "Di pesisir Pulau Majethi yang hangat bermandikan cahaya senja, pengembara muda nan bijaksana bernama Aji Saka tinggal bersama dua abdi setianya, Dora dan Sembada."
	},
	{
		"scene": 1,
		"action": "dora_report_java",
		"speaker": "Dora",
		"portrait": "dora",
		"text": "Tuan Aji Saka, kabar dari para pelaut menyebutkan Kerajaan Medangkamulan di Tanah Jawa sedang menderita di bawah tirani Prabu Dewata Cengkar!"
	},
	{
		"scene": 1,
		"action": "aji_saka_resolve",
		"speaker": "Aji Saka",
		"portrait": "aji_saka",
		"text": "Aku tidak bisa tinggal diam mendengar penderitaan rakyat di sana. Dora, bersiaplah berlayar bersamaku menuju Tanah Jawa!"
	},
	# SC-02 — Pulau Majethi: Penitipan Keris Pusaka kepada Sembada
	{
		"scene": 2,
		"action": "zoom_keris_amanah",
		"speaker": "Aji Saka",
		"portrait": "aji_saka",
		"text": "Sembada, tinggallah di Pulau Majethi dan jagalah keris pusaka ini. Pegang teguh amanahku: jangan pernah serahkan pusaka ini kepada siapa pun selain diriku sendiri."
	},
	{
		"scene": 2,
		"action": "sembada_promise",
		"speaker": "Sembada",
		"portrait": "sembada",
		"text": "Baik, Tuan Aji Saka! Dengan segenap kesetiaan, hamba bersumpah menjaga keris pusaka ini di Pulau Majethi sampai Tuan sendiri yang kembali mengambilnya."
	},
	{
		"scene": 2,
		"action": "dora_witness",
		"speaker": "Dora",
		"portrait": "dora",
		"text": "Hamba pun akan setia mendampingi Tuan Aji Saka dalam perjalanan menuju Medangkamulan."
	},
	# SC-03 — Pulau Majethi: Persiapan di Alun-Alun Prasasti sebelum Berlayar
	{
		"scene": 3,
		"action": "prasasti_focus",
		"speaker": "Sembada",
		"portrait": "sembada",
		"text": "Sebelum Tuan dan Dora berlayar dari Dermaga Majethi, bukalah dahulu Prasasti Penjagaan Pulau Majethi. Kumpulkan gulungan lontar dan susun 5 aksara pertama (Ha-Na-Ca-Ra-Ka) sebagai bekal perjalanan."
	},
	{
		"scene": 3,
		"action": "aji_saka_ready",
		"speaker": "Aji Saka",
		"portrait": "aji_saka",
		"text": "Terima kasih, Sembada. Jaga Pulau Majethi dengan baik. Mari kita mulai perjalanan dan mengungkap misteri Aksara Medangkamulan!"
	}
]

@onready var stage_tilemap: TileMapLayer = $StageTileMap
@onready var stage_tint: CanvasModulate = $StageTint
@onready var cutscene_camera: Camera2D = $CutsceneCamera

@onready var props_majethi: Node2D = $StageProps/MajethiProps
@onready var props_border: Node2D = $StageProps/BorderProps
@onready var props_prasasti: Node2D = $StageProps/PrasastiProps
@onready var keris_prop: Sprite2D = $StageProps/KerisProp

@onready var aji_saka_actor: Node2D = $Actors/AjiSakaActor
@onready var aji_saka_sprite: Sprite2D = $Actors/AjiSakaActor/Sprite2D
@onready var aji_saka_emote: Node2D = $Actors/AjiSakaActor/EmoteBubble

@onready var dora_actor: Node2D = $Actors/DoraActor
@onready var dora_sprite: Sprite2D = $Actors/DoraActor/Sprite2D
@onready var dora_emote: Node2D = $Actors/DoraActor/EmoteBubble

@onready var sembada_actor: Node2D = $Actors/SembadaActor
@onready var sembada_sprite: Sprite2D = $Actors/SembadaActor/Sprite2D
@onready var sembada_emote: Node2D = $Actors/SembadaActor/EmoteBubble

@onready var refugee_actor: Node2D = $Actors/RefugeeActor
@onready var refugee_sprite: Sprite2D = $Actors/RefugeeActor/Sprite2D
@onready var refugee_emote: Node2D = $Actors/RefugeeActor/EmoteBubble

@onready var scene_badge_panel: PanelContainer = $CutsceneUI/RootControl/SceneBadgePanel
@onready var scene_badge_label: Label = $CutsceneUI/RootControl/SceneBadgePanel/SceneBadgeLabel
@onready var skip_button: Button = $CutsceneUI/RootControl/SkipButton
@onready var dialogue_dock: Control = $CutsceneUI/RootControl/DialogueDock
@onready var portrait_rect: TextureRect = $CutsceneUI/RootControl/DialogueDock/CenterContainer/DialoguePanel/HBoxContainer/PortraitFrame/PortraitRect
@onready var portrait_frame: PanelContainer = $CutsceneUI/RootControl/DialogueDock/CenterContainer/DialoguePanel/HBoxContainer/PortraitFrame
@onready var speaker_label: Label = $CutsceneUI/RootControl/DialogueDock/CenterContainer/DialoguePanel/HBoxContainer/TextVBox/SpeakerLabel
@onready var dialogue_label: Label = $CutsceneUI/RootControl/DialogueDock/CenterContainer/DialoguePanel/HBoxContainer/TextVBox/DialogueLabel
@onready var continue_hint_label: Label = $CutsceneUI/RootControl/DialogueDock/CenterContainer/DialoguePanel/HBoxContainer/TextVBox/ContinueHintLabel
@onready var fade_overlay: ColorRect = $CutsceneUI/RootControl/FadeOverlay

var _current_beat_index: int = -1
var _current_scene_number: int = 0
var _is_transitioning: bool = false
var _is_exiting: bool = false
var _is_typing: bool = false
var _type_progress: float = 0.0
var _full_text_length: int = 0
var _hint_pulse_time: float = 0.0
var _last_advance_msec: int = 0
var _refugee_running: bool = false
var _refugee_anim_timer: float = 0.0
var _refugee_walk_frame: int = 0
var _camera_tween: Tween = null


func _ready() -> void:
	GameManager.set_state(GameManager.GameState.CUTSCENE)
	AudioManager.play_bgm("gamelan_bgm")
	skip_button.pressed.connect(_on_skip_pressed)

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_margins):
		vp.size_changed.connect(_apply_safe_margins)
	_apply_safe_margins()

	fade_overlay.visible = true
	fade_overlay.color = Color(0.0, 0.0, 0.0, 1.0)
	dialogue_label.text = ""
	continue_hint_label.visible = false

	call_deferred("_begin_cutscene")


func _exit_tree() -> void:
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_apply_safe_margins):
		vp.size_changed.disconnect(_apply_safe_margins)


func _process(delta: float) -> void:
	if _is_typing:
		_type_progress += delta * TYPEWRITER_CPS
		var chars_to_show: int = int(_type_progress)
		if chars_to_show >= _full_text_length:
			_finish_typewriter()
		else:
			dialogue_label.visible_characters = chars_to_show
	elif not _is_transitioning and not _is_exiting and continue_hint_label.visible:
		_hint_pulse_time += delta
		continue_hint_label.modulate.a = 0.65 + 0.35 * sin(_hint_pulse_time * 4.2)

	if _refugee_running:
		_refugee_anim_timer += delta * 10.0
		if _refugee_anim_timer >= 1.0:
			_refugee_anim_timer -= 1.0
			_refugee_walk_frame = (_refugee_walk_frame + 1) % 4
			refugee_sprite.frame_coords = Vector2i(_refugee_walk_frame, 1)


func _unhandled_input(event: InputEvent) -> void:
	if _is_exiting or _is_transitioning:
		return

	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_handle_advance_input()
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			if skip_button != null and skip_button.visible and skip_button.get_global_rect().has_point(st.position):
				return
			get_viewport().set_input_as_handled()
			_handle_advance_input()
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if skip_button != null and skip_button.visible and skip_button.get_global_rect().has_point(mb.position):
				return
			get_viewport().set_input_as_handled()
			_handle_advance_input()


func _begin_cutscene() -> void:
	await _show_beat(0)


func _handle_advance_input() -> void:
	if _is_exiting or _is_transitioning:
		return
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_advance_msec < ADVANCE_DEBOUNCE_MSEC:
		return
	_last_advance_msec = now_msec
	if _is_typing:
		_finish_typewriter()
		return
	_advance_next_beat()


func _advance_next_beat() -> void:
	var next_index: int = _current_beat_index + 1
	if next_index >= CUTSCENE_BEATS.size():
		_finish_cutscene_to_level_1()
		return
	_show_beat(next_index)


func _show_beat(beat_index: int) -> void:
	if _is_exiting or beat_index < 0 or beat_index >= CUTSCENE_BEATS.size():
		return

	_current_beat_index = beat_index
	var beat: Dictionary = CUTSCENE_BEATS[beat_index]
	var target_scene: int = int(beat["scene"])

	if target_scene != _current_scene_number:
		_is_transitioning = true
		continue_hint_label.visible = false
		if _current_scene_number != 0:
			await _fade_screen(1.0, 0.38)
		if _is_exiting or not is_inside_tree():
			return
		_setup_scene_stage(target_scene)
		_current_scene_number = target_scene
		await _fade_screen(0.0, 0.42)
		if _is_exiting or not is_inside_tree():
			return
		_is_transitioning = false

	_apply_dialogue_box(beat)
	var action_name: String = str(beat.get("action", ""))
	if not action_name.is_empty():
		_run_beat_action(action_name)


func _setup_scene_stage(scene_num: int) -> void:
	_hide_all_emotes()
	_refugee_running = false
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()

	props_majethi.visible = (scene_num == 1 or scene_num == 2)
	props_border.visible = false
	props_prasasti.visible = (scene_num == 3)
	keris_prop.visible = (scene_num == 2)

	match scene_num:
		1:
			_build_stage_tilemap(TILESET_MAJETHI_TEX, 1)
			stage_tint.color = Color(1.0, 0.87, 0.68, 1.0)
			scene_badge_label.text = "Prolog — Pesisir Pulau Majethi"

			aji_saka_actor.visible = true
			dora_actor.visible = true
			sembada_actor.visible = true
			refugee_actor.visible = false

			aji_saka_actor.position = Vector2(960.0, 495.0)
			aji_saka_sprite.frame_coords = Vector2i(0, 1)
			dora_actor.position = Vector2(855.0, 515.0)
			dora_sprite.frame_coords = Vector2i(0, 2)
			sembada_actor.position = Vector2(1075.0, 505.0)
			sembada_sprite.frame_coords = Vector2i(0, 1)

			cutscene_camera.position = Vector2(965.0, 510.0)
			cutscene_camera.zoom = Vector2(1.06, 1.06)
			_tween_camera(Vector2(970.0, 505.0), Vector2(1.16, 1.16), 2.2)

		2:
			_build_stage_tilemap(TILESET_MAJETHI_TEX, 1)
			stage_tint.color = Color(1.0, 0.82, 0.6, 1.0)
			scene_badge_label.text = "Prolog — Amanah Keris Pusaka di Majethi"

			aji_saka_actor.visible = true
			dora_actor.visible = true
			sembada_actor.visible = true
			refugee_actor.visible = false

			aji_saka_actor.position = Vector2(960.0, 490.0)
			aji_saka_sprite.frame_coords = Vector2i(0, 2)
			dora_actor.position = Vector2(855.0, 520.0)
			dora_sprite.frame_coords = Vector2i(0, 2)
			sembada_actor.position = Vector2(1070.0, 490.0)
			sembada_sprite.frame_coords = Vector2i(0, 1)

			keris_prop.position = Vector2(996.0, 488.0)
			keris_prop.scale = Vector2(0.58, 0.58)
			keris_prop.modulate = Color(1.0, 1.0, 1.0, 1.0)

			cutscene_camera.position = Vector2(985.0, 500.0)
			cutscene_camera.zoom = Vector2(1.18, 1.18)

		3:
			_build_stage_tilemap(TILESET_MAJETHI_TEX, 3)
			stage_tint.color = Color(0.98, 0.96, 0.88, 1.0)
			scene_badge_label.text = "Prolog — Prasasti Penjagaan Pulau Majethi"

			aji_saka_actor.visible = true
			dora_actor.visible = true
			sembada_actor.visible = true
			refugee_actor.visible = false

			aji_saka_actor.position = Vector2(930.0, 515.0)
			aji_saka_sprite.frame_coords = Vector2i(0, 3)
			dora_actor.position = Vector2(845.0, 535.0)
			dora_sprite.frame_coords = Vector2i(0, 3)
			sembada_actor.position = Vector2(1045.0, 515.0)
			sembada_sprite.frame_coords = Vector2i(0, 1)

			cutscene_camera.position = Vector2(970.0, 495.0)
			cutscene_camera.zoom = Vector2(1.16, 1.16)
			_tween_camera(Vector2(975.0, 480.0), Vector2(1.30, 1.30), 2.4)


func _run_beat_action(action_name: String) -> void:
	match action_name:
		"dora_report_java":
			dora_emote.call("show_emote", "!", 1.6)
			aji_saka_sprite.frame_coords = Vector2i(0, 1)

		"aji_saka_resolve":
			aji_saka_emote.call("show_emote", "!", 1.8)
			aji_saka_sprite.frame_coords = Vector2i(0, 2)
			_tween_camera(Vector2(965.0, 500.0), Vector2(1.24, 1.24), 1.0)
			AudioManager.play_sfx("correct")

		"zoom_keris_amanah":
			_tween_camera(Vector2(1015.0, 492.0), Vector2(1.38, 1.38), 1.4)
			var keris_tween: Tween = create_tween()
			keris_tween.tween_property(keris_prop, "position", Vector2(1036.0, 486.0), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			sembada_emote.call("show_emote", "!", 1.8)
			AudioManager.play_sfx("pickup")

		"sembada_promise":
			sembada_emote.call("show_emote", "!", 1.2)
			var hold_tween: Tween = create_tween()
			hold_tween.tween_property(keris_prop, "modulate", Color(1.25, 1.15, 0.8, 1.0), 0.25)
			hold_tween.tween_property(keris_prop, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.25)

		"dora_witness":
			dora_emote.call("show_emote", "!", 1.4)

		"prasasti_focus":
			sembada_emote.call("show_emote", "!", 1.5)
			_tween_camera(Vector2(980.0, 468.0), Vector2(1.34, 1.34), 1.3)

		"aji_saka_ready":
			aji_saka_sprite.frame_coords = Vector2i(0, 2)
			aji_saka_emote.call("show_emote", "!", 1.4)
			AudioManager.play_sfx("correct")


func _apply_dialogue_box(beat: Dictionary) -> void:
	speaker_label.text = str(beat["speaker"])
	var full_text: String = str(beat["text"])
	dialogue_label.text = full_text
	dialogue_label.visible_characters = 0
	_full_text_length = full_text.length()
	_type_progress = 0.0
	_is_typing = true
	continue_hint_label.visible = false

	var portrait_key: String = str(beat.get("portrait", ""))
	var portrait_tex: Texture2D = null
	match portrait_key:
		"aji_saka":
			portrait_tex = PORTRAIT_AJI_SAKA
		"dora":
			portrait_tex = PORTRAIT_DORA
		"sembada":
			portrait_tex = PORTRAIT_SEMBADA
		"refugee":
			portrait_tex = PORTRAIT_REFUGEE

	if portrait_tex != null:
		portrait_rect.texture = portrait_tex
		portrait_frame.visible = true
	else:
		portrait_frame.visible = false


func _finish_typewriter() -> void:
	_is_typing = false
	dialogue_label.visible_characters = -1
	_hint_pulse_time = 0.0
	continue_hint_label.modulate.a = 1.0
	continue_hint_label.visible = true


func _hide_all_emotes() -> void:
	aji_saka_emote.call("hide_emote")
	dora_emote.call("hide_emote")
	sembada_emote.call("hide_emote")
	refugee_emote.call("hide_emote")


func _tween_camera(target_pos: Vector2, target_zoom: Vector2, duration: float) -> void:
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	_camera_tween = create_tween()
	_camera_tween.set_parallel(true)
	_camera_tween.tween_property(cutscene_camera, "position", target_pos, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_camera_tween.tween_property(cutscene_camera, "zoom", target_zoom, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _fade_screen(target_alpha: float, duration: float) -> void:
	fade_overlay.visible = true
	var fade_tween: Tween = create_tween()
	fade_tween.tween_property(fade_overlay, "color:a", target_alpha, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await fade_tween.finished
	if is_inside_tree() and target_alpha <= 0.01:
		fade_overlay.visible = false


func _on_skip_pressed() -> void:
	_finish_cutscene_to_level_1()


func _finish_cutscene_to_level_1() -> void:
	if _is_exiting:
		return
	_is_exiting = true
	_is_typing = false
	skip_button.disabled = true
	await _fade_screen(1.0, 0.35)
	if not is_inside_tree():
		return
	GameManager.set_state(GameManager.GameState.PLAYING)
	get_tree().change_scene_to_file(LEVEL_1_SCENE_PATH)


func _build_stage_tilemap(tileset_tex: Texture2D, scene_num: int) -> void:
	stage_tilemap.clear()
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(64, 64)
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = tileset_tex
	atlas.texture_region_size = Vector2i(64, 64)
	for tx: int in range(4):
		for ty: int in range(4):
			atlas.create_tile(Vector2i(tx, ty))
	ts.add_source(atlas, 0)
	stage_tilemap.tile_set = ts

	# 34x19 tiles = 2176x1216 px (plenty wide/tall for 21:9 phones & 4:3 tablets during camera pan/zoom)
	for x: int in range(34):
		for y: int in range(19):
			var tile: Vector2i = Vector2i(0, 0)
			if scene_num == 1:
				# Pulau Majethi coast (ocean on west, sandy shore, lush grass clearing)
				if x <= 7:
					tile = Vector2i(3, 1) if x <= 5 else Vector2i(2, 1)
				elif x <= 11:
					tile = Vector2i(0, 2)
				elif y >= 7 and y <= 8 and x >= 11 and x <= 22:
					tile = Vector2i(3, 0)
				else:
					tile = Vector2i(1, 0) if ((x * 5 + y * 7) % 3 == 0) else Vector2i(0, 0)
			elif scene_num == 2:
				# Perbatasan Medangkamulan (village dirt road & shadowy woods)
				if y <= 3 or y >= 13:
					tile = Vector2i(3, 2)
				elif y >= 7 and y <= 8:
					tile = Vector2i(2, 0)
				else:
					tile = Vector2i(1, 0) if ((x + y) % 4 == 0) else Vector2i(0, 0)
			else:
				# Adegan 3: Prasasti Penjagaan Pulau Majethi stone plaza
				if x >= 12 and x <= 19 and y >= 5 and y <= 10:
					tile = Vector2i(0, 3)
				elif y >= 7 and y <= 8 and x >= 8 and x <= 24:
					tile = Vector2i(3, 0)
				else:
					tile = Vector2i(1, 0) if ((x * 3 + y * 5) % 3 == 0) else Vector2i(0, 0)
			stage_tilemap.set_cell(Vector2i(x, y), 0, tile)


func _apply_safe_margins() -> void:
	var extra_left: float = 0.0
	var extra_right: float = 0.0
	var extra_top: float = 0.0
	var extra_bottom: float = 0.0

	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		var win_size: Vector2i = DisplayServer.window_get_size()
		var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
		var vp_rect: Rect2 = get_viewport().get_visible_rect()
		if win_size.x > 0 and win_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0 and vp_rect.size.x > 0.0 and vp_rect.size.y > 0.0:
			var scale_x: float = vp_rect.size.x / float(win_size.x)
			var scale_y: float = vp_rect.size.y / float(win_size.y)
			extra_left = clampf(float(safe_rect.position.x) * scale_x, 0.0, 72.0)
			extra_right = clampf(float(win_size.x - safe_rect.end.x) * scale_x, 0.0, 72.0)
			extra_top = clampf(float(safe_rect.position.y) * scale_y, 0.0, 48.0)
			extra_bottom = clampf(float(win_size.y - safe_rect.end.y) * scale_y, 0.0, 48.0)

	var left_m: float = maxf(SAFE_MARGIN_X, extra_left + 12.0)
	var right_m: float = maxf(SAFE_MARGIN_X, extra_right + 12.0)
	var top_m: float = maxf(SAFE_MARGIN_Y, extra_top + 10.0)
	var bottom_m: float = maxf(SAFE_MARGIN_Y, extra_bottom + 12.0)

	if scene_badge_panel != null:
		scene_badge_panel.offset_left = left_m
		scene_badge_panel.offset_top = top_m
		scene_badge_panel.offset_right = left_m + 370.0
		scene_badge_panel.offset_bottom = top_m + 42.0

	if skip_button != null:
		skip_button.offset_left = -(right_m + 186.0)
		skip_button.offset_top = top_m
		skip_button.offset_right = -right_m
		skip_button.offset_bottom = top_m + 44.0

	if dialogue_dock != null:
		dialogue_dock.offset_left = left_m
		dialogue_dock.offset_right = -right_m
		dialogue_dock.offset_top = -(bottom_m + 186.0)
		dialogue_dock.offset_bottom = -bottom_m
