class_name FxTextures
extends RefCounted
## Texturas de efeito geradas em código (nada de arquivo novo no projeto).

static var _puff: Texture2D
static var _leaf: Texture2D
static var _puddles := {}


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


## Mapa das manchas da pista para o puddle.gdshader (128x128): relevo da borda em RG, distância
## até a borda em B e o desenho interno em A. `icy`: contorno em lascas e rachaduras; senão, poça
## com respingos soltos e redemoinhos.
static func puddle(icy: bool) -> Texture2D:
	if _puddles.has(icy):
		return _puddles[icy]
	const SIZE := 128
	var outline := FastNoiseLite.new()
	outline.seed = 3
	outline.frequency = 1.1
	outline.fractal_type = FastNoiseLite.FRACTAL_NONE # com as oitavas padrão a borda sai serrilhada
	var inner := FastNoiseLite.new()
	inner.seed = 11
	inner.frequency = 0.04 if icy else 0.02
	inner.fractal_type = FastNoiseLite.FRACTAL_NONE
	if icy:
		inner.noise_type = FastNoiseLite.TYPE_CELLULAR
		inner.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	else:
		inner.domain_warp_enabled = true
		inner.domain_warp_amplitude = 45.0
		inner.domain_warp_frequency = 0.012
		inner.domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_NONE
	var edge := PackedFloat32Array() # 0 na borda (e fora), cresce para dentro
	edge.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x + 0.5, y + 0.5) / (SIZE * 0.5) - Vector2.ONE
			var dir := p.normalized()
			var e := 0.0
			if icy:
				var corner := absf(fposmod(p.angle() / TAU * 7.0, 1.0) - 0.5) # pontas das lascas
				e = 0.7 + 0.22 * corner + 0.3 * outline.get_noise_2d(dir.x, dir.y) - p.length()
			else:
				e = 0.74 + 0.36 * outline.get_noise_2d(dir.x, dir.y) - p.length()
				for drop: Vector3 in [Vector3(0.78, 0.5, 0.11), Vector3(-0.62, 0.72, 0.08), Vector3(-0.8, -0.5, 0.12), Vector3(0.45, -0.85, 0.07)]:
					e = maxf(e, drop.z - p.distance_to(Vector2(drop.x, drop.y)))
			edge[y * SIZE + x] = clampf(e, 0.0, 1.0)
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var h := func(dx: int, dy: int) -> float: # altura: sobe na borda e fica plana no meio
				return smoothstep(0.0, 0.2, edge[clampi(y + dy, 0, SIZE - 1) * SIZE + clampi(x + dx, 0, SIZE - 1)])
			var slope := Vector2(h.call(-1, 0) - h.call(1, 0), h.call(0, 1) - h.call(0, -1)) * 2.5
			var n := inner.get_noise_2d(x, y)
			var detail := 1.0 - smoothstep(0.0, 0.14, n + 1.0) if icy else n * 0.5 + 0.5
			img.set_pixel(x, y, Color(slope.x * 0.5 + 0.5, slope.y * 0.5 + 0.5, edge[y * SIZE + x], detail))
	img.generate_mipmaps()
	_puddles[icy] = ImageTexture.create_from_image(img)
	return _puddles[icy]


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
