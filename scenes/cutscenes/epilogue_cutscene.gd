extends Node2D

const REFLECTION_QUIZ_SCENE_PATH: String = "res://scenes/ui/reflection_quiz.tscn"
const TILESET_ISTANA_TEX: Texture2D = preload("res://assets/tilesets/tileset_istana.png")
const TILESET_MAJETHI_TEX: Texture2D = preload("res://assets/tilesets/tileset_majethi.png")

const PORTRAIT_AJI_SAKA: Texture2D = preload("res://assets/sprites/portraits/aji_saka_portrait.png")
const PORTRAIT_DORA: Texture2D = preload("res://assets/sprites/portraits/dora_portrait.png")
const PORTRAIT_SEMBADA: Texture2D = preload("res://assets/sprites/portraits/sembada_portrait.png")

const TYPEWRITER_CPS: float = 56.0
const ADVANCE_DEBOUNCE_MSEC: int = 150
const SAFE_MARGIN_X: float = 32.0
const SAFE_MARGIN_Y: float = 28.0

const CUTSCENE_BEATS: Array[Dictionary] = [
	# SC-09 — Pendopo Keraton Damai
	{
		"scene": 1,
		"speaker": "Narator",
		"portrait": "",
		"text": "Dengan jatuhnya Prabu Dewata Cengkar ke Laut Selatan, Kerajaan Medangkamulan kembali bermandikan cahaya mentari yang damai. Aji Saka dinobatkan memimpin rakyat dengan adil dan bijaksana."
	},
	{
		"scene": 1,
		"action": "aji_saka_order_dora",
		"speaker": "Aji Saka",
		"portrait": "aji_saka",
		"text": "Medangkamulan telah damai, Dora. Pergilah ke Majethi dan ambil keris pusakaku."
	},
	{
		"scene": 1,
		"action": "dora_depart_palace",
		"speaker": "Dora",
		"portrait": "dora",
		"text": "Siap, Tuan Aji Saka! Hamba segera berlayar menuju Pulau Majethi untuk menjemput keris pusaka milik Tuan."
	},
	# SC-10 — Pulau Majethi: Pertemuan Dora & Sembada (Konflik Amanah + 1 Pilihan Refleksi Empati)
	{
		"scene": 2,
		"action": "dora_meet_sembada",
		"speaker": "Dora",
		"portrait": "dora",
		"text": "Sembada! Aku datang membawa perintah langsung Tuan Aji Saka. Medangkamulan telah damai, dan beliau memintaku mengambil kembali keris pusaka itu!"
	},
	{
		"scene": 2,
		"action": "sembada_uphold_oath",
		"speaker": "Sembada",
		"portrait": "sembada",
		"text": "Maafkan aku, Dora — aku tidak meragukan kesetiaanmu, namun Tuan Aji Saka berpesan tegas kepadaku agar tidak menyerahkan pusaka ini kepada siapa pun selain dirinya sendiri!"
	},
	{
		"scene": 2,
		"action": "prompt_empathy_reflection",
		"speaker": "Narator (Refleksi Empati)",
		"portrait": "",
		"text": "Keduanya sama-sama setia menjaga amanah dari tuan yang sama, namun pesan yang terputus memicu benturan kesetiaan. Apa renunganmu melihat peristiwa ini?"
	},
	# SC-11 — Visual Puitis Ramah Anak (Siluet + Ascending Light tanpa darah)
	{
		"scene": 3,
		"action": "ascending_light_finale",
		"speaker": "Narator",
		"portrait": "",
		"text": "Di bawah langit senja Pulau Majethi, kedua abdi yang sama-sama sakti dan teguh memegang janji itu pun gugur bersama demi kehormatan amanah yang mereka junjung tinggi."
	},
	{
		"scene": 3,
		"speaker": "Narator",
		"portrait": "",
		"text": "Cahaya emas kesetiaan membubung tenang ke angkasa, meninggalkan pelajaran abadi bahwa kesetiaan tulus perlu selalu disertai komunikasi yang utuh dan jelas."
	},
	# SC-12 — Refleksi Hanacaraka (20 Aksara Jawa)
	{
		"scene": 4,
		"action": "show_hanacaraka_scroll",
		"speaker": "Aji Saka",
		"portrait": "aji_saka",
		"text": "Dora... Sembada... kesetiaan kalian berdua tak akan pernah kulupakan. Akan kutuliskan kisah kalian dalam dua puluh aksara Jawa — Ha Na Ca Ra Ka hingga Ma Ga Ba Tha Nga — agar dikenang sepanjang masa."
	},
	{
		"scene": 4,
		"speaker": "Narator",
		"portrait": "",
		"text": "Dari kisah pengorbanan Dora dan Sembada lahirlah susunan 20 Aksara Jawa (Hanacaraka). Kini, saatnya menguji pemahamanmu pada Kuis Evaluasi Akhir!"
	}
]

@onready var stage_tilemap: TileMapLayer = $StageTileMap
@onready var stage_tint: CanvasModulate = $StageTint
@onready var cutscene_camera: Camera2D = $CutsceneCamera

@onready var palace_props: Node2D = $StageProps/PalaceProps
@onready var majethi_props: Node2D = $StageProps/MajethiProps
@onready var poetic_stage: Node2D = $StageProps/PoeticStage
@onready var light_pillar: Polygon2D = $StageProps/PoeticStage/LightPillar
@onready var ascending_particles: GPUParticles2D = $StageProps/PoeticStage/AscendingLightParticles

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
@onready var hanacaraka_scroll_panel: PanelContainer = $CutsceneUI/RootControl/HanacarakaScrollPanel
@onready var empathy_choice_box: PanelContainer = $CutsceneUI/RootControl/EmpathyChoiceBox
@onready var empathy_choice_1: Button = $CutsceneUI/RootControl/EmpathyChoiceBox/VBox/Choice1Button
@onready var empathy_choice_2: Button = $CutsceneUI/RootControl/EmpathyChoiceBox/VBox/Choice2Button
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
var _waiting_empathy_choice: bool = false
var _type_progress: float = 0.0
var _full_text_length: int = 0
var _hint_pulse_time: float = 0.0
var _last_advance_msec: int = 0
var _camera_tween: Tween = null


func _ready() -> void:
	GameManager.set_state(GameManager.GameState.CUTSCENE)
	AudioManager.play_bgm("gamelan_bgm")

	_configure_ascending_light_particles()
	skip_button.pressed.connect(_on_skip_pressed)
	empathy_choice_1.pressed.connect(_on_empathy_choice_selected.bind(0))
	empathy_choice_2.pressed.connect(_on_empathy_choice_selected.bind(1))

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_margins):
		vp.size_changed.connect(_apply_safe_margins)
	_apply_safe_margins()

	fade_overlay.visible = true
	fade_overlay.color = Color(0.0, 0.0, 0.0, 1.0)
	hanacaraka_scroll_panel.visible = false
	empathy_choice_box.visible = false
	dialogue_label.text = ""
	continue_hint_label.visible = false

	call_deferred("_begin_cutscene")


func _exit_tree() -> void:
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_apply_safe_margins):
		vp.size_changed.disconnect(_apply_safe_margins)


func _configure_ascending_light_particles() -> void:
	if ascending_particles == null:
		return
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 0.98, 0.85, 1.0),
		Color(1.0, 0.86, 0.42, 0.72),
		Color(1.0, 0.82, 0.35, 0.0)
	])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 24
	tex.height = 24
	ascending_particles.texture = tex

	var mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(130.0, 24.0, 1.0)
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 16.0
	mat.initial_velocity_min = 38.0
	mat.initial_velocity_max = 82.0
	mat.gravity = Vector3(0.0, -18.0, 0.0)
	mat.scale_min = 0.55
	mat.scale_max = 1.45
	mat.color = Color(1.0, 0.94, 0.62, 0.95)
	ascending_particles.process_material = mat
	ascending_particles.amount = 26
	ascending_particles.lifetime = 3.2
	ascending_particles.emitting = false


func _process(delta: float) -> void:
	if _is_typing:
		_type_progress += delta * TYPEWRITER_CPS
		var chars_to_show: int = int(_type_progress)
		if chars_to_show >= _full_text_length:
			_finish_typewriter()
		else:
			dialogue_label.visible_characters = chars_to_show
	elif not _is_transitioning and not _is_exiting and not _waiting_empathy_choice and continue_hint_label.visible:
		_hint_pulse_time += delta
		continue_hint_label.modulate.a = 0.65 + 0.35 * sin(_hint_pulse_time * 4.2)


func _unhandled_input(event: InputEvent) -> void:
	if _is_exiting or _is_transitioning or _waiting_empathy_choice:
		return

	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_handle_advance_input()
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			if _is_point_on_ui_button(st.position):
				return
			get_viewport().set_input_as_handled()
			_handle_advance_input()
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _is_point_on_ui_button(mb.position):
				return
			get_viewport().set_input_as_handled()
			_handle_advance_input()


func _is_point_on_ui_button(point: Vector2) -> bool:
	if skip_button != null and skip_button.visible and skip_button.get_global_rect().has_point(point):
		return true
	if empathy_choice_box != null and empathy_choice_box.visible and empathy_choice_box.get_global_rect().has_point(point):
		return true
	return false


func _begin_cutscene() -> void:
	await _show_beat(0)


func _handle_advance_input() -> void:
	if _is_exiting or _is_transitioning or _waiting_empathy_choice:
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
		_finish_to_reflection_quiz()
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
		empathy_choice_box.visible = false
		_waiting_empathy_choice = false
		if _current_scene_number != 0:
			await _fade_screen(1.0, 0.45)
		if _is_exiting or not is_inside_tree():
			return
		_setup_scene_stage(target_scene)
		_current_scene_number = target_scene
		await _fade_screen(0.0, 0.48)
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
	hanacaraka_scroll_panel.visible = false
	empathy_choice_box.visible = false
	ascending_particles.emitting = false
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()

	palace_props.visible = (scene_num == 1 or scene_num == 4)
	majethi_props.visible = (scene_num == 2)
	poetic_stage.visible = (scene_num == 3)

	# Reset silhouette colors
	aji_saka_actor.modulate = Color(1.0, 1.0, 1.0, 1.0)
	dora_actor.modulate = Color(1.0, 1.0, 1.0, 1.0)
	sembada_actor.modulate = Color(1.0, 1.0, 1.0, 1.0)

	match scene_num:
		1:
			# SC-09: Pendopo Keraton Damai (Cerah penuh)
			_build_stage_tilemap(TILESET_ISTANA_TEX, 1)
			stage_tint.color = Color(1.0, 1.0, 1.0, 1.0)
			scene_badge_label.text = "Epilog — Pendopo Keraton Damai"

			aji_saka_actor.visible = true
			aji_saka_actor.position = Vector2(930.0, 495.0)
			aji_saka_sprite.frame_coords = Vector2i(0, 2)

			dora_actor.visible = true
			dora_actor.position = Vector2(1055.0, 495.0)
			dora_sprite.frame_coords = Vector2i(0, 1)

			sembada_actor.visible = false
			cutscene_camera.position = Vector2(985.0, 505.0)
			cutscene_camera.zoom = Vector2(1.12, 1.12)

		2:
			# SC-10: Pulau Majethi — Dora & Sembada
			_build_stage_tilemap(TILESET_MAJETHI_TEX, 2)
			stage_tint.color = Color(0.96, 0.82, 0.64, 1.0)
			scene_badge_label.text = "Epilog — Pertemuan Dora & Sembada di Majethi"

			aji_saka_actor.visible = false
			dora_actor.visible = true
			dora_actor.position = Vector2(855.0, 495.0)
			dora_sprite.frame_coords = Vector2i(0, 2)

			sembada_actor.visible = true
			sembada_actor.position = Vector2(1070.0, 495.0)
			sembada_sprite.frame_coords = Vector2i(0, 1)

			cutscene_camera.position = Vector2(965.0, 505.0)
			cutscene_camera.zoom = Vector2(1.15, 1.15)

		3:
			# SC-11: Visual Puitis Ramah Anak (Siluet Gelap + Ascending Light tanpa darah)
			stage_tilemap.clear()
			stage_tint.color = Color(1.0, 1.0, 1.0, 1.0)
			scene_badge_label.text = "Epilog — Kesetiaan Amanah (Cahaya Keabadian)"

			aji_saka_actor.visible = false
			dora_actor.visible = true
			dora_actor.position = Vector2(910.0, 495.0)
			dora_sprite.frame_coords = Vector2i(0, 2)
			dora_actor.modulate = Color(0.06, 0.05, 0.1, 0.96)

			sembada_actor.visible = true
			sembada_actor.position = Vector2(1030.0, 495.0)
			sembada_sprite.frame_coords = Vector2i(0, 1)
			sembada_actor.modulate = Color(0.06, 0.05, 0.1, 0.96)

			light_pillar.modulate = Color(1.0, 0.94, 0.64, 0.0)
			light_pillar.scale = Vector2(0.4, 0.2)
			ascending_particles.emitting = true

			cutscene_camera.position = Vector2(970.0, 470.0)
			cutscene_camera.zoom = Vector2(1.12, 1.12)

		4:
			# SC-12: Refleksi Hanacaraka
			_build_stage_tilemap(TILESET_ISTANA_TEX, 1)
			stage_tint.color = Color(1.0, 0.96, 0.88, 1.0)
			scene_badge_label.text = "Epilog — Lahirnya 20 Aksara Jawa (Hanacaraka)"

			aji_saka_actor.visible = true
			aji_saka_actor.position = Vector2(970.0, 520.0)
			aji_saka_sprite.frame_coords = Vector2i(0, 0)
			dora_actor.visible = false
			sembada_actor.visible = false

			cutscene_camera.position = Vector2(970.0, 505.0)
			cutscene_camera.zoom = Vector2(1.1, 1.1)


func _run_beat_action(action_name: String) -> void:
	match action_name:
		"aji_saka_order_dora":
			aji_saka_emote.call("show_emote", "!", 1.6)
			AudioManager.play_sfx("correct")

		"dora_depart_palace":
			dora_emote.call("show_emote", "!", 1.4)
			dora_sprite.frame_coords = Vector2i(0, 2)
			var walk_tw: Tween = create_tween()
			walk_tw.tween_property(dora_actor, "position:x", 1220.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

		"dora_meet_sembada":
			dora_emote.call("show_emote", "!", 1.6)
			var step_tw: Tween = create_tween()
			step_tw.tween_property(dora_actor, "position:x", 920.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

		"sembada_uphold_oath":
			sembada_emote.call("show_emote", "?", 1.6)

		"prompt_empathy_reflection":
			_waiting_empathy_choice = true
			continue_hint_label.visible = false
			empathy_choice_box.visible = true
			empathy_choice_1.grab_focus()

		"ascending_light_finale":
			# Cahaya emas naik perlahan ke langit & siluet larut dalam cahaya damai
			var light_tw: Tween = create_tween()
			light_tw.set_parallel(true)
			light_tw.tween_property(light_pillar, "modulate:a", 0.72, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			light_tw.tween_property(light_pillar, "scale", Vector2(1.15, 1.25), 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			light_tw.tween_property(dora_actor, "modulate:a", 0.22, 2.5).set_delay(0.6)
			light_tw.tween_property(sembada_actor, "modulate:a", 0.22, 2.5).set_delay(0.6)
			_tween_camera(Vector2(970.0, 435.0), Vector2(1.22, 1.22), 2.8)
			AudioManager.play_sfx("pickup")

		"show_hanacaraka_scroll":
			hanacaraka_scroll_panel.visible = true
			hanacaraka_scroll_panel.modulate.a = 0.0
			var sc_tw: Tween = create_tween()
			sc_tw.tween_property(hanacaraka_scroll_panel, "modulate:a", 1.0, 0.75).set_trans(Tween.TRANS_SINE)
			AudioManager.play_hanacaraka_song()


func _on_empathy_choice_selected(choice_idx: int) -> void:
	if not _waiting_empathy_choice:
		return
	_waiting_empathy_choice = false
	_last_advance_msec = Time.get_ticks_msec()
	empathy_choice_box.visible = false
	AudioManager.play_sfx("correct")
	DialogueManager.set_flag("epilogue_empathy_reflected", true)

	if choice_idx == 0:
		dialogue_label.text = "Benar sekali... Keduanya sama-sama setia memegang amanah. Namun pesan yang tidak tersampaikan utuh kepada keduanya membuat kesetiaan itu berujung pada tragedi yang mengharukan."
	else:
		dialogue_label.text = "Renungan yang bijak... Komunikasi yang jelas dan utuh amatlah penting agar niat baik dan kesetiaan tidak berubah menjadi kesalahpahaman."
	_finish_typewriter()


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
	continue_hint_label.visible = not _waiting_empathy_choice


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
	_finish_to_reflection_quiz()


func _finish_to_reflection_quiz() -> void:
	if _is_exiting:
		return
	_is_exiting = true
	_is_typing = false
	_waiting_empathy_choice = false
	skip_button.disabled = true
	AudioManager.stop_aksara_voice()
	await _fade_screen(1.0, 0.35)
	if not is_inside_tree():
		return
	GameManager.set_state(GameManager.GameState.PLAYING)
	get_tree().change_scene_to_file(REFLECTION_QUIZ_SCENE_PATH)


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

	for x: int in range(34):
		for y: int in range(19):
			var tile: Vector2i = Vector2i(0, 0)
			if scene_num == 1:
				if y >= 7 and y <= 8:
					tile = Vector2i(2, 0)
				else:
					tile = Vector2i(1, 3) if (x + y) % 2 == 0 else Vector2i(0, 1)
			else:
				if x <= 7:
					tile = Vector2i(3, 1) if x <= 5 else Vector2i(2, 1)
				elif x <= 10:
					tile = Vector2i(0, 2)
				elif y >= 7 and y <= 8 and x >= 10 and x <= 23:
					tile = Vector2i(3, 0)
				else:
					tile = Vector2i(1, 0) if (x * 5 + y * 7) % 3 == 0 else Vector2i(0, 0)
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
		scene_badge_panel.offset_right = left_m + 460.0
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
