extends Control

@onready var sky_rect: ColorRect = $SkyRect
@onready var sun_halo: TextureRect = $SunAnchor/SunHalo
@onready var sun_disc: TextureRect = $SunAnchor/SunDisc
@onready var clouds_far_rect: TextureRect = $CloudsFarRect
@onready var clouds_near_rect: TextureRect = $CloudsNearRect
@onready var far_mountains: TextureRect = $MountainAnchor/FarMountains
@onready var main_mountains: TextureRect = $MountainAnchor/MainMountains
@onready var sea_rect: ColorRect = $SeaRect
@onready var left_shore: TextureRect = $LeftIslandAnchor/LeftShore
@onready var palm_main_pivot: Control = $LeftIslandAnchor/PalmMainPivot
@onready var palm_main_sprite: TextureRect = $LeftIslandAnchor/PalmMainPivot/PalmMainSprite
@onready var palm_small_pivot: Control = $LeftIslandAnchor/PalmSmallPivot
@onready var palm_small_sprite: TextureRect = $LeftIslandAnchor/PalmSmallPivot/PalmSmallSprite
@onready var right_shore: TextureRect = $RightIslandAnchor/RightShore
@onready var candi_silhouette: TextureRect = $RightIslandAnchor/CandiSilhouette
@onready var candi_door_aura: TextureRect = $RightIslandAnchor/CandiDoorAura
@onready var candi_door_core: TextureRect = $RightIslandAnchor/CandiDoorCore
@onready var candi_sparks: GPUParticles2D = $RightIslandAnchor/CandiSparks
@onready var firefly_particles: GPUParticles2D = $FireflyCenterAnchor/FireflyParticles
@onready var edge_contrast_top: TextureRect = $EdgeContrastTop
@onready var edge_contrast_bottom: TextureRect = $EdgeContrastBottom

var _anim_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_pixel_art_textures()
	_configure_particles()
	resized.connect(_sync_shader_aspects)
	call_deferred("_sync_shader_aspects")


func _process(delta: float) -> void:
	_anim_time += delta

	# Gentle setting-sun halo breathing
	if sun_halo != null:
		var halo_pulse: float = 1.0 + 0.045 * sin(_anim_time * 1.35)
		sun_halo.scale = Vector2(halo_pulse, halo_pulse)
		sun_halo.modulate.a = 0.72 + 0.14 * sin(_anim_time * 1.1)

	# Coconut palm trees swaying smoothly in the twilight breeze
	if palm_main_pivot != null:
		palm_main_pivot.rotation = 0.015 + sin(_anim_time * 1.15) * 0.038 + sin(_anim_time * 2.35) * 0.008
	if palm_small_pivot != null:
		palm_small_pivot.rotation = -0.02 + sin(_anim_time * 1.42 + 1.25) * 0.046

	# Candi doorway sacred torchlight flicker
	var torch_flicker: float = 0.5 + 0.32 * sin(_anim_time * 3.4) + 0.18 * sin(_anim_time * 7.9 + 0.7)
	if candi_door_aura != null:
		var aura_scale: float = 0.94 + torch_flicker * 0.16
		candi_door_aura.scale = Vector2(aura_scale, aura_scale)
		candi_door_aura.modulate = Color(1.0, 0.76 + torch_flicker * 0.14, 0.34, 0.52 + torch_flicker * 0.34)
	if candi_door_core != null:
		candi_door_core.modulate = Color(1.0, 0.88 + torch_flicker * 0.12, 0.68 + torch_flicker * 0.24, 0.92 + torch_flicker * 0.08)


func _sync_shader_aspects() -> void:
	if sky_rect != null and sky_rect.material is ShaderMaterial:
		var sky_size: Vector2 = sky_rect.size
		if sky_size.y > 1.0:
			var sky_mat: ShaderMaterial = sky_rect.material as ShaderMaterial
			sky_mat.set_shader_parameter("aspect_ratio", sky_size.x / sky_size.y)

	if sea_rect != null and sea_rect.material is ShaderMaterial:
		var sea_size: Vector2 = sea_rect.size
		if sea_size.y > 1.0:
			var sea_mat: ShaderMaterial = sea_rect.material as ShaderMaterial
			sea_mat.set_shader_parameter("aspect_ratio", sea_size.x / sea_size.y)

	var vp_w: float = maxf(size.x, 1280.0)
	if clouds_far_rect != null and clouds_far_rect.material is ShaderMaterial:
		(clouds_far_rect.material as ShaderMaterial).set_shader_parameter("repeat_x", clampf(vp_w / 920.0, 1.1, 2.4))
	if clouds_near_rect != null and clouds_near_rect.material is ShaderMaterial:
		(clouds_near_rect.material as ShaderMaterial).set_shader_parameter("repeat_x", clampf(vp_w / 780.0, 1.2, 2.6))


func _build_pixel_art_textures() -> void:
	sun_halo.texture = _make_radial_glow_texture(96, Color(1.0, 0.82, 0.38, 0.88), Color(1.0, 0.56, 0.2, 0.0))
	sun_disc.texture = _make_pixel_sun_texture()
	clouds_far_rect.texture = _make_pixel_clouds_texture(256, 56, 17)
	clouds_near_rect.texture = _make_pixel_clouds_texture(256, 56, 43)
	far_mountains.texture = _make_far_mountains_texture()
	main_mountains.texture = _make_main_mountains_texture()
	left_shore.texture = _make_left_shore_texture()
	palm_main_sprite.texture = _make_palm_tree_texture(72, 84, true)
	palm_small_sprite.texture = _make_palm_tree_texture(56, 66, false)
	right_shore.texture = _make_right_shore_texture()
	candi_silhouette.texture = _make_candi_texture()
	candi_door_aura.texture = _make_radial_glow_texture(64, Color(1.0, 0.85, 0.42, 0.95), Color(1.0, 0.45, 0.1, 0.0))
	candi_door_core.texture = _make_candi_door_core_texture()
	edge_contrast_top.texture = _make_vertical_gradient(Color(0.08, 0.05, 0.14, 0.44), Color(0.08, 0.05, 0.14, 0.0))
	edge_contrast_bottom.texture = _make_vertical_gradient(Color(0.05, 0.04, 0.1, 0.0), Color(0.05, 0.04, 0.1, 0.5))


func _configure_particles() -> void:
	var firefly_tex: ImageTexture = _make_pixel_spark_texture(8, Color(1.0, 0.96, 0.7, 1.0), Color(1.0, 0.72, 0.24, 0.35))

	if firefly_particles != null:
		firefly_particles.texture = firefly_tex
		var f_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
		f_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		f_mat.emission_box_extents = Vector3(840.0, 320.0, 1.0)
		f_mat.direction = Vector3(0.0, -1.0, 0.0)
		f_mat.spread = 32.0
		f_mat.initial_velocity_min = 12.0
		f_mat.initial_velocity_max = 32.0
		f_mat.gravity = Vector3(0.0, -4.0, 0.0)
		f_mat.scale_min = 0.6
		f_mat.scale_max = 1.4
		var color_ramp: Gradient = Gradient.new()
		color_ramp.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
		color_ramp.colors = PackedColorArray([
			Color(1.0, 0.94, 0.56, 0.0),
			Color(1.0, 0.94, 0.62, 0.92),
			Color(1.0, 0.78, 0.36, 0.72),
			Color(1.0, 0.66, 0.24, 0.0)
		])
		var ramp_tex: GradientTexture1D = GradientTexture1D.new()
		ramp_tex.gradient = color_ramp
		f_mat.color_ramp = ramp_tex
		firefly_particles.process_material = f_mat
		firefly_particles.amount = 36
		firefly_particles.lifetime = 5.4
		firefly_particles.preprocess = 2.6
		firefly_particles.emitting = true

	if candi_sparks != null:
		candi_sparks.texture = firefly_tex
		var s_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
		s_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		s_mat.emission_box_extents = Vector3(14.0, 10.0, 1.0)
		s_mat.direction = Vector3(0.0, -1.0, 0.0)
		s_mat.spread = 22.0
		s_mat.initial_velocity_min = 18.0
		s_mat.initial_velocity_max = 42.0
		s_mat.gravity = Vector3(0.0, -8.0, 0.0)
		s_mat.scale_min = 0.45
		s_mat.scale_max = 0.95
		var s_ramp: Gradient = Gradient.new()
		s_ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		s_ramp.colors = PackedColorArray([
			Color(1.0, 0.96, 0.74, 0.95),
			Color(1.0, 0.7, 0.26, 0.8),
			Color(1.0, 0.48, 0.14, 0.0)
		])
		var s_ramp_tex: GradientTexture1D = GradientTexture1D.new()
		s_ramp_tex.gradient = s_ramp
		s_mat.color_ramp = s_ramp_tex
		candi_sparks.process_material = s_mat
		candi_sparks.amount = 10
		candi_sparks.lifetime = 2.2
		candi_sparks.preprocess = 1.0
		candi_sparks.emitting = true


# --- Procedural Crisp Pixel-Art Generators ---

func _make_vertical_gradient(top_col: Color, bottom_col: Color) -> GradientTexture2D:
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([top_col, bottom_col])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 4
	tex.height = 64
	return tex


func _make_radial_glow_texture(tex_size: int, inner_col: Color, outer_col: Color) -> GradientTexture2D:
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var mid_col: Color = inner_col.lerp(outer_col, 0.55)
	grad.colors = PackedColorArray([inner_col, mid_col, outer_col])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = tex_size
	tex.height = tex_size
	return tex


func _make_pixel_spark_texture(tex_size: int, core_col: Color, halo_col: Color) -> ImageTexture:
	var img: Image = Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c: float = float(tex_size) * 0.5 - 0.5
	for y: int in range(tex_size):
		for x: int in range(tex_size):
			var dist: float = Vector2(float(x) - c, float(y) - c).length()
			if dist <= 1.55:
				img.set_pixel(x, y, core_col)
			elif dist <= 2.9:
				img.set_pixel(x, y, halo_col)
	return ImageTexture.create_from_image(img)


func _make_pixel_sun_texture() -> ImageTexture:
	var s: int = 56
	var img: Image = Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var center: Vector2 = Vector2(27.5, 31.0)
	var col_outer: Color = Color(1.0, 0.78, 0.36, 0.88)
	var col_mid: Color = Color(1.0, 0.89, 0.56, 0.98)
	var col_core: Color = Color(1.0, 0.96, 0.78, 1.0)
	for y: int in range(s):
		for x: int in range(s):
			var d: float = Vector2(float(x), float(y)).distance_to(center)
			if d <= 15.5:
				img.set_pixel(x, y, col_core)
			elif d <= 20.5:
				img.set_pixel(x, y, col_mid)
			elif d <= 24.5:
				img.set_pixel(x, y, col_outer)
	return ImageTexture.create_from_image(img)


func _make_pixel_clouds_texture(w: int, h: int, seed_offset: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# Seamless thin horizontal sunset pixel cloud bands
	var cloud_specs: Array[Dictionary] = [
		{"cx": (24 + seed_offset * 3) % w, "cy": 14, "rx": 30, "ry": 5},
		{"cx": (44 + seed_offset * 3) % w, "cy": 12, "rx": 18, "ry": 6},
		{"cx": (108 + seed_offset * 5) % w, "cy": 28, "rx": 36, "ry": 5},
		{"cx": (132 + seed_offset * 5) % w, "cy": 26, "rx": 20, "ry": 6},
		{"cx": (196 + seed_offset * 7) % w, "cy": 18, "rx": 28, "ry": 5},
		{"cx": (222 + seed_offset * 7) % w, "cy": 38, "rx": 34, "ry": 4},
		{"cx": (72 + seed_offset * 2) % w, "cy": 42, "rx": 24, "ry": 4}
	]

	for spec: Dictionary in cloud_specs:
		var cx: int = int(spec["cx"])
		var cy: int = int(spec["cy"])
		var rx: int = int(spec["rx"])
		var ry: int = int(spec["ry"])
		for dy: int in range(-ry, ry + 1):
			var py: int = cy + dy
			if py < 0 or py >= h:
				continue
			for dx: int in range(-rx, rx + 1):
				var nx: float = float(dx) / float(rx)
				var ny: float = float(dy) / float(ry)
				var dist_sq: float = nx * nx + ny * ny
				if dist_sq <= 1.0:
					var px: int = posmod(cx + dx, w)
					# Flat wispy pixel cloud underside, brighter golden rim along bottom
					var col: Color = Color(1.0, 0.92, 0.84, 0.78)
					if dy >= ry - 1:
						col = Color(1.0, 0.78, 0.56, 0.92)
					elif dy <= -ry + 1:
						col = Color(0.84, 0.64, 0.76, 0.62)
					img.set_pixel(px, py, col)

	return ImageTexture.create_from_image(img)


func _make_far_mountains_texture() -> ImageTexture:
	var w: int = 600
	var h: int = 48
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var col_body: Color = Color(0.24, 0.14, 0.30, 0.88)
	var col_rim: Color = Color(0.46, 0.24, 0.36, 0.92)

	for x: int in range(w):
		var nx: float = (float(x) - float(w) * 0.5) / 140.0
		# Soft distant ridges flanking the main peaks across ultra-wide screens
		var ridge_a: float = maxf(0.0, 26.0 - absf(nx + 1.45) * 19.0)
		var ridge_b: float = maxf(0.0, 22.0 - absf(nx - 1.55) * 16.0)
		var ridge_c: float = maxf(0.0, 17.0 - absf(nx + 0.55) * 20.0)
		var ridge_d: float = maxf(0.0, 15.0 - absf(nx - 0.72) * 20.0)
		var ridge_far_l: float = maxf(0.0, 18.0 - absf(nx + 2.3) * 15.0)
		var ridge_far_r: float = maxf(0.0, 19.0 - absf(nx - 2.35) * 15.0)
		var crest: int = int(round(maxf(maxf(ridge_a, ridge_b), maxf(maxf(ridge_c, ridge_d), maxf(ridge_far_l, ridge_far_r)))))
		crest = clampi(crest, 2, h - 2)
		var top_y: int = h - crest
		for y: int in range(top_y, h):
			img.set_pixel(x, y, col_rim if y == top_y else col_body)

	return ImageTexture.create_from_image(img)


func _make_main_mountains_texture() -> ImageTexture:
	var w: int = 600
	var h: int = 54
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var col_body: Color = Color(0.18, 0.11, 0.23, 1.0)
	var col_shadow: Color = Color(0.14, 0.09, 0.19, 1.0)
	var col_sun_rim: Color = Color(0.68, 0.34, 0.28, 1.0)

	var mid_x: float = float(w) * 0.5
	for x: int in range(w):
		var dx: float = float(x) - mid_x
		# Twin iconic Majethi volcanic peaks framing the setting sun at center (dx = 0)
		var left_peak: float = maxf(0.0, 48.0 - absf(dx + 68.0) * 0.62)
		var right_peak: float = maxf(0.0, 40.0 - absf(dx - 78.0) * 0.54)
		var west_hill: float = maxf(0.0, 22.0 - absf(dx + 185.0) * 0.28)
		var east_hill: float = maxf(0.0, 20.0 - absf(dx - 196.0) * 0.26)
		var outer_w: float = maxf(0.0, 14.0 - absf(dx + 268.0) * 0.22)
		var outer_e: float = maxf(0.0, 15.0 - absf(dx - 270.0) * 0.22)
		var height_f: float = maxf(maxf(left_peak, right_peak), maxf(maxf(west_hill, east_hill), maxf(outer_w, outer_e)))
		var crest: int = clampi(int(round(height_f)), 0, h - 2)
		if crest <= 0:
			continue
		var top_y: int = h - crest
		var sun_facing: bool = (dx > -68.0 and dx < 0.0) or (dx > 0.0 and dx < 78.0)
		for y: int in range(top_y, h):
			if y == top_y and sun_facing and crest > 8:
				img.set_pixel(x, y, col_sun_rim)
			elif y > top_y + 16:
				img.set_pixel(x, y, col_shadow)
			else:
				img.set_pixel(x, y, col_body)

	return ImageTexture.create_from_image(img)


func _make_left_shore_texture() -> ImageTexture:
	var w: int = 116
	var h: int = 46
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var col_dark: Color = Color(0.085, 0.055, 0.105, 1.0)
	var col_rim: Color = Color(0.24, 0.14, 0.22, 1.0)
	for x: int in range(w):
		var t: float = float(x) / float(w - 1)
		if t > 0.96:
			continue
		var top_f: float = 8.0 + pow(t, 1.45) * 33.0 + sin(t * 7.5) * 1.4
		var top_y: int = clampi(int(round(top_f)), 2, h - 1)
		for y: int in range(top_y, h):
			img.set_pixel(x, y, col_rim if y == top_y else col_dark)
	return ImageTexture.create_from_image(img)


func _make_right_shore_texture() -> ImageTexture:
	var w: int = 120
	var h: int = 46
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var col_dark: Color = Color(0.085, 0.055, 0.105, 1.0)
	var col_rim: Color = Color(0.26, 0.15, 0.22, 1.0)
	for x: int in range(w):
		var t: float = float(x) / float(w - 1)
		if t < 0.03:
			continue
		# Gentle hill crest around t = 0.55 for the Candi foundation
		var hill: float = 11.0 + absf(t - 0.56) * 26.0
		if t < 0.18:
			hill += (0.18 - t) * 75.0
		var top_y: int = clampi(int(round(hill)), 4, h - 1)
		for y: int in range(top_y, h):
			img.set_pixel(x, y, col_rim if y == top_y else col_dark)
	return ImageTexture.create_from_image(img)


func _make_palm_tree_texture(w: int, h: int, lean_right: bool) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var col_sil: Color = Color(0.075, 0.048, 0.095, 1.0)
	var col_rim: Color = Color(0.28, 0.16, 0.21, 1.0)

	var base_x: float = float(w) * 0.44
	var base_y: float = float(h) - 2.0
	var crown_x: float = base_x + (11.0 if lean_right else 6.0)
	var crown_y: float = float(h) * 0.28

	# Curved coconut palm trunk
	var steps: int = 52
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var curve: float = sin(t * PI) * (5.5 if lean_right else 3.5)
		var px: float = lerpf(base_x, crown_x, t) + curve
		var py: float = lerpf(base_y, crown_y, t)
		var half_thick: float = lerpf(2.3, 1.05, t)
		for ox: int in range(-3, 4):
			if absf(float(ox)) <= half_thick:
				var ix: int = clampi(int(round(px)) + ox, 0, w - 1)
				var iy: int = clampi(int(round(py)), 0, h - 1)
				img.set_pixel(ix, iy, col_rim if ox > 0 and ox >= int(half_thick) else col_sil)

	# 7 curved drooping coconut fronds radiating from crown
	var frond_defs: Array[Dictionary] = [
		{"dx": -23.0, "dy": -5.0, "droop": 12.0},
		{"dx": -19.0, "dy": -14.0, "droop": 9.0},
		{"dx": -8.0, "dy": -19.0, "droop": 7.0},
		{"dx": 7.0, "dy": -19.0, "droop": 7.0},
		{"dx": 19.0, "dy": -14.0, "droop": 10.0},
		{"dx": 25.0, "dy": -5.0, "droop": 13.0},
		{"dx": 16.0, "dy": 4.0, "droop": 11.0},
		{"dx": -15.0, "dy": 5.0, "droop": 10.0}
	]

	for fd: Dictionary in frond_defs:
		var fdx: float = float(fd["dx"]) * (float(w) / 72.0)
		var fdy: float = float(fd["dy"]) * (float(h) / 84.0)
		var droop: float = float(fd["droop"]) * (float(h) / 84.0)
		for s_idx: int in range(28):
			var ft: float = float(s_idx) / 27.0
			var fx: float = crown_x + fdx * ft
			var fy: float = crown_y + fdy * ft + ft * ft * droop
			var leaf_len: int = int(round(lerpf(1.0, 4.8, sin(ft * PI))))
			var ix: int = clampi(int(round(fx)), 0, w - 1)
			var iy: int = clampi(int(round(fy)), 0, h - 1)
			img.set_pixel(ix, iy, col_sil)
			if iy - 1 >= 0 and ft < 0.7:
				img.set_pixel(ix, iy - 1, col_rim if fdx > 0.0 else col_sil)
			for ly: int in range(1, leaf_len + 1):
				var sy: int = clampi(iy + ly, 0, h - 1)
				img.set_pixel(ix, sy, col_sil)
				if ix + 1 < w and ly <= 2:
					img.set_pixel(ix + 1, sy, col_sil)

	# Small coconut cluster right under crown
	for cx_off: int in range(-2, 3):
		for cy_off: int in range(1, 5):
			var ix: int = clampi(int(round(crown_x)) + cx_off, 0, w - 1)
			var iy: int = clampi(int(round(crown_y)) + cy_off, 0, h - 1)
			img.set_pixel(ix, iy, col_sil)

	return ImageTexture.create_from_image(img)


func _make_candi_texture() -> ImageTexture:
	var w: int = 70
	var h: int = 75
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var col_sil: Color = Color(0.088, 0.056, 0.115, 1.0)
	var col_step: Color = Color(0.125, 0.078, 0.155, 1.0)
	var col_rim: Color = Color(0.56, 0.28, 0.22, 1.0)

	# Stepped Javanese Candi tiers: [x0, x1, y0, y1]
	var tiers: Array[Array] = [
		[4, 65, 65, 74],   # Wide stone plinth
		[9, 60, 56, 65],   # Main body base
		[13, 56, 42, 56],  # Main chamber walls
		[10, 59, 39, 42],  # Cornice overhang 1
		[16, 53, 30, 39],  # Roof tier 1
		[14, 55, 28, 30],  # Cornice overhang 2
		[21, 48, 21, 28],  # Roof tier 2
		[19, 50, 19, 21],  # Cornice overhang 3
		[26, 43, 13, 19],  # Roof tier 3
		[29, 40, 8, 13],   # Upper stupa drum
		[32, 37, 4, 8],    # Spire neck
		[34, 35, 1, 4]     # Finial tip
	]

	for tier: Array in tiers:
		var x0: int = int(tier[0])
		var x1: int = int(tier[1])
		var y0: int = int(tier[2])
		var y1: int = int(tier[3])
		for y: int in range(y0, y1 + 1):
			for x: int in range(x0, x1 + 1):
				if x >= 0 and x < w and y >= 0 and y < h:
					if x == x0:
						img.set_pixel(x, y, col_rim) # sun-facing western rim highlight
					elif y == y0:
						img.set_pixel(x, y, col_step)
					else:
						img.set_pixel(x, y, col_sil)

	# Decorative corner ratna pinnacles on tiers
	var ratnas: Array[Vector2i] = [
		Vector2i(13, 37), Vector2i(56, 37),
		Vector2i(17, 26), Vector2i(52, 26),
		Vector2i(22, 17), Vector2i(47, 17)
	]
	for rp: Vector2i in ratnas:
		for dy: int in range(-2, 2):
			for dx: int in range(-1, 2):
				var px: int = clampi(rp.x + dx, 0, w - 1)
				var py: int = clampi(rp.y + dy, 0, h - 1)
				if abs(dx) + abs(dy) <= 2:
					img.set_pixel(px, py, col_rim if dx == -1 else col_sil)

	# Carved doorway frame cutout (filled by glowing CandiDoorCore)
	for y: int in range(47, 63):
		for x: int in range(30, 40):
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))

	return ImageTexture.create_from_image(img)


func _make_candi_door_core_texture() -> ImageTexture:
	var w: int = 10
	var h: int = 16
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		for x: int in range(w):
			var nx: float = absf((float(x) + 0.5) / float(w) - 0.5) * 2.0
			var ny: float = (float(y) + 0.5) / float(h)
			if nx < 0.45 and ny > 0.25 and ny < 0.92:
				img.set_pixel(x, y, Color(1.0, 0.96, 0.72, 1.0))
			elif nx < 0.78 and ny > 0.12:
				img.set_pixel(x, y, Color(1.0, 0.74, 0.26, 1.0))
			else:
				img.set_pixel(x, y, Color(0.92, 0.46, 0.14, 1.0))
	return ImageTexture.create_from_image(img)
