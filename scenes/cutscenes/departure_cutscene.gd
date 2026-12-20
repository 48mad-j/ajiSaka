extends Node2D

const LEVEL_2_SCENE_PATH: String = "res://scenes/levels/level_2_medangkamulan.tscn"
const TILESET_MAJETHI_TEX: Texture2D = preload("res://assets/tilesets/tileset_majethi.png")
const TILESET_DESA_TEX: Texture2D = preload("res://assets/tilesets/tileset_desa.png")

const PORTRAIT_AJI_SAKA: Texture2D = preload("res://assets/sprites/portraits/aji_saka_portrait.png")
const PORTRAIT_DORA: Texture2D = preload("res://assets/sprites/portraits/dora_portrait.png")
const PORTRAIT_SEMBADA: Texture2D = preload("res://assets/sprites/portraits/sembada_portrait.png")

const TYPEWRITER_CPS: float = 58.0
const ADVANCE_DEBOUNCE_MSEC: int = 150
const SAFE_MARGIN_X: float = 32.0
const SAFE_MARGIN_Y: float = 28.0

const CUTSCENE_BEATS: Array[Dictionary] = [
	# SC-05 — Dermaga Pulau Majethi: Pelayaran ke Tanah Jawa
	{
		"scene": 1,
		"speaker": "Narator",
		"portrait": "",
		"text": "Setelah Segel Prasasti Majethi terbuka, Aji Saka dan Dora melangkah ke Dermaga Timur Pulau Majethi. Perahu kayu telah siap mengarungi lautan menuju Tanah Jawa."
	},
	{
		"scene": 1,
		"action": "sembada_wave",
		"speaker": "Sembada",
		"portrait": "sembada",
		"text": "Selamat jalan, Tuan Aji Saka dan Dora! Jangan khawatirkan Pulau Majethi — keris pusaka akan hamba jaga sesuai amanah Tuan hingga Tuan sendiri kembali!"
	},
	{
		"scene": 1,
		"action": "boat_sail_east",
		"speaker": "Aji Saka",
		"portrait": "aji_saka",
		"text": "Jaga dirimu baik-baik, Sembada! Mari kita berlayar, Dora — rakyat Medangkamulan menunggu pertolongan kita!"
	},
	# SC-06 — Perbatasan Desa Medangkamulan (Muram)
	{
		"scene": 2,
		"action": "boat_land_java",
		"speaker": "Narator",
		"portrait": "",
		"text": "Perahu kayu pun merapat di pesisir Tanah Jawa. Langit di atas perbatasan Desa Medangkamulan tampak muram, jalanan sepi, dan warga menutup pintu rumah rapat-rapat."
	},
	{
		"scene": 2,
		"action": "dora_observe_village",
		"speaker": "Dora",
		"portrait": "dora",
		"text": "Suasana desa ini sungguh mencekam, Tuan Aji Saka... Penduduk terlihat ketakutan dan prajurit Prabu Dewata Cengkar berpatroli di mana-mana."
	},
	{
		"scene": 2,
		"action": "aji_saka_step_in",
		"speaker": "Aji Saka",
		"portrait": "aji_saka",
		"text": "Mari kita masuk dengan tenang dan temui warga setempat. Kita akan mencari tahu keadaan Medangkamulan dan menolong mereka!"
	}
]

@onready var sea_tilemap: TileMapLayer = $SeaTileMap
@onready var stage_tilemap: TileMapLayer = $StageTileMap
@onready var stage_tint: CanvasModulate = $StageTint
@onready var cutscene_camera: Camera2D = $CutsceneCamera

@onready var majethi_dock_props: Node2D = $StageProps/MajethiDockProps
@onready var medangkamulan_props: Node2D = $StageProps/MedangkamulanProps

@onready var boat_actor: Node2D = $Actors/BoatActor
@onready var boat_aji_sprite: Sprite2D = $Actors/BoatActor/AjiOnBoat
@onready var boat_dora_sprite: Sprite2D = $Actors/BoatActor/DoraOnBoat

@onready var aji_saka_actor: Node2D = $Actors/AjiSakaActor
@onready var aji_saka_sprite: Sprite2D = $Actors/AjiSakaActor/Sprite2D
@onready var aji_saka_emote: Node2D = $Actors/AjiSakaActor/EmoteBubble

@onready var dora_actor: Node2D = $Actors/DoraActor
@onready var dora_sprite: Sprite2D = $Actors/DoraActor/Sprite2D
@onready var dora_emote: Node2D = $Actors/DoraActor/EmoteBubble

@onready var sembada_actor: Node2D = $Actors/SembadaActor
@onready var sembada_sprite: Sprite2D = $Actors/SembadaActor/Sprite2D
@onready var sembada_emote: Node2D = $Actors/SembadaActor/EmoteBubble

@onready var scene_badge_panel: PanelContainer = $CutsceneUI/RootControl/SceneBadgePanel
@onready var scene_badge_label: Label = $CutsceneUI/RootControl/SceneBadgePanel/SceneBadgeLabel
@onready var skip_button: Button = $CutsceneUI/RootControl/SkipButton
@onready var dialogue_dock: Control = $CutsceneUI/RootControl/DialogueDock
@onready var portrait_frame: PanelContainer = $CutsceneUI/RootControl/DialogueDock/CenterContainer/DialoguePanel/HBoxContainer/PortraitFrame
@onready var portrait_rect: TextureRect = $CutsceneUI/RootControl/DialogueDock/CenterContainer/DialoguePanel/HBoxContainer/PortraitFrame/PortraitRect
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
var _boat_bob_time: float = 0.0
var _boat_base_y: float = 515.0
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
	continue_hint_label.visible = true
	continue_hint_label.modulate.a = 0.0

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
	elif not _is_transitioning and not _is_exiting and continue_hint_label.modulate.a > 0.01:
		_hint_pulse_time += delta
		continue_hint_label.modulate.a = 0.65 + 0.35 * sin(_hint_pulse_time * 4.2)

	if boat_actor.visible:
		_boat_bob_time += delta
		boat_actor.position.y = _boat_base_y + sin(_boat_bob_time * 3.0) * 5.0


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
		_finish_to_level_2()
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
		continue_hint_label.modulate.a = 0.0
		if _current_scene_number != 0:
			await _fade_screen(1.0, 0.42)
		if _is_exiting or not is_inside_tree():
			return
		_setup_scene_stage(target_scene)
		_current_scene_number = target_scene
		await _fade_screen(0.0, 0.45)
		if _is_exiting or not is_inside_tree():
			return
		_is_transitioning = false

	_apply_dialogue_box(beat)
	var action_name: String = str(beat.get("action", ""))
	if not action_name.is_empty():
		_run_beat_action(action_name)


func _setup_scene_stage(scene_num: int) -> void:
	aji_saka_emote.call("hide_emote")
	dora_emote.call("hide_emote")
	sembada_emote.call("hide_emote")
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()

	majethi_dock_props.visible = (scene_num == 1)
	medangkamulan_props.visible = (scene_num == 2)

	if scene_num == 1:
		# Dermaga Pulau Majethi (Senja Cerah)
		_build_stage_tilemap(TILESET_MAJETHI_TEX, 1)
		stage_tint.color = Color(1.0, 0.9, 0.72, 1.0)
		scene_badge_label.text = "Keberangkatan — Dermaga Pulau Majethi"

		sembada_actor.visible = true
		sembada_actor.position = Vector2(855.0, 492.0)
		sembada_sprite.frame_coords = Vector2i(0, 2) # facing east toward boat

		boat_actor.visible = true
		boat_aji_sprite.visible = true
		boat_dora_sprite.visible = true
		_boat_base_y = 515.0
		boat_actor.position = Vector2(1140.0, _boat_base_y)

		aji_saka_actor.visible = false
		dora_actor.visible = false

		cutscene_camera.position = Vector2(980.0, 505.0)
		cutscene_camera.zoom = Vector2(1.08, 1.08)
	else:
		# Perbatasan Medangkamulan (Muram)
		_build_stage_tilemap(TILESET_DESA_TEX, 2)
		stage_tint.color = Color(0.56, 0.60, 0.74, 1.0)
		scene_badge_label.text = "Kedatangan — Perbatasan Medangkamulan"

		sembada_actor.visible = false
		boat_actor.visible = true
		boat_aji_sprite.visible = false
		boat_dora_sprite.visible = false
		_boat_base_y = 524.0
		boat_actor.position = Vector2(610.0, _boat_base_y)

		aji_saka_actor.visible = true
		aji_saka_actor.position = Vector2(900.0, 494.0)
		aji_saka_sprite.frame_coords = Vector2i(0, 2)

		dora_actor.visible = true
		dora_actor.position = Vector2(826.0, 534.0)
		dora_sprite.frame_coords = Vector2i(0, 2)

		cutscene_camera.position = Vector2(910.0, 505.0)
		cutscene_camera.zoom = Vector2(1.12, 1.12)


func _run_beat_action(action_name: String) -> void:
	match action_name:
		"sembada_wave":
			sembada_emote.call("show_emote", "!", 1.8)
			var wave_tw: Tween = create_tween()
			wave_tw.tween_property(sembada_actor, "position:y", 484.0, 0.18)
			wave_tw.tween_property(sembada_actor, "position:y", 492.0, 0.18)
			wave_tw.tween_property(sembada_actor, "position:y", 484.0, 0.18)
			wave_tw.tween_property(sembada_actor, "position:y", 492.0, 0.18)
			AudioManager.play_sfx("correct")

		"boat_sail_east":
			var sail_tw: Tween = create_tween()
			sail_tw.tween_property(boat_actor, "position:x", 1420.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_tween_camera(Vector2(1140.0, 505.0), Vector2(1.16, 1.16), 2.4)
			AudioManager.play_sfx("dash")

		"boat_land_java":
			var land_tw: Tween = create_tween()
			land_tw.tween_property(boat_actor, "position:x", 666.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_tween_camera(Vector2(930.0, 505.0), Vector2(1.16, 1.16), 1.4)

		"dora_observe_village":
			dora_emote.call("show_emote", "?", 1.8)

		"aji_saka_step_in":
			aji_saka_emote.call("show_emote", "!", 1.6)
			var step_tw: Tween = create_tween()
			step_tw.tween_property(aji_saka_actor, "position:x", 965.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			AudioManager.play_sfx("correct")


func _apply_dialogue_box(beat: Dictionary) -> void:
	speaker_label.text = str(beat["speaker"])
	var full_text: String = str(beat["text"])
	dialogue_label.text = full_text
	dialogue_label.visible_characters = 0
	_full_text_length = full_text.length()
	_type_progress = 0.0
	_is_typing = true
	continue_hint_label.visible = true
	continue_hint_label.modulate.a = 0.0

	var portrait_key: String = str(beat.get("portrait", ""))
	var portrait_tex: Texture2D = null
	match portrait_key:
		"aji_saka":
			portrait_tex = PORTRAIT_AJI_SAKA
		"dora":
			portrait_tex = PORTRAIT_DORA
		"sembada":
			portrait_tex = PORTRAIT_SEMBADA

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
	_finish_to_level_2()


func _finish_to_level_2() -> void:
	if _is_exiting:
		return
	_is_exiting = true
	_is_typing = false
	skip_button.disabled = true
	await _fade_screen(1.0, 0.35)
	if not is_inside_tree():
		return
	GameManager.set_state(GameManager.GameState.PLAYING)
	get_tree().change_scene_to_file(LEVEL_2_SCENE_PATH)


func _build_stage_tilemap(tileset_tex: Texture2D, scene_num: int) -> void:
	sea_tilemap.clear()
	stage_tilemap.clear()

	# Unified deep-blue ocean water layer (identical tile & color across SC-05 and SC-06, zero checkerboard)
	var sea_ts: TileSet = TileSet.new()
	sea_ts.tile_size = Vector2i(64, 64)
	var sea_atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	sea_atlas.texture = TILESET_DESA_TEX
	sea_atlas.texture_region_size = Vector2i(64, 64)
	sea_atlas.create_tile(Vector2i(0, 1))
	sea_ts.add_source(sea_atlas, 0)
	sea_tilemap.tile_set = sea_ts
	# Neutralize warm StageTint on scene 1 so rendered ocean blue matches scene 2 exactly
	sea_tilemap.modulate = Color(0.56, 0.6667, 1.0278, 1.0) if scene_num == 1 else Color(1.0, 1.0, 1.0, 1.0)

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

	for x: int in range(34):
		for y: int in range(19):
			if scene_num == 1:
				# Dermaga Timur Majethi: land on west, sandy shore, wooden pier over uniform deep-blue sea east
				if x >= 16:
					sea_tilemap.set_cell(Vector2i(x, y), 0, Vector2i(0, 1))
					if y >= 7 and y <= 8 and x == 16:
						stage_tilemap.set_cell(Vector2i(x, y), 0, Vector2i(2, 2))
					continue
				var tile: Vector2i = Vector2i(0, 0)
				if x >= 14:
					tile = Vector2i(0, 2)
				else:
					tile = Vector2i(1, 0) if (x * 5 + y * 7) % 3 == 0 else Vector2i(0, 0)
				if y >= 7 and y <= 8 and x >= 11:
					tile = Vector2i(2, 2) # wooden pier
				stage_tilemap.set_cell(Vector2i(x, y), 0, tile)
			else:
				# Perbatasan Medangkamulan: uniform deep-blue sea west (x <= 11), sandy beach (x 12..13), village east
				if x <= 11:
					sea_tilemap.set_cell(Vector2i(x, y), 0, Vector2i(0, 1))
					continue
				var tile2: Vector2i = Vector2i(0, 0)
				if x == 12 or x == 13:
					tile2 = Vector2i(1, 1)
				elif y <= 3 or y >= 13:
					tile2 = Vector2i(3, 2)
				elif y >= 7 and y <= 8:
					tile2 = Vector2i(2, 0)
				else:
					tile2 = Vector2i(1, 0) if (x + y) % 4 == 0 else Vector2i(0, 0)
				stage_tilemap.set_cell(Vector2i(x, y), 0, tile2)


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
		scene_badge_panel.offset_right = left_m + 410.0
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
