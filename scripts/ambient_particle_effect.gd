extends GPUParticles2D

@export_enum("Firefly", "Leaf", "Smoke") var effect_kind: String = "Firefly"

static var _texture_cache: Dictionary = {}
static var _firefly_material: CanvasItemMaterial = null


func _ready() -> void:
	if texture == null:
		texture = _get_or_create_texture(effect_kind)
	if effect_kind == "Firefly" and material == null:
		if _firefly_material == null:
			_firefly_material = CanvasItemMaterial.new()
			_firefly_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = _firefly_material
	emitting = true


static func _get_or_create_texture(kind: String) -> ImageTexture:
	if _texture_cache.has(kind):
		return _texture_cache[kind] as ImageTexture

	var tex: ImageTexture
	match kind:
		"Firefly":
			tex = _make_firefly_texture()
		"Leaf":
			tex = _make_leaf_texture()
		"Smoke":
			tex = _make_smoke_texture()
		_:
			tex = _make_firefly_texture()

	_texture_cache[kind] = tex
	return tex


static func _make_firefly_texture() -> ImageTexture:
	var img: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var center: float = 3.5
	for y: int in range(8):
		for x: int in range(8):
			var dist: float = Vector2(float(x) - center, float(y) - center).length()
			if dist <= 1.6:
				img.set_pixel(x, y, Color(1.0, 1.0, 0.88, 1.0))
			elif dist <= 3.0:
				img.set_pixel(x, y, Color(1.0, 0.88, 0.4, 0.72))
			elif dist <= 3.9:
				img.set_pixel(x, y, Color(1.0, 0.82, 0.28, 0.25))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(img)


static func _make_leaf_texture() -> ImageTexture:
	var img: Image = Image.create(8, 6, false, Image.FORMAT_RGBA8)
	var mask: Array[String] = [
		"..XXXX..",
		".XXXXXX.",
		"XXXXXXXX",
		"XXXXXXXX",
		".XXXXXX.",
		"..XXXX.."
	]
	for y: int in range(6):
		var row: String = mask[y]
		for x: int in range(8):
			if row[x] == "X":
				var shade: float = 1.0 if y < 3 else 0.82
				img.set_pixel(x, y, Color(shade, shade, shade, 1.0))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(img)


static func _make_smoke_texture() -> ImageTexture:
	var img: Image = Image.create(10, 10, false, Image.FORMAT_RGBA8)
	var center: float = 4.5
	for y: int in range(10):
		for x: int in range(10):
			var dist: float = Vector2(float(x) - center, float(y) - center).length()
			if dist <= 4.4:
				var alpha: float = clampf(1.0 - (dist / 4.6), 0.0, 1.0)
				img.set_pixel(x, y, Color(0.96, 0.96, 0.98, alpha * 0.85))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(img)
