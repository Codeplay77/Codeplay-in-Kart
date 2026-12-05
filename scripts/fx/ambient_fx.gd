class_name AmbientFX
extends RefCounted
## Partículas de atmosfera por tema (neve, folhas, brasas, poeira, neblina...).
## Um único emissor preso à câmera, com partículas em coordenadas do mundo: custa pouco
## e dá profundidade/velocidade à cena.
##
## Campos de cada preset:
##   amount, lifetime, size: contagem, vida (s) e tamanho do quad (m)
##   dir/speed: direção e velocidade inicial [mín, máx]; gravity: aceleração (m/s²)
##   turb: força do ruído de turbulência; spin: rotação em graus/s
##   colors: cores (podem passar de 1.0 = brilho HDR); tex: dot | puff | leaf
##   add: mistura aditiva (faíscas) em vez de alpha; box: meia-extensão da área de emissão
##   fade: distância [mín, máx] para sumir perto da câmera (evita borrão na lente)

const PRESETS := {
	"valley": {
		"amount": 420, "lifetime": 8.0, "size": 0.07, "dir": Vector3(1, 0.1, 0.3), "speed": [0.2, 0.8],
		"gravity": Vector3(0, 0.03, 0), "turb": 0.5, "colors": [Color(1.7, 1.5, 1.0, 0.8)], "tex": "dot",
		"box": Vector3(24, 7, 24),
	},
	"desert": {
		"amount": 700, "lifetime": 4.0, "size": 0.06, "dir": Vector3(1, 0.05, 0.25), "speed": [5.0, 9.0],
		"gravity": Vector3(0, -0.2, 0), "turb": 1.2, "colors": [Color(0.95, 0.78, 0.5, 0.55)], "tex": "dot",
		"box": Vector3(26, 5, 26),
	},
	"autumn": {
		"amount": 130, "lifetime": 6.0, "size": 0.2, "dir": Vector3(0.6, -1, 0.3), "speed": [0.4, 1.0],
		"gravity": Vector3(0, -0.9, 0), "turb": 1.8, "spin": 120.0, "tex": "leaf",
		"colors": [Color(1.0, 0.5, 0.12, 1), Color(0.9, 0.22, 0.08, 1), Color(1.0, 0.8, 0.2, 1)],
		"box": Vector3(22, 8, 22),
	},
	"snow": {
		"amount": 1200, "lifetime": 4.5, "size": 0.1, "dir": Vector3(0.3, -1, 0.1), "speed": [0.5, 1.2],
		"gravity": Vector3(0, -1.6, 0), "turb": 1.0, "colors": [Color(1.15, 1.18, 1.25, 0.95)], "tex": "dot",
		"box": Vector3(22, 9, 22),
	},
	"canyon": {
		"amount": 520, "lifetime": 5.0, "size": 0.06, "dir": Vector3(1, 0.05, 0.2), "speed": [3.0, 6.0],
		"gravity": Vector3(0, -0.1, 0), "turb": 1.0, "colors": [Color(0.95, 0.6, 0.42, 0.5)], "tex": "dot",
		"box": Vector3(26, 5, 26),
	},
	"night": {
		"amount": 360, "lifetime": 8.0, "size": 0.06, "dir": Vector3(0, 1, 0), "speed": [0.2, 0.7],
		"gravity": Vector3(0, 0.1, 0), "turb": 0.8, "tex": "dot", "add": true,
		"colors": [Color(0.3, 1.8, 2.4, 0.9), Color(2.4, 0.4, 1.6, 0.9)],
		"box": Vector3(24, 7, 24),
	},
	"moor": {
		"amount": 26, "lifetime": 12.0, "size": 7.0, "dir": Vector3(1, 0, 0.3), "speed": [0.5, 1.2],
		"gravity": Vector3.ZERO, "turb": 0.2, "spin": 6.0, "colors": [Color(0.85, 0.88, 0.9, 0.16)], "tex": "puff",
		"box": Vector3(40, 1.5, 40), "fade": [3.0, 10.0],
	},
	"volcano": {
		"amount": 520, "lifetime": 5.0, "size": 0.075, "dir": Vector3(0.2, 1, 0.1), "speed": [0.8, 2.2],
		"gravity": Vector3(0, 0.9, 0), "turb": 1.4, "tex": "dot", "add": true,
		"colors": [Color(4.0, 1.4, 0.2, 1), Color(3.0, 0.7, 0.1, 1), Color(2.0, 0.35, 0.08, 1)],
		"box": Vector3(24, 8, 24),
	},
}

static var _envelope: GradientTexture1D


## Retorna null se o tema não tem atmosfera ou se a qualidade está baixa demais.
static func create(theme_id: String) -> GPUParticles3D:
	var density := Settings.ambient_density()
	if density <= 0.0 or not PRESETS.has(theme_id):
		return null
	var cfg: Dictionary = PRESETS[theme_id]
	var p := GPUParticles3D.new()
	p.name = "AmbientFX"
	p.amount = maxi(8, int(int(cfg.amount) * density))
	p.lifetime = float(cfg.lifetime)
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-150, -150, -150), Vector3(300, 300, 300))
	p.position = Vector3(0, 2.0, -15.0) # em relação à câmera: a área fica à frente da corrida

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = cfg.box
	pm.direction = (cfg.dir as Vector3).normalized()
	pm.spread = 25.0
	pm.initial_velocity_min = cfg.speed[0]
	pm.initial_velocity_max = cfg.speed[1]
	pm.gravity = cfg.gravity
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = float(cfg.turb)
	pm.turbulence_noise_scale = 4.0
	if cfg.has("spin"):
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.angular_velocity_min = -float(cfg.spin)
		pm.angular_velocity_max = float(cfg.spin)
	var hues := Gradient.new()
	var colors: Array = cfg.colors
	var offsets := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / colors.size()) # faixas iguais: cada partícula sorteia uma cor
		cols.append(colors[i])
	hues.offsets = offsets
	hues.colors = cols
	hues.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var hue_tex := GradientTexture1D.new()
	hue_tex.gradient = hues
	pm.color_initial_ramp = hue_tex
	pm.color_ramp = _alpha_envelope()
	p.process_material = pm

	var quad := QuadMesh.new()
	quad.size = Vector2(float(cfg.size), float(cfg.size))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if cfg.get("add", false):
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	match cfg.tex:
		"leaf":
			m.albedo_texture = FxTextures.leaf()
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"puff":
			m.albedo_texture = FxTextures.puff()
		_:
			m.albedo_texture = Kart._soft_dot_texture()
	if cfg.has("fade"):
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		m.distance_fade_min_distance = cfg.fade[0]
		m.distance_fade_max_distance = cfg.fade[1]
	quad.material = m
	p.draw_pass_1 = quad
	p.emitting = true
	return p


## Aparece e some suavemente (sem "pop" no ar).
static func _alpha_envelope() -> GradientTexture1D:
	if _envelope:
		return _envelope
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.15, Color(1, 1, 1, 1))
	g.add_point(0.8, Color(1, 1, 1, 1))
	_envelope = GradientTexture1D.new()
	_envelope.gradient = g
	return _envelope
