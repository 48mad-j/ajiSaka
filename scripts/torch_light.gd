extends PointLight2D

@export var base_energy: float = 1.1
@export var min_energy: float = 0.95
@export var max_energy: float = 1.25
@export var flicker_speed: float = 7.5
@export var start_lit: bool = true

var _time: float = 0.0
var _phase_offset: float = 0.0
var _is_lit: bool = true
var _ignite_tween: Tween = null

static var _shared_light_tex: GradientTexture2D = null


func _ready() -> void:
	_phase_offset = randf() * TAU
	color = Color(1.0, 0.7216, 0.3608, 1.0) # #FFB85C warm orange
	if texture == null:
		texture = _get_shared_radial_light_texture()
	shadow_enabled = false

	_is_lit = start_lit
	visible = start_lit
	enabled = start_lit
	energy = base_energy if start_lit else 0.0
	set_process(start_lit)


func _exit_tree() -> void:
	if _ignite_tween != null and _ignite_tween.is_valid():
		_ignite_tween.kill()


func _process(delta: float) -> void:
	if not _is_lit or not visible or not enabled:
		return
	if _ignite_tween != null and _ignite_tween.is_valid() and _ignite_tween.is_running():
		return

	_time += delta
	var wave: float = 0.65 * sin(_time * flicker_speed + _phase_offset) + 0.35 * sin(_time * (flicker_speed * 1.93) + _phase_offset * 1.7)
	var normalized: float = (wave + 1.0) * 0.5
	energy = lerpf(min_energy, max_energy, normalized)


func ignite(duration: float = 0.5) -> void:
	_is_lit = true
	visible = true
	enabled = true
	energy = 0.0
	set_process(true)
	if _ignite_tween != null and _ignite_tween.is_valid():
		_ignite_tween.kill()
	_ignite_tween = create_tween()
	_ignite_tween.tween_property(self, "energy", base_energy, maxf(0.05, duration)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func extinguish() -> void:
	_is_lit = false
	set_process(false)
	if _ignite_tween != null and _ignite_tween.is_valid():
		_ignite_tween.kill()
	energy = 0.0
	visible = false
	enabled = false


static func _get_shared_radial_light_texture() -> GradientTexture2D:
	if _shared_light_tex != null:
		return _shared_light_tex
	var grad: Gradient = Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(1.0, 0.98, 0.92, 1.0))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(1.0, 0.72, 0.36, 0.0))
	grad.add_point(0.45, Color(1.0, 0.86, 0.62, 0.48))

	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	_shared_light_tex = tex
	return _shared_light_tex
