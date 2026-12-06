class_name OrbProjectile
extends Area3D

const SPEED := 52.0
const LIFETIME := 5.0

var owner_kart: Kart
var direction := Vector3.FORWARD
var _age := 0.0
var _vy := 0.0
var _core: MeshInstance3D
var _light: OmniLight3D


static func spawn(parent: Node, from: Kart) -> OrbProjectile:
	var o := OrbProjectile.new()
	o.owner_kart = from
	o.direction = from.get_forward()
	parent.add_child(o)
	o.global_position = from.global_position + o.direction * 2.0 + Vector3.UP * 0.3
	return o


func _ready() -> void:
	collision_layer = Kart.LAYER_ITEMS
	collision_mask = Kart.LAYER_KART
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.7
	cs.shape = s
	add_child(cs)
	# Núcleo de plasma + halo aditivo + rastro de faíscas + luz que oscila.
	_core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.38
	sm.height = 0.76
	sm.radial_segments = 24
	sm.rings = 12
	var core_mat := ShaderMaterial.new()
	core_mat.shader = load("res://scripts/fx/plasma.gdshader")
	sm.material = core_mat
	_core.mesh = sm
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	var halo := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.62
	hm.height = 1.24
	hm.radial_segments = 20
	hm.rings = 10
	var halo_mat := ShaderMaterial.new()
	halo_mat.shader = load("res://scripts/fx/glow_shell.gdshader")
	hm.material = halo_mat
	halo.mesh = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)
	add_child(_make_trail())
	_light = OmniLight3D.new()
	_light.light_color = Color(0.3, 1.0, 0.9)
	_light.light_energy = 2.5
	_light.omni_range = 6.0
	add_child(_light)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_core.rotate_y(delta * 5.0)
	_core.rotate_x(delta * 3.0)
	_light.light_energy = 2.5 + sin(_age * 31.0) * 0.5 + sin(_age * 17.0) * 0.4


## Faíscas de plasma que ficam para trás no mundo, desenhando o rastro da orbe.
func _make_trail() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 14 if Settings.is_mobile() else 30
	p.lifetime = 0.35
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.1))
	var sc := CurveTexture.new()
	sc.curve = shrink
	pm.scale_curve = sc
	var grad := Gradient.new()
	grad.set_color(0, Color(1.5, 4.0, 4.0, 1.0))
	grad.set_color(1, Color(0.0, 0.5, 3.0, 0.0))
	grad.add_point(0.4, Color(0.2, 2.5, 2.2, 0.9))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.32)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = Kart._soft_dot_texture()
	quad.material = m
	p.draw_pass_1 = quad
	p.emitting = true
	return p


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME:
		queue_free()
		return
	var space := get_world_3d().direct_space_state
	var best: Kart = null
	var best_d := 35.0
	for k: Kart in get_tree().get_nodes_in_group("karts"):
		if k == owner_kart and _age < 1.0:
			continue
		var to := k.global_position - global_position
		var d := to.length()
		if d < best_d and direction.dot(to.normalized()) > 0.5:
			best_d = d
			best = k
	if best:
		var want := (best.global_position - global_position)
		want.y = 0.0
		direction = direction.slerp(want.normalized(), 1.0 - exp(-4.0 * delta)).normalized()
	var step := direction * SPEED * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step * 1.5, Kart.LAYER_TRACK)
	var hit := space.intersect_ray(q)
	if hit and (hit.normal as Vector3).y < 0.5:
		var n: Vector3 = hit.normal
		n.y = 0.0
		direction = direction.bounce(n.normalized()).normalized()
		direction.y = 0.0
	global_position += direction * SPEED * delta
	var gq := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 3.0, global_position + Vector3.DOWN * 6.0, Kart.LAYER_TRACK)
	var g := space.intersect_ray(gq)
	if g:
		var target_y: float = (g.position as Vector3).y + 0.55
		global_position.y = lerpf(global_position.y, target_y, 1.0 - exp(-20.0 * delta))
	else:
		_vy -= 30.0 * delta
		global_position.y += _vy * delta


func _on_body_entered(body: Node3D) -> void:
	# Multijogador: só a máquina dona do kart atingido decide o acerto e avisa as outras.
	if body is Kart and (body != owner_kart or _age > 1.0) and not (body as Kart).remote:
		(body as Kart).hit(owner_kart)
		if has_meta("net_id"):
			get_tree().call_group("race_manager", "item_spent", get_meta("net_id"), global_position)
		Effects.burst(get_parent(), global_position, Color(0.3, 1.0, 0.9))
		queue_free()
