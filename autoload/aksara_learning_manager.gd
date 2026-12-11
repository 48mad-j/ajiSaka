extends Node

signal aksara_progress_changed(aksara_name: String, record: Dictionary)
signal score_updated(final_score: float, breakdown: Dictionary)
signal all_progress_reset()

const AKSARA_ORDER: PackedStringArray = [
	"Ha", "Na", "Ca", "Ra", "Ka",
	"Da", "Ta", "Sa", "Wa", "La",
	"Pa", "Dha", "Ja", "Ya", "Nya",
	"Ma", "Ga", "Ba", "Tha", "Nga"
]

const STATUS_LOCKED: String = "Terkunci"
const STATUS_RECOGNIZED: String = "Dikenal"
const STATUS_PRACTICED: String = "Dilatih"
const STATUS_MASTERED: String = "Dikuasai"

const VALID_STATUSES: PackedStringArray = [
	STATUS_LOCKED,
	STATUS_RECOGNIZED,
	STATUS_PRACTICED,
	STATUS_MASTERED
]

const ROW_METADATA: Array[Dictionary] = [
	{
		"row": 1,
		"letters": ["Ha", "Na", "Ca", "Ra", "Ka"],
		"meaning": "Ada utusan",
		"legend_note": "Aji Saka memiliki dua abdi setia, Dora dan Sembada, yang menerima amanah pusaka."
	},
	{
		"row": 2,
		"letters": ["Da", "Ta", "Sa", "Wa", "La"],
		"meaning": "Saling berselisih",
		"legend_note": "Kesalahpahaman pesan membuat kedua utusan berselisih karena teguh memegang janji."
	},
	{
		"row": 3,
		"letters": ["Pa", "Dha", "Ja", "Ya", "Nya"],
		"meaning": "Sama-sama sakti",
		"legend_note": "Keduanya sama-sama tangguh, setia, dan pantang menyerah membela amanah tuannya."
	},
	{
		"row": 4,
		"letters": ["Ma", "Ga", "Ba", "Tha", "Nga"],
		"meaning": "Sama-sama menjadi mayat",
		"legend_note": "Tragedi tersebut menjadi pengingat abadi akan pentingnya komunikasi yang utuh dan bijaksana."
	}
]

const AKSARA_DATABASE: Array[Dictionary] = [
	# Baris 1 — "Ada utusan"
	{
		"id": "ha",
		"name": "Ha",
		"row": 1,
		"row_meaning": "Ada utusan",
		"pronunciation_note": "Dibaca 'ho' atau 'a' lembut (konsonan h ringan / vokal terbuka ala Jawa).",
		"description": "Aksara pembuka Hanacaraka; melambangkan awal kisah utusan setia Aji Saka.",
		"audio_file": "ha.ogg"
	},
	{
		"id": "na",
		"name": "Na",
		"row": 1,
		"row_meaning": "Ada utusan",
		"pronunciation_note": "Dibaca 'no' (nasal dental ringan; ujung lidah menyentuh pangkal gigi atas).",
		"description": "Aksara ke-2 pada baris pertama bersama Ha membentuk ungkapan 'hana' (ada).",
		"audio_file": "na.ogg"
	},
	{
		"id": "ca",
		"name": "Ca",
		"row": 1,
		"row_meaning": "Ada utusan",
		"pronunciation_note": "Dibaca 'co' (bunyi 'c' jelas seperti pada kata 'cara', bukan 'ka').",
		"description": "Aksara ke-3; awal dari kata 'caraka' yang berarti utusan atau abdi pembawa pesan.",
		"audio_file": "ca.ogg"
	},
	{
		"id": "ra",
		"name": "Ra",
		"row": 1,
		"row_meaning": "Ada utusan",
		"pronunciation_note": "Dibaca 'ro' dengan getaran lidah jelas (alveolar bergetar).",
		"description": "Aksara ke-4 dengan bentuk ringkas; bagian tengah dari kata 'caraka'.",
		"audio_file": "ra.ogg"
	},
	{
		"id": "ka",
		"name": "Ka",
		"row": 1,
		"row_meaning": "Ada utusan",
		"pronunciation_note": "Dibaca 'ko' (konsonan velar tak bersuara, tegas di pangkal tenggorokan).",
		"description": "Aksara ke-5 penutup baris pertama 'Ha-Na-Ca-Ra-Ka' (Ada utusan).",
		"audio_file": "ka.ogg"
	},
	# Baris 2 — "Saling berselisih"
	{
		"id": "da",
		"name": "Da",
		"row": 2,
		"row_meaning": "Saling berselisih",
		"pronunciation_note": "DENTAL ('do' ringan): ujung lidah menyentuh pangkal gigi atas — BERBEDA dari Dha (retrofleks) yang lebih berat!",
		"description": "Aksara ke-6 pembuka baris kedua 'Da-Ta-Sa-Wa-La' (Saling berselisih).",
		"audio_file": "da.ogg"
	},
	{
		"id": "ta",
		"name": "Ta",
		"row": 2,
		"row_meaning": "Saling berselisih",
		"pronunciation_note": "DENTAL ('to' ringan): ujung lidah menyentuh gigi atas — BERBEDA dari Tha (retrofleks) yang ditekuk ke langit-langit!",
		"description": "Aksara ke-7; bunyi dental ringan yang berpasangan kontras dengan Tha pada baris ke-4.",
		"audio_file": "ta.ogg"
	},
	{
		"id": "sa",
		"name": "Sa",
		"row": 2,
		"row_meaning": "Saling berselisih",
		"pronunciation_note": "Dibaca 'so' (bunyi desis 's' jernih di belakang gigi atas).",
		"description": "Aksara ke-8; bagian tengah dari baris kedua 'datasawala'.",
		"audio_file": "sa.ogg"
	},
	{
		"id": "wa",
		"name": "Wa",
		"row": 2,
		"row_meaning": "Saling berselisih",
		"pronunciation_note": "Dibaca 'wo' lembut dengan kedua bibir sedikit membulat.",
		"description": "Aksara ke-9; melengkapi ungkapan 'sawala' yang bermakna berbeda pendapat atau berselisih.",
		"audio_file": "wa.ogg"
	},
	{
		"id": "la",
		"name": "La",
		"row": 2,
		"row_meaning": "Saling berselisih",
		"pronunciation_note": "Dibaca 'lo' (bunyi 'l' terang, ujung lidah menyentuh gusi atas).",
		"description": "Aksara ke-10 penutup baris kedua 'Da-Ta-Sa-Wa-La' (Saling berselisih).",
		"audio_file": "la.ogg"
	},
	# Baris 3 — "Sama-sama sakti"
	{
		"id": "pa",
		"name": "Pa",
		"row": 3,
		"row_meaning": "Sama-sama sakti",
		"pronunciation_note": "Dibaca 'po' (bilabial tak bersuara; kedua bibir merapat lalu dilepas ringan).",
		"description": "Aksara ke-11 pembuka baris ketiga 'Pa-Dha-Ja-Ya-Nya' (Sama-sama sakti).",
		"audio_file": "pa.ogg"
	},
	{
		"id": "dha",
		"name": "Dha",
		"row": 3,
		"row_meaning": "Sama-sama sakti",
		"pronunciation_note": "RETROFLEKS ('dho' berat/tebal): ujung lidah ditekuk sedikit ke langit-langit mulut — BERBEDA dari Da (dental) yang ringan!",
		"description": "Aksara ke-12; bersama Pa membentuk 'padha' (sama-sama). Perhatikan pelafalan retrofleksnya!",
		"audio_file": "da2.ogg"
	},
	{
		"id": "ja",
		"name": "Ja",
		"row": 3,
		"row_meaning": "Sama-sama sakti",
		"pronunciation_note": "Dibaca 'jo' (konsonan palatal bersuara seperti pada kata 'jaya').",
		"description": "Aksara ke-13; awal kata 'jaya' yang berarti unggul, kuat, atau sakti.",
		"audio_file": "ja.ogg"
	},
	{
		"id": "ya",
		"name": "Ya",
		"row": 3,
		"row_meaning": "Sama-sama sakti",
		"pronunciation_note": "Dibaca 'yo' (semivokal palatal halus).",
		"description": "Aksara ke-14 dengan tiga lengkungan khas; melengkapi kata 'jaya'.",
		"audio_file": "ya.ogg"
	},
	{
		"id": "nya",
		"name": "Nya",
		"row": 3,
		"row_meaning": "Sama-sama sakti",
		"pronunciation_note": "Dibaca 'nyo' (bunyi sengau palatal seperti 'ny' pada kata 'nyata').",
		"description": "Aksara ke-15 penutup baris ketiga 'Pa-Dha-Ja-Ya-Nya' (Sama-sama sakti).",
		"audio_file": "nya.ogg"
	},
	# Baris 4 — "Sama-sama menjadi mayat"
	{
		"id": "ma",
		"name": "Ma",
		"row": 4,
		"row_meaning": "Sama-sama menjadi mayat",
		"pronunciation_note": "Dibaca 'mo' (nasal bilabial dengan bibir tertutup lalu terbuka).",
		"description": "Aksara ke-16 pembuka baris keempat 'Ma-Ga-Ba-Tha-Nga' (Sama-sama menjadi mayat).",
		"audio_file": "ma.ogg"
	},
	{
		"id": "ga",
		"name": "Ga",
		"row": 4,
		"row_meaning": "Sama-sama menjadi mayat",
		"pronunciation_note": "Dibaca 'go' (konsonan velar bersuara mantap di belakang rongga mulut).",
		"description": "Aksara ke-17 dengan lengkung khas; bersama Ma membentuk 'maga'.",
		"audio_file": "ga.ogg"
	},
	{
		"id": "ba",
		"name": "Ba",
		"row": 4,
		"row_meaning": "Sama-sama menjadi mayat",
		"pronunciation_note": "Dibaca 'bo' (bilabial bersuara mantap).",
		"description": "Aksara ke-18; awal kata 'bathanga' (jasad/mayat) dalam kisah legenda.",
		"audio_file": "ba.ogg"
	},
	{
		"id": "tha",
		"name": "Tha",
		"row": 4,
		"row_meaning": "Sama-sama menjadi mayat",
		"pronunciation_note": "RETROFLEKS ('tho' berat/tebal): ujung lidah ditekuk ke langit-langit — BERBEDA dari Ta (dental) yang ringan di ujung gigi!",
		"description": "Aksara ke-19; pasangan retrofleks dari Ta yang menegaskan bunyi 'th' khas bahasa Jawa.",
		"audio_file": "ta2.ogg"
	},
	{
		"id": "nga",
		"name": "Nga",
		"row": 4,
		"row_meaning": "Sama-sama menjadi mayat",
		"pronunciation_note": "Dibaca 'ngo' (bunyi sengau velar 'ng' seperti pada kata 'nganga').",
		"description": "Aksara ke-20 penutup seluruh 20 Aksara Nglegena Hanacaraka.",
		"audio_file": "nga.ogg"
	}
]

const EXPLORATION_LONTAR_TARGET: int = 3
const EXPLORATION_CLUES_TARGET: int = 5
const EXPLORATION_NPC_TARGET: int = 5

var aksara_data: Dictionary = {}
var puzzle_scores: Array[float] = []
var quiz_percent: float = 0.0
var quiz_completed: bool = false
var interacted_npcs: Array[String] = []
var total_attempts: int = 0
var total_correct_attempts: int = 0
var total_hints_used: int = 0

var _id_to_name: Dictionary = {}
var _info_by_name: Dictionary = {}
var _is_loading_save: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_lookup_tables()
	reset_all()
	call_deferred("_connect_game_manager_signals")


func _connect_game_manager_signals() -> void:
	if GameManager != null:
		if not GameManager.collection_updated.is_connected(_on_collection_changed):
			GameManager.collection_updated.connect(_on_collection_changed)
		if not GameManager.lontar_collected.is_connected(_on_lontar_collected_changed):
			GameManager.lontar_collected.connect(_on_lontar_collected_changed)


func _on_collection_changed() -> void:
	_emit_score_updated()


func _on_lontar_collected_changed(_aksara_name: String) -> void:
	_emit_score_updated()


func _build_lookup_tables() -> void:
	_id_to_name.clear()
	_info_by_name.clear()
	for entry: Dictionary in AKSARA_DATABASE:
		var aksara_name: String = str(entry["name"])
		var aksara_id: String = str(entry["id"])
		_id_to_name[aksara_id] = aksara_name
		_id_to_name[aksara_name] = aksara_name
		_id_to_name[aksara_name.to_lower()] = aksara_name
		_info_by_name[aksara_name] = entry


func _normalize_name(aksara_id_or_name: String) -> String:
	var key: String = aksara_id_or_name.strip_edges()
	if _id_to_name.has(key):
		return str(_id_to_name[key])
	var lower_key: String = key.to_lower()
	if _id_to_name.has(lower_key):
		return str(_id_to_name[lower_key])
	return ""


func _create_default_record() -> Dictionary:
	return {
		"correct_count": 0,
		"wrong_count": 0,
		"hint_used": false,
		"last_answer_result": false,
		"correct_count_no_hint": 0,
		"mastery_status": STATUS_LOCKED
	}


func reset_all() -> void:
	aksara_data.clear()
	for aksara_name: String in AKSARA_ORDER:
		aksara_data[aksara_name] = _create_default_record()
	puzzle_scores.clear()
	quiz_percent = 0.0
	quiz_completed = false
	interacted_npcs.clear()
	total_attempts = 0
	total_correct_attempts = 0
	total_hints_used = 0
	all_progress_reset.emit()
	_emit_score_updated()


func get_aksara_names() -> PackedStringArray:
	return AKSARA_ORDER


func get_all_aksara_info() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in AKSARA_DATABASE:
		result.append(entry.duplicate(true))
	return result


func get_aksara_info(aksara_id_or_name: String) -> Dictionary:
	var canonical: String = _normalize_name(aksara_id_or_name)
	if canonical.is_empty() or not _info_by_name.has(canonical):
		return {}
	return (_info_by_name[canonical] as Dictionary).duplicate(true)


func get_row_info(row_number: int) -> Dictionary:
	for row_entry: Dictionary in ROW_METADATA:
		if int(row_entry["row"]) == row_number:
			return row_entry.duplicate(true)
	return {}


func get_all_rows_info() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row_entry: Dictionary in ROW_METADATA:
		out.append(row_entry.duplicate(true))
	return out


func get_row_for_sequence(sequence: Array[String]) -> Dictionary:
	if sequence.is_empty():
		return {}
	var first_info: Dictionary = get_aksara_info(sequence[0])
	if first_info.is_empty():
		return {}
	return get_row_info(int(first_info["row"]))


func has_aksara(aksara_id_or_name: String) -> bool:
	return not _normalize_name(aksara_id_or_name).is_empty()


func get_record(aksara_id_or_name: String) -> Dictionary:
	var canonical: String = _normalize_name(aksara_id_or_name)
	if canonical.is_empty() or not aksara_data.has(canonical):
		return {}
	return (aksara_data[canonical] as Dictionary).duplicate(true)


func mark_recognized(aksara_id: String, auto_save: bool = true) -> bool:
	var canonical: String = _normalize_name(aksara_id)
	if canonical.is_empty() or not aksara_data.has(canonical):
		return false
	var rec: Dictionary = aksara_data[canonical] as Dictionary
	if str(rec["mastery_status"]) == STATUS_LOCKED:
		rec["mastery_status"] = STATUS_RECOGNIZED
		aksara_progress_changed.emit(canonical, rec.duplicate(true))
		_emit_score_updated()
		if auto_save:
			_save_progress_safe()
		return true
	return false


func record_hint_used(aksara_id: String, auto_save: bool = true) -> void:
	var canonical: String = _normalize_name(aksara_id)
	if canonical.is_empty() or not aksara_data.has(canonical):
		return
	var rec: Dictionary = aksara_data[canonical] as Dictionary
	rec["hint_used"] = true
	total_hints_used += 1
	if str(rec["mastery_status"]) == STATUS_LOCKED:
		rec["mastery_status"] = STATUS_RECOGNIZED
	aksara_progress_changed.emit(canonical, rec.duplicate(true))
	if auto_save:
		_save_progress_safe()


func record_evaluation(aksara_id: String, is_correct: bool, used_hint: bool = false, auto_save: bool = true) -> void:
	var canonical: String = _normalize_name(aksara_id)
	if canonical.is_empty() or not aksara_data.has(canonical):
		return
	var rec: Dictionary = aksara_data[canonical] as Dictionary
	total_attempts += 1

	if used_hint:
		rec["hint_used"] = true
		total_hints_used += 1

	if is_correct:
		total_correct_attempts += 1
		rec["correct_count"] = int(rec["correct_count"]) + 1
		rec["last_answer_result"] = true
		if not used_hint:
			rec["correct_count_no_hint"] = int(rec["correct_count_no_hint"]) + 1

		var no_hint_ok: int = int(rec["correct_count_no_hint"])
		var current_status: String = str(rec["mastery_status"])
		if no_hint_ok >= 2:
			rec["mastery_status"] = STATUS_MASTERED
		elif current_status == STATUS_LOCKED or current_status == STATUS_RECOGNIZED:
			rec["mastery_status"] = STATUS_PRACTICED
	else:
		rec["wrong_count"] = int(rec["wrong_count"]) + 1
		rec["last_answer_result"] = false
		if str(rec["mastery_status"]) == STATUS_LOCKED:
			rec["mastery_status"] = STATUS_RECOGNIZED

	aksara_progress_changed.emit(canonical, rec.duplicate(true))
	_emit_score_updated()
	if auto_save:
		_save_progress_safe()


# Backward-compatible wrappers
func record_answer(aksara_name: String, is_correct: bool, used_hint: bool = false) -> void:
	record_evaluation(aksara_name, is_correct, used_hint, true)


func record_sequence_result(sequence: Array[String], is_correct: bool, used_hint: bool = false) -> void:
	for aksara_name: String in sequence:
		record_evaluation(aksara_name, is_correct, used_hint, false)
	_save_progress_safe()


# --- Mathematical Score Formula: S = 0.5A + 0.3P + 0.2E (0..100) ---

func record_puzzle_score(attempts: int, used_hint: bool) -> float:
	var safe_attempts: int = maxi(1, attempts)
	var earned: float = 100.0
	if safe_attempts == 1:
		earned = 100.0
	elif safe_attempts == 2:
		earned = 75.0
	else:
		earned = 50.0

	if used_hint:
		earned = minf(earned, 70.0)

	puzzle_scores.append(earned)
	_emit_score_updated()
	_save_progress_safe()
	return earned


func record_quiz_score(correct_count: int, total_questions: int) -> float:
	quiz_percent = clampf((float(maxi(0, correct_count)) / float(maxi(1, total_questions))) * 100.0, 0.0, 100.0)
	quiz_completed = true
	_emit_score_updated()
	_save_progress_safe()
	return quiz_percent


func register_npc_interaction(npc_id: String) -> bool:
	var key: String = npc_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if interacted_npcs.has(key):
		return false
	interacted_npcs.append(key)
	_emit_score_updated()
	_save_progress_safe()
	return true


func get_mastery_counts() -> Dictionary:
	var counts: Dictionary = {
		STATUS_LOCKED: 0,
		STATUS_RECOGNIZED: 0,
		STATUS_PRACTICED: 0,
		STATUS_MASTERED: 0,
		"total": AKSARA_ORDER.size()
	}
	for aksara_name: String in AKSARA_ORDER:
		var rec: Dictionary = aksara_data[aksara_name] as Dictionary
		var status: String = str(rec.get("mastery_status", STATUS_LOCKED))
		if counts.has(status):
			counts[status] = int(counts[status]) + 1
	return counts


func get_mastered_count() -> int:
	var count: int = 0
	for aksara_name: String in AKSARA_ORDER:
		var rec: Dictionary = aksara_data[aksara_name] as Dictionary
		if str(rec.get("mastery_status", STATUS_LOCKED)) == STATUS_MASTERED:
			count += 1
	return count


func get_accuracy_score() -> float:
	if puzzle_scores.is_empty():
		return 0.0
	var total_sum: float = 0.0
	for val: float in puzzle_scores:
		total_sum += val
	return snappedf(clampf(total_sum / float(puzzle_scores.size()), 0.0, 100.0), 0.1)


func get_mastery_quiz_score() -> float:
	var mastered_pct: float = (float(get_mastered_count()) / 20.0) * 100.0
	var p_score: float = (0.5 * mastered_pct) + (0.5 * clampf(quiz_percent, 0.0, 100.0))
	return snappedf(clampf(p_score, 0.0, 100.0), 0.1)


func get_exploration_score() -> float:
	var lontar_found: int = 0
	var clues_found: int = 0
	var clues_total: int = EXPLORATION_CLUES_TARGET
	if GameManager != null:
		var summary: Dictionary = GameManager.get_total_collection_summary()
		lontar_found = mini(EXPLORATION_LONTAR_TARGET, int(summary.get("lontar_found", 0)))
		clues_found = int(summary.get("clues_found", 0))
		clues_total = maxi(EXPLORATION_CLUES_TARGET, int(summary.get("clues_total", EXPLORATION_CLUES_TARGET)))

	var npcs_found: int = mini(EXPLORATION_NPC_TARGET, interacted_npcs.size())
	var total_items_found: float = float(lontar_found + mini(clues_total, clues_found) + npcs_found)
	var total_items_max: float = float(EXPLORATION_LONTAR_TARGET + clues_total + EXPLORATION_NPC_TARGET)
	if total_items_max <= 0.0:
		return 0.0
	return snappedf(clampf((total_items_found / total_items_max) * 100.0, 0.0, 100.0), 0.1)


func get_final_score() -> float:
	var a_val: float = get_accuracy_score()
	var p_val: float = get_mastery_quiz_score()
	var e_val: float = get_exploration_score()
	return snappedf(clampf((a_val * 0.5) + (p_val * 0.3) + (e_val * 0.2), 0.0, 100.0), 0.1)


func get_score_category(s: float) -> Dictionary:
	if s >= 85.0:
		return {
			"title": "Sangat Baik (Pujangga Aksara)",
			"feedback": "Luar biasa! Kamu menguasai aksara Jawa dengan akurasi tinggi, kemandirian penuh, dan eksplorasi menyeluruh."
		}
	if s >= 70.0:
		return {
			"title": "Baik (Utusan Tangguh)",
			"feedback": "Hebat! Pemahaman aksara dan petualanganmu sudah kuat. Terus berlatih tanpa petunjuk untuk mencapai Pujangga Aksara."
		}
	if s >= 55.0:
		return {
			"title": "Cukup (Pengembara Pemula)",
			"feedback": "Cukup baik! Dengarkan kembali pelafalan aksara di Ensiklopedia Aksara (Tab) agar makin lancar membedakan bentuk dan bunyinya."
		}
	return {
		"title": "Perlu Latihan",
		"feedback": "Jangan menyerah! Pelajari 20 Aksara Jawa di Ensiklopedia Aksara (Tab) lalu ulangi tantangan dengan tenang."
	}


func get_score_breakdown() -> Dictionary:
	var a_val: float = get_accuracy_score()
	var p_val: float = get_mastery_quiz_score()
	var e_val: float = get_exploration_score()
	var s_val: float = snappedf(clampf((a_val * 0.5) + (p_val * 0.3) + (e_val * 0.2), 0.0, 100.0), 0.1)
	var cat: Dictionary = get_score_category(s_val)
	return {
		"A": a_val,
		"P": p_val,
		"E": e_val,
		"S": s_val,
		"title": str(cat["title"]),
		"category": str(cat["title"]),
		"feedback": str(cat["feedback"]),
		"mastered_count": get_mastered_count(),
		"quiz_percent": snappedf(quiz_percent, 0.1),
		"npc_count": interacted_npcs.size()
	}


# Backward-compatible helper used by SaveManager
func calculate_score_components(_exploration_ratio: float = -1.0) -> Dictionary:
	return get_score_breakdown()


func _emit_score_updated() -> void:
	var breakdown: Dictionary = get_score_breakdown()
	score_updated.emit(float(breakdown["S"]), breakdown)


func _save_progress_safe() -> void:
	if _is_loading_save:
		return
	if SaveManager != null and GameManager != null and GameManager.hp > 0:
		SaveManager.save_game()


func to_save_dict() -> Dictionary:
	var serialized_records: Dictionary = {}
	for aksara_name: String in AKSARA_ORDER:
		serialized_records[aksara_name] = (aksara_data[aksara_name] as Dictionary).duplicate(true)
	return {
		"records": serialized_records,
		"puzzle_scores": Array(puzzle_scores),
		"quiz_percent": quiz_percent,
		"quiz_completed": quiz_completed,
		"interacted_npcs": Array(interacted_npcs),
		"total_attempts": total_attempts,
		"total_correct_attempts": total_correct_attempts,
		"total_hints_used": total_hints_used
	}


func load_from_save_dict(data: Dictionary) -> bool:
	if data.is_empty():
		return false

	var records_raw: Variant = data.get("records", data)
	if not (records_raw is Dictionary):
		return false
	var records_dict: Dictionary = records_raw as Dictionary

	_is_loading_save = true
	var next_data: Dictionary = {}
	for aksara_name: String in AKSARA_ORDER:
		var rec: Dictionary = _create_default_record()
		if records_dict.has(aksara_name) and records_dict[aksara_name] is Dictionary:
			var incoming: Dictionary = records_dict[aksara_name] as Dictionary
			rec["correct_count"] = maxi(0, int(incoming.get("correct_count", 0)))
			rec["wrong_count"] = maxi(0, int(incoming.get("wrong_count", 0)))

			var raw_hint: Variant = incoming.get("hint_used", false)
			if raw_hint is bool:
				rec["hint_used"] = raw_hint
			else:
				rec["hint_used"] = int(raw_hint) > 0

			var raw_last: Variant = incoming.get("last_answer_result", false)
			if raw_last is bool:
				rec["last_answer_result"] = raw_last
			elif raw_last is String:
				rec["last_answer_result"] = (str(raw_last) == "correct" or str(raw_last) == "true")
			else:
				rec["last_answer_result"] = bool(raw_last)

			rec["correct_count_no_hint"] = maxi(0, int(incoming.get("correct_count_no_hint", 0)))
			var raw_status: String = str(incoming.get("mastery_status", STATUS_LOCKED))
			rec["mastery_status"] = raw_status if VALID_STATUSES.has(raw_status) else STATUS_LOCKED
		next_data[aksara_name] = rec

	aksara_data = next_data

	puzzle_scores.clear()
	var ps_raw: Variant = data.get("puzzle_scores", [])
	if ps_raw is Array:
		for item: Variant in (ps_raw as Array):
			puzzle_scores.append(clampf(float(item), 0.0, 100.0))

	quiz_percent = clampf(float(data.get("quiz_percent", 0.0)), 0.0, 100.0)
	quiz_completed = bool(data.get("quiz_completed", false))

	interacted_npcs.clear()
	var npcs_raw: Variant = data.get("interacted_npcs", [])
	if npcs_raw is Array:
		for item: Variant in (npcs_raw as Array):
			var s: String = str(item).strip_edges().to_lower()
			if not s.is_empty() and not interacted_npcs.has(s):
				interacted_npcs.append(s)

	total_attempts = maxi(0, int(data.get("total_attempts", 0)))
	total_correct_attempts = maxi(0, int(data.get("total_correct_attempts", 0)))
	total_hints_used = maxi(0, int(data.get("total_hints_used", 0)))
	_is_loading_save = false
	_emit_score_updated()
	return true
