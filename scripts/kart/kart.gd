class_name Kart
extends RigidBody3D
## A colisão é uma esfera (robusta contra paredes e outros karts). A rotação do corpo
## rígido é travada: a direção do kart é controlada por `yaw`, e a velocidade é
## recomposta a cada passo em componentes frente/lateral/normal ao chão, o que dá
## controle preciso de aderência, drift e turbo.

signal item_changed(kart: Kart, item: String)
signal item_used(kart: Kart, item: String)
signal drift_level_changed(kart: Kart, level: int)
signal boosted(kart: Kart)
signal got_hit(kart: Kart)
signal blocked(kart: Kart) # o escudo absorveu um acerto
signal slipped(kart: Kart)
signal wall_hit(kart: Kart, impact: float)

const RADIUS := 0.5
const LAYER_TRACK := 1
const LAYER_KART := 2
const LAYER_ITEMS := 4

const GRAVITY_AIR := 32.0
const GRAVITY_STICK := 26.0
const MAX_LAUNCH := 9.0
const SHIELD_TIME := 8.0
const SLIP_TIME := 0.7
const SLIP_RATE := 0.6 # rad/s: desvia ~25° se o jogador não corrigir
const DRIFT_MIN_SPEED := 9.0
const DRIFT_LEVELS := [0.85, 1.8, 2.9] # segundos de drift para cada nível
const DRIFT_COLORS := [Color(0.9, 0.9, 1.0), Color(0.25, 0.65, 3.0), Color(3.0, 1.2, 0.1), Color(2.0, 0.3, 3.0)]
const DRIFT_BOOST := [[0.0, 0.0], [0.65, 0.6], [1.15, 0.8], [1.8, 1.0]] # [duração, força]

var config: Dictionary = {}
var driver_name := "Piloto"
var stats: Dictionary = {}
var max_speed := 32.0
var accel := 22.0
var turn_rate := 2.2
var offroad_factor := 0.6
var speed_multiplier := 1.0
var class_speed := 1.0
var rev_throttle := 0.0
var last_hit_by: Kart # quem lançou o item que acertou este kart (para o "ACERTOU!" do HUD)
var dust_color := Color(0.5, 0.42, 0.3) # poeira do fora-de-pista; definida pelo tema da pista

var controller: Object
var remote := false # multijogador: simulado em outra máquina (congelado, recebe o estado pela rede)
var control_enabled := false
var in_throttle := 0.0
var in_brake := 0.0
var in_steer := 0.0
var in_drift := false
var in_item := false

var yaw := 0.0
var ground_normal := Vector3.UP
var grounded := false
var air_time := 0.0
var surface := "road"
var forward_speed := 0.0
var drift_dir := 0
var drift_charge := 0.0
var drift_level := 0
var boost_time := 0.0
var boost_power := 0.0
var spin_time := 0.0
var shield_time := 0.0
var slip_time := 0.0
var slip_dir := 0
var draft := 0.0 # segundos no vácuo de outro kart (RaceManager)
var item := ""
var visual: KartVisual

var race_index := 0
var lap := 0
var race_distance := 0.0
var track_offset := 0.0
var place := 1
var finished := false
var finish_time := 0.0
var lap_times: Array[float] = []
var last_safe_offset := 0.0

var _boost_kick := false
var _teleport: Variant = null
var _bump := Vector3.ZERO
var _wall_cooldown := 0.0
var _spin_visual := 0.0
var _hop_visual := 0.0
var _drift_visual := 0.0
var _lean := 0.0
var _visual_basis := Basis.IDENTITY
var _fx_sparks: Array[GPUParticles3D] = []
var _fx_boost: Array[GPUParticles3D] = []
var _fx_dust: Array[GPUParticles3D] = []
var _fx_flames: Array[Node3D] = []
var _fx_flame_light: OmniLight3D
var _flame := 0.0 # 0..1, acompanha o turbo com subida/descida suave
var _contact_shadow: Decal
var _shield: MeshInstance3D
var _shield_left := 0.0 # shield_time do quadro anterior
var _air_peak := 0.0
var _was_grounded_fx := true


func _init() -> void:
	mass = 150.0
	gravity_scale = 0.0
	can_sleep = false
	continuous_cd = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	axis_lock_angular_z = true
	collision_layer = LAYER_KART
	collision_mask = LAYER_TRACK # kart x kart é resolvido pela corrida (Kart.bump), com hitbox no formato do kart
	contact_monitor = true
	max_contacts_reported = 4
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	pm.bounce = 0.15
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	cs.shape = sphere
	add_child(cs)
	visual = KartVisual.new()
	visual.name = "Visual"
	add_child(visual)
	_shield = MeshInstance3D.new()
	_shield.mesh = _shield_sphere()
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield.visible = false
	add_child(_shield)


func setup(cfg: Dictionary, name_: String) -> void:
	config = cfg.duplicate()
	driver_name = name_
	stats = KartCatalog.compute_stats(cfg)
	max_speed = (27.0 + stats.speed * 1.3) * class_speed
	accel = (13.0 + stats.accel * 2.2) * lerpf(1.0, class_speed, 0.7)
	turn_rate = 1.75 + stats.handling * 0.09
	offroad_factor = 0.42 + stats.offroad * 0.045
	mass = 110.0 + stats.weight * 14.0
	visual.build(cfg)
	visual.merge_materials()
	_setup_fx()


func place_at(xform: Transform3D) -> void:
	global_transform = Transform3D(Basis.IDENTITY, xform.origin + xform.basis.y * (RADIUS + 0.05))
	var f := -xform.basis.z
	yaw = atan2(-f.x, -f.z)
	ground_normal = xform.basis.y
	_visual_basis = _heading_basis(ground_normal)
	visual.basis = _visual_basis
	visual.position = -ground_normal * RADIUS
	linear_velocity = Vector3.ZERO
	reset_physics_interpolation()


func respawn(xform: Transform3D) -> void:
	_teleport = xform
	drift_dir = 0
	drift_charge = 0.0
	drift_level = 0
	spin_time = 0.0
	slip_time = 0.0
	boost_time = 0.0


func set_item(i: String) -> void:
	item = i
	item_changed.emit(self, item)


func apply_boost(duration: float, power: float) -> void:
	if spin_time > 0.0:
		return
	boost_time = maxf(boost_time, duration)
	boost_power = maxf(boost_power, power)
	_boost_kick = true
	boosted.emit(self)


func hit(by: Kart = null) -> void:
	if spin_time > 0.0:
		return
	if shield_time > 0.0:
		shield_time = 0.0
		blocked.emit(self)
		return
	last_hit_by = by
	spin_time = 1.3
	_cancel_drift(false)
	boost_time = 0.0
	got_hit.emit(self)


## Passou numa mancha: o kart desvia sozinho para um lado sorteado e o volante perde força.
func slip() -> void:
	if spin_time > 0.0 or slip_time > 0.0 or shield_time > 0.0 or absf(forward_speed) < DRIFT_MIN_SPEED:
		return
	_cancel_drift(false)
	slip_time = SLIP_TIME
	slip_dir = 1 if randf() < 0.5 else -1
	slipped.emit(self)


func bump(dv: Vector3) -> void:
	if not remote:
		_bump += dv


func extent_towards(dir: Vector3) -> float:
	var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
	return lerpf(0.72, 1.05, absf(f.dot(dir)))


func is_boosting() -> bool:
	return boost_time > 0.0


func get_forward() -> Vector3:
	var flat := Vector3(-sin(yaw), 0.0, -cos(yaw))
	return (flat - ground_normal * flat.dot(ground_normal)).normalized()


func _physics_process(delta: float) -> void:
	if controller and controller.has_method("update"):
		controller.update(self, delta)
	rev_throttle = in_throttle # o som do motor acelera mesmo parado no grid
	if not control_enabled:
		in_throttle = 0.0
		in_brake = 0.0
		in_steer = 0.0
		in_drift = false
		in_item = false
	if in_item and item != "" and item != "rolling" and spin_time <= 0.0 and control_enabled:
		var used := item
		set_item("")
		item_used.emit(self, used)
	in_item = false
	shield_time = maxf(0.0, shield_time - delta)
	_update_shield(delta)
	_update_visual(delta)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if remote:
		return
	var dt := state.step
	if _teleport != null:
		var xf: Transform3D = _teleport
		_teleport = null
		state.transform = Transform3D(Basis.IDENTITY, xf.origin + xf.basis.y * (RADIUS + 0.3))
		state.linear_velocity = Vector3.ZERO
		var f := -xf.basis.z
		yaw = atan2(-f.x, -f.z)
		ground_normal = xf.basis.y
		reset_physics_interpolation.call_deferred()
		return

	var pos := state.transform.origin
	var v := state.linear_velocity

	_wall_cooldown = maxf(0.0, _wall_cooldown - dt)
	for c in state.get_contact_count():
		var obj := state.get_contact_collider_object(c)
		if obj and obj.get_meta("surface", "") == "wall":
			var impact := -v.dot(state.get_contact_local_normal(c))
			if impact > 5.0 and _wall_cooldown <= 0.0:
				_wall_cooldown = 0.4
				wall_hit.emit(self, impact)

	var probe_dir := -ground_normal if grounded else Vector3.DOWN
	var q := PhysicsRayQueryParameters3D.create(pos, pos + probe_dir * (RADIUS + 0.45), LAYER_TRACK, [get_rid()])
	var hit_info := state.get_space_state().intersect_ray(q)
	var was_grounded := grounded
	grounded = not hit_info.is_empty() and (hit_info.position as Vector3).distance_to(pos) < RADIUS + 0.2
	if grounded:
		var n: Vector3 = hit_info.normal
		ground_normal = ground_normal.slerp(n, 1.0 - exp(-18.0 * dt)).normalized()
		var col: Object = hit_info.collider
		surface = col.get_meta("surface", "road") if col else "road"
		air_time = 0.0
	else:
		air_time += dt
		if was_grounded:
			var up_v := v.dot(Vector3.UP)
			if up_v > MAX_LAUNCH:
				v -= Vector3.UP * (up_v - MAX_LAUNCH)
		ground_normal = ground_normal.slerp(Vector3.UP, 1.0 - exp(-3.0 * dt)).normalized()

	var n_up := ground_normal
	var fwd := get_forward()
	var right := fwd.cross(n_up).normalized()
	var spd := v.dot(fwd)
	var lat := v.dot(right)
	var vn := v.dot(n_up)

	var throttle := in_throttle
	var brake := in_brake
	var steer := in_steer
	if spin_time > 0.0:
		spin_time -= dt
		throttle = 0.0
		brake = 0.0
		steer = 0.0
	if slip_time > 0.0:
		slip_time -= dt
		steer *= 0.35
		yaw -= slip_dir * SLIP_RATE * dt

	if drift_dir == 0 and in_drift and grounded and spin_time <= 0.0 and slip_time <= 0.0 and spd > DRIFT_MIN_SPEED and absf(steer) > 0.3:
		drift_dir = 1 if steer > 0.0 else -1
		lat -= drift_dir * minf(spd * 0.12, 3.5)
		drift_charge = 0.0
		drift_level = 0
	if drift_dir != 0:
		if not in_drift or spd < DRIFT_MIN_SPEED * 0.6 or spin_time > 0.0:
			_cancel_drift(in_drift == false and spin_time <= 0.0)
		elif grounded:
			var tight := clampf(steer * drift_dir, -1.0, 1.0)
			drift_charge += dt * (1.0 + 0.6 * maxf(tight, 0.0))
			var lvl := 0
			for i in DRIFT_LEVELS.size():
				if drift_charge >= DRIFT_LEVELS[i]:
					lvl = i + 1
			if lvl != drift_level:
				drift_level = lvl
				drift_level_changed.emit(self, drift_level)

	if drift_dir != 0:
		# Drift: o volante ajusta o raio (aberto ~90 m, neutro ~35 m, fechado ~20 m a 32 m/s).
		var tight := clampf(steer * drift_dir, -1.0, 1.0)
		var factor := lerpf(0.42, 0.78, tight) if tight >= 0.0 else lerpf(0.42, 0.16, -tight)
		yaw -= drift_dir * turn_rate * factor * clampf(absf(spd) / 12.0, 0.4, 1.0) * dt
	elif grounded:
		var speed_factor := clampf(absf(spd) / 7.0, 0.0, 1.0)
		var hi_speed := lerpf(1.0, 0.62, clampf(absf(spd) / max_speed, 0.0, 1.0))
		yaw -= steer * turn_rate * speed_factor * hi_speed * signf(spd if absf(spd) > 0.1 else 1.0) * dt
	else:
		yaw -= steer * turn_rate * 0.45 * dt
	yaw = wrapf(yaw, -PI, PI)

	if boost_time > 0.0:
		boost_time -= dt
		if boost_time <= 0.0:
			boost_power = 0.0

	fwd = get_forward()
	right = fwd.cross(n_up).normalized()

	if grounded:
		var top := max_speed * speed_multiplier
		if surface == "grass" and boost_time <= 0.0:
			top *= offroad_factor
		if boost_time > 0.0:
			top *= 1.0 + 0.32 * boost_power
		if _boost_kick:
			spd = maxf(spd, max_speed * speed_multiplier * (1.0 + 0.18 * boost_power))
		if throttle > 0.05:
			if spd < top:
				var a := accel * (1.0 - 0.55 * clampf(spd / top, 0.0, 1.0)) * throttle
				if spd < 0.0:
					a += 30.0
				if boost_time > 0.0:
					a += 35.0
				spd = minf(spd + a * dt, top)
			else:
				spd = move_toward(spd, top, 10.0 * dt)
		elif brake > 0.05:
			if spd > 0.5:
				spd -= 38.0 * brake * dt
			else:
				spd = maxf(spd - 14.0 * brake * dt, -max_speed * 0.35)
		else:
			spd = move_toward(spd, 0.0, (5.0 if surface == "road" else 14.0) * dt)
			if spd > top:
				spd = move_toward(spd, top, 10.0 * dt)
		if spin_time > 0.0:
			spd = move_toward(spd, 0.0, 28.0 * dt)
		spd += Vector3.DOWN.dot(fwd) * 9.8 * 0.45 * dt
		var grip := 85.0 if drift_dir == 0 else 7.0
		if spin_time > 0.0:
			grip = 20.0
		lat = move_toward(lat, 0.0, grip * dt)
		if drift_dir != 0:
			lat = clampf(lat, -9.0, 9.0)
		vn -= GRAVITY_STICK * dt
		v = fwd * spd + right * lat + n_up * vn
	else:
		v += Vector3.DOWN * GRAVITY_AIR * dt
		if boost_time > 0.0:
			v += fwd * 12.0 * dt
	_boost_kick = false

	if not was_grounded and grounded and air_time == 0.0:
		_hop_visual = maxf(_hop_visual, 0.35)

	if _bump != Vector3.ZERO:
		v += _bump
		_bump = Vector3.ZERO
	forward_speed = v.dot(fwd)
	state.linear_velocity = v


func _cancel_drift(reward: bool) -> void:
	if reward and drift_level > 0:
		var b: Array = DRIFT_BOOST[drift_level]
		apply_boost(b[0], b[1])
	drift_dir = 0
	drift_charge = 0.0
	if drift_level != 0:
		drift_level = 0
		drift_level_changed.emit(self, 0)


func _heading_basis(up: Vector3) -> Basis:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var right := fwd.cross(up).normalized()
	return Basis(right, up, -fwd).orthonormalized()


func _update_visual(delta: float) -> void:
	var target := _heading_basis(ground_normal)
	_visual_basis = _visual_basis.slerp(target, 1.0 - exp(-14.0 * delta)).orthonormalized()
	var slide_dir := slip_dir if slip_time > 0.0 else drift_dir
	_drift_visual = lerpf(_drift_visual, slide_dir * 0.42, 1.0 - exp(-8.0 * delta))
	if spin_time > 0.0:
		_spin_visual += delta * TAU * 2.2
	else:
		_spin_visual = lerpf(_spin_visual, roundf(_spin_visual / TAU) * TAU, 1.0 - exp(-10.0 * delta))
	var lean_target := -in_steer * clampf(absf(forward_speed) / max_speed, 0.0, 1.0) * 0.07
	if drift_dir != 0:
		lean_target = -drift_dir * 0.1
	_lean = lerpf(_lean, lean_target, 1.0 - exp(-6.0 * delta))
	_hop_visual = maxf(0.0, _hop_visual - delta * 3.5)
	var hop_y := sin(_hop_visual * PI) * 0.22
	var extra := Basis(Vector3.UP, -_drift_visual + _spin_visual) * Basis(Vector3.BACK, _lean)
	visual.basis = _visual_basis * extra
	visual.position = -ground_normal * RADIUS + ground_normal * hop_y
	var steer_vis := in_steer
	if drift_dir != 0:
		steer_vis = clampf(drift_dir * 0.6 + in_steer * 0.4, -1.0, 1.0)
	visual.animate(delta, forward_speed, steer_vis)
	_update_fx(delta)


func _update_shield(delta: float) -> void:
	if _shield_left > 0.3 and shield_time <= 0.0: # não acabou: quebrou defendendo um golpe
		Effects.shock_ring(get_parent(), Transform3D(_visual_basis, global_position - ground_normal * RADIUS * 0.8), 3.5, Color(0.1, 0.45, 1.0))
	if _shield_left <= 0.0:
		_shield.scale = Vector3.ONE * 0.3
	_shield_left = shield_time
	_shield.visible = shield_time > 1.5 or fmod(shield_time, 0.3) > 0.15 # pisca antes de acabar
	_shield.scale = _shield.scale.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta)) # infla ao ligar


func _setup_fx() -> void:
	for p in _fx_sparks + _fx_boost + _fx_dust:
		p.queue_free()
	_fx_sparks.clear()
	_fx_boost.clear()
	_fx_dust.clear()
	for f in _fx_flames:
		f.queue_free()
	_fx_flames.clear()
	if _fx_flame_light:
		_fx_flame_light.queue_free()
		_fx_flame_light = null
	if _contact_shadow:
		_contact_shadow.queue_free()
	# Sombra de contato: escurece o chão logo abaixo do kart (no celular não há SSAO e o kart parecia flutuar).
	_contact_shadow = Decal.new()
	_contact_shadow.texture_albedo = _soft_dot_texture()
	_contact_shadow.modulate = Color(0, 0, 0, 0.6)
	_contact_shadow.size = Vector3(1.7, 0.6, 2.5)
	_contact_shadow.position.y = -0.1 # caixa de -0.4 a +0.2 m: pega o chão e a base dos pneus, não a carroceria
	_contact_shadow.upper_fade = 0.5
	_contact_shadow.lower_fade = 0.5
	visual.add_child(_contact_shadow)
	for s: Node3D in visual.rear_wheel_sockets:
		var sp := _make_particles(36, 0.22, 0.055, Vector3(0, 1.4, 1), 2.5, 5.5, -14.0)
		_streak(sp)
		s.add_child(sp)
		sp.position = Vector3(0, -0.24, 0.1)
		_fx_sparks.append(sp)
		var dust := Effects.make_puff(24 if Settings.is_mobile() else 60, 1.1, 1.0, dust_color, 1.0, 2.6, Vector3(0, 0.8, 1), 35.0)
		s.add_child(dust)
		dust.position = Vector3(0, -0.24, 0.15)
		_fx_dust.append(dust)
	for e: Node3D in visual.get_exhaust_points():
		var fl := _make_particles(48, 0.16, 0.2, Vector3(0, 0.05, 1), 4.0, 7.0, 0.0)
		fl.local_coords = true # línguas de fogo presas ao bocal, mesmo em alta velocidade
		var pm := fl.process_material as ParticleProcessMaterial
		pm.spread = 8.0
		var grad := Gradient.new()
		grad.set_color(0, Color(2.0, 1.15, 0.3, 0.8))
		grad.add_point(0.3, Color(1.7, 0.55, 0.06, 0.6))
		grad.set_color(2, Color(1.2, 0.2, 0.02, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = grad
		pm.color_ramp = gt
		var sc := Curve.new() # afina na ponta
		sc.add_point(Vector2(0, 1.0))
		sc.add_point(Vector2(1, 0.35))
		var sct := CurveTexture.new()
		sct.curve = sc
		pm.scale_curve = sct
		pm.scale_min = 0.8
		pm.scale_max = 1.3
		((fl.draw_pass_1 as QuadMesh).material as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		e.add_child(fl)
		_fx_boost.append(fl)
		var flame := _make_flame()
		e.add_child(flame)
		flame.basis = _socket_to_visual(e).basis.orthonormalized().inverse() # aponta pra trás do kart, seja qual for a rotação do soquete
		_fx_flames.append(flame)
	if not _fx_flames.is_empty() and not Settings.is_mobile():
		_fx_flame_light = OmniLight3D.new()
		_fx_flame_light.light_color = Color(1.0, 0.55, 0.2)
		_fx_flame_light.omni_range = 3.0
		_fx_flame_light.light_energy = 0.0
		_fx_flame_light.visible = false
		_fx_flames[0].get_parent().add_child(_fx_flame_light)
		_fx_flame_light.basis = _fx_flames[0].basis
		_fx_flame_light.position = _fx_flames[0].basis.z * 0.4


## Faíscas como riscos brilhantes alinhados à velocidade, em vez de bolinhas.
func _streak(p: GPUParticles3D) -> void:
	var pm := p.process_material as ParticleProcessMaterial
	pm.particle_flag_align_y = true
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1.0))
	sc.add_point(Vector2(1, 0.2))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var quad := p.draw_pass_1 as QuadMesh
	quad.size = Vector2(0.025, 0.28)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/fx/spark_streak.gdshader")
	m.set_shader_parameter("dot_tex", _soft_dot_texture())
	quad.material = m


static var _shield_mesh: SphereMesh
static func _shield_sphere() -> SphereMesh:
	if _shield_mesh == null:
		_shield_mesh = SphereMesh.new()
		_shield_mesh.radius = 1.45
		_shield_mesh.height = 2.5
		_shield_mesh.radial_segments = 32
		_shield_mesh.rings = 16
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/fx/shield.gdshader")
		_shield_mesh.material = m
	return _shield_mesh


static var _flame_mesh: CylinderMesh
func _make_flame() -> Node3D:
	if _flame_mesh == null:
		_flame_mesh = CylinderMesh.new()
		_flame_mesh.top_radius = 0.03
		_flame_mesh.bottom_radius = 0.1
		_flame_mesh.height = 1.0
		_flame_mesh.radial_segments = 12
		_flame_mesh.rings = 8
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/fx/exhaust_flame.gdshader")
		_flame_mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = _flame_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.x = PI / 2.0 # eixo Y do cilindro -> +Z (traseira); ponta fina pra trás
	mi.position.z = 0.5 # base no bocal
	var holder := Node3D.new() # escala comprimento/largura no eixo do kart
	holder.add_child(mi)
	holder.visible = false
	return holder


## Transformação do soquete relativa ao Visual (funciona antes de entrar na árvore).
func _socket_to_visual(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n and n != visual:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


func _make_particles(amount: int, lifetime: float, size: float, dir: Vector3, vmin: float, vmax: float, grav: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir.normalized()
	pm.spread = 30.0
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = Vector3(0, grav, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	pm.color = Color.WHITE
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _soft_dot_texture()
	quad.material = m
	p.draw_pass_1 = quad
	return p


static var _dot_tex: Texture2D
static func _soft_dot_texture() -> Texture2D:
	if _dot_tex:
		return _dot_tex
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 32
	gt.height = 32
	_dot_tex = gt
	return _dot_tex


func _update_fx(delta: float) -> void:
	var sparks_on := drift_dir != 0 and grounded and drift_level > 0
	for sp in _fx_sparks:
		sp.emitting = sparks_on
		if sparks_on:
			(sp.process_material as ParticleProcessMaterial).color = DRIFT_COLORS[drift_level]
	var boost_on := boost_time > 0.0
	for fl in _fx_boost:
		fl.emitting = boost_on
	# Chama: acende rápido, apaga um pouco mais devagar; mais longa com turbo mais forte.
	_flame = move_toward(_flame, (0.75 + 0.25 * boost_power) if boost_on else 0.0, delta * (10.0 if boost_on else 4.0))
	var pulse := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.031 + get_instance_id())
	for f in _fx_flames:
		f.visible = _flame > 0.01
		if f.visible:
			var w := 0.5 + 0.5 * _flame
			f.scale = Vector3(w, w, maxf(_flame * 1.15 * pulse, 0.01))
	if _fx_flame_light:
		_fx_flame_light.visible = _flame > 0.01
		_fx_flame_light.light_energy = 2.2 * _flame * pulse
	var speed_t := clampf(absf(forward_speed) / maxf(max_speed, 1.0), 0.0, 1.0)
	var dust_on := grounded and surface == "grass" and absf(forward_speed) > 5.0
	# No asfalto só há fumaça de pneu: drift, rodada ou arrancada com turbo.
	var smoke_on := grounded and surface == "road" and (drift_dir != 0 or spin_time > 0.0 or (boost_time > 0.0 and speed_t > 0.5))
	var puff_color := dust_color
	var puff_ratio := 0.35 + 0.65 * speed_t
	if smoke_on:
		puff_color = dust_color.lerp(Color(0.8, 0.8, 0.84), 0.45)
		puff_color.a = 0.55
		puff_ratio = 0.5 if drift_dir == 0 else 0.4 + 0.2 * drift_level
	for d in _fx_dust:
		d.emitting = dust_on or smoke_on
		d.amount_ratio = puff_ratio
		(d.process_material as ParticleProcessMaterial).color = puff_color
	# Pouso depois de um salto: nuvem de poeira em volta do kart.
	if not grounded:
		_air_peak = maxf(_air_peak, air_time)
	elif not _was_grounded_fx:
		if _air_peak > 0.25 and get_parent():
			var strength := clampf(_air_peak, 0.3, 1.4)
			Effects.dust_puff(get_parent(), global_position - ground_normal * RADIUS, dust_color.lerp(Color(0.8, 0.8, 0.8), 0.25), 12, strength)
		_air_peak = 0.0
	_was_grounded_fx = grounded
