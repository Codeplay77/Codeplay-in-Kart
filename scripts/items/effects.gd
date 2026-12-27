class_name Effects
extends RefCounted

static var _puff_material: StandardMaterial3D
static var _puff_scale: CurveTexture
static var _puff_alpha: GradientTexture1D


## `impact`: explosão de verdade (clarão de luz + fumaça). Falso = só faíscas (ex.: pegar item).
static func burst(parent: Node, pos: Vector3, color: Color, amount := 48, impact := true) -> void:
	if parent == null:
		return
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 10.0
	pm.gravity = Vector3(0, -12, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var grad := Gradient.new()
	grad.set_color(0, Color(color.r * 4.0, color.g * 4.0, color.b * 4.0, 1.0))
	grad.set_color(1, Color(color.r, color.g, color.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = Kart._soft_dot_texture()
	quad.material = m
	p.draw_pass_1 = quad
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	if not impact:
		return
	_flash(parent, pos, color)
	# Nuvem de fumaça/poeira escura junto da explosão.
	dust_puff(parent, pos - Vector3.UP * 0.3, Color(0.22, 0.2, 0.2), 10, 1.6)


## Onda que se expande pelo chão até `radius`, com uma cortina de energia na frente (item Onda de
## choque e, em azul e pequena, o escudo quebrando).
static func shock_ring(parent: Node, xf: Transform3D, radius: float, color := Color(0.55, 0.12, 1.0)) -> void:
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.global_transform = xf
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius, radius) * 2.0
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 40
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var mats: Array[ShaderMaterial] = []
	var parts: Array[MeshInstance3D] = []
	for mesh: PrimitiveMesh in [pm, cm]:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://scripts/fx/shock_wave.gdshader")
		mat.set_shader_parameter("wall", mesh == cm)
		mat.set_shader_parameter("color", color)
		mesh.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		mats.append(mat)
		parts.append(mi)
	var step := func(v: float) -> void:
		for mat in mats:
			mat.set_shader_parameter("progress", v)
		var r := maxf(v * radius, 0.1)
		var h := 1.5 * (1.0 - v * 0.6)
		parts[1].scale = Vector3(r, h, r)
		parts[1].position.y = h * 0.5
	step.call(0.0)
	var tw := pivot.create_tween()
	tw.tween_method(step, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(pivot.queue_free)
	_flash(parent, xf.origin + xf.basis.y, color)


## Clarão curto de luz (a explosão ilumina a pista em volta).
static func _flash(parent: Node, pos: Vector3, color: Color) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 6.0
	light.omni_range = 9.0
	light.shadow_enabled = false
	parent.add_child(light)
	light.global_position = pos
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.3)
	tw.tween_callback(light.queue_free)


## Emissor de nuvens (poeira/fumaça) com textura irregular, crescimento e fade.
## `dir` é local ao emissor. Quem chama define a cor depois, em `process_material.color`.
static func make_puff(amount: int, lifetime: float, size: float, color: Color, vmin: float, vmax: float,
		dir := Vector3.UP, spread := 40.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir.normalized()
	pm.spread = spread
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = Vector3(0, 0.5, 0)
	pm.damping_min = 1.2
	pm.damping_max = 2.4
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -40.0
	pm.angular_velocity_max = 40.0
	pm.scale_min = 0.8
	pm.scale_max = 1.3
	pm.scale_curve = _puff_scale_curve()
	pm.color = color
	pm.color_ramp = _puff_alpha_ramp()
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = _puff_mat()
	p.draw_pass_1 = quad
	return p


## Explosão única de poeira (pouso, impacto).
static func dust_puff(parent: Node, pos: Vector3, color: Color, amount := 14, strength := 1.0) -> void:
	if parent == null:
		return
	if Settings.is_mobile():
		amount = maxi(4, amount / 2)
	var p := make_puff(amount, 1.1, 0.9, color, 1.5 * strength, 4.0 * strength, Vector3.UP, 80.0)
	p.one_shot = true
	p.explosiveness = 0.95
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


static func _puff_mat() -> StandardMaterial3D:
	if _puff_material:
		return _puff_material
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = FxTextures.puff()
	if not Settings.is_mobile():
		m.proximity_fade_enabled = true # "partícula suave": não corta seco ao cruzar o chão
		m.proximity_fade_distance = 0.4
	_puff_material = m
	return m


static func _puff_scale_curve() -> CurveTexture:
	if _puff_scale:
		return _puff_scale
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.35))
	c.add_point(Vector2(1.0, 1.8))
	_puff_scale = CurveTexture.new()
	_puff_scale.curve = c
	return _puff_scale


static func _puff_alpha_ramp() -> GradientTexture1D:
	if _puff_alpha:
		return _puff_alpha
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.set_color(1, Color(1, 1, 1, 0.0))
	g.add_point(0.1, Color(1, 1, 1, 0.75))
	_puff_alpha = GradientTexture1D.new()
	_puff_alpha.gradient = g
	return _puff_alpha
