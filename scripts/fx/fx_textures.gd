class_name FxTextures
extends RefCounted
## Texturas de efeito geradas em código (nada de arquivo novo no projeto).

static var _puff: Texture2D
static var _leaf: Texture2D


## Nuvem macia e irregular (64x64), para poeira, fumaça e neblina.
static func puff() -> Texture2D:
	if _puff:
		return _puff
	const SIZE := 64
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.022
	noise.fractal_octaves = 2
	noise.seed = 7
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x + 0.5 - SIZE * 0.5, y + 0.5 - SIZE * 0.5).length() / (SIZE * 0.5)
			var falloff := 1.0 - smoothstep(0.2, 1.0, d)
			var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf(falloff * (0.55 + 0.45 * n), 0.0, 1.0)
			a *= a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	_puff = ImageTexture.create_from_image(img)
	return _puff


## Folha estilizada (elipse com nervura central), para as folhas caindo no outono.
static func leaf() -> Texture2D:
	if _leaf:
		return _leaf
	const SIZE := 32
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2((x + 0.5) / SIZE - 0.5, (y + 0.5) / SIZE - 0.5)
			var e := (p.x / 0.26) * (p.x / 0.26) + (p.y / 0.46) * (p.y / 0.46)
			var a := 1.0 - smoothstep(0.8, 1.0, e)
			var rib := 0.78 if absf(p.x) < 0.02 else 1.0
			img.set_pixel(x, y, Color(rib, rib, rib, a))
	img.generate_mipmaps()
	_leaf = ImageTexture.create_from_image(img)
	return _leaf
