class_name MineItem
extends Area3D

const ARM_TIME := 0.5
const LIFETIME := 45.0
const WARN_DISTANCE := 7.0 # kart inimigo mais perto que isso faz a luz piscar mais rápido
const RING_RADIUS := 1.3
const BODY_SCALE := 0.4 # diâmetro final ~0,45 m (o modelo base tem ~1,1 m)
const LIGHT_HEIGHT := 0.37 # altura da luz sobre o chão (topo da placa de pressão)

const COLOR_ARMING := Color(1.0, 0.75, 0.1)
const COLOR_ARMED := Color(1.0, 0.08, 0.03)

var owner_kart: Kart
var _age := 0.0
var _phase := 0.0
var _pivot: Node3D
var _light_mat: StandardMaterial3D
var _flare_mat: StandardMaterial3D
var _flare: MeshInstance3D
var _ring_mat: ShaderMaterial
var _omni: OmniLight3D


static func spawn(parent: Node, from: Kart) -> MineItem:
	var m := MineItem.new()
	m.owner_kart = from
	parent.add_child(m)
	m.global_position = ground_behind(from, 2.0)
	return m


## Ponto do chão `dist` metros atrás do kart.
static func ground_behind(from: Kart, dist: float) -> Vector3:
	var p := from.global_position - from.get_forward() * dist
	var space := from.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 6.0, Kart.LAYER_TRACK)
	var hit := space.intersect_ray(q)
	return (hit.position as Vector3) if hit else p


func _ready() -> void:
	collision_layer = Kart.LAYER_ITEMS
	collision_mask = Kart.LAYER_KART
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.9
	cs.shape = s
	cs.position.y = 0.4
	add_child(cs)

	# Tudo que anima fica sob um pivô: ele cai, quica e treme sem mexer na colisão.
	_pivot = Node3D.new()
	_pivot.scale = Vector3.ONE * BODY_SCALE
	add_child(_pivot)
	_build_body(_pivot)

	var dot := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 0.1
	dm.height = 0.2
	_light_mat = StandardMaterial3D.new()
	_light_mat.albedo_color = COLOR_ARMING
	_light_mat.emission_enabled = true
	_light_mat.emission = COLOR_ARMING
	_light_mat.emission_energy_multiplier = 4.0
	dm.material = _light_mat
	dot.mesh = dm
	dot.position.y = LIGHT_HEIGHT
	dot.scale = Vector3(1.0, 0.8, 1.0)
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(dot)

	# Clarão (sprite aditivo virado para a câmera) em volta da luz.
	_flare = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	_flare_mat = StandardMaterial3D.new()
	_flare_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flare_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_flare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flare_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flare_mat.albedo_texture = Kart._soft_dot_texture()
	_flare_mat.no_depth_test = false
	quad.material = _flare_mat
	_flare.mesh = quad
	_flare.position.y = LIGHT_HEIGHT
	_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(_flare)

	# Anel de pulso no chão (fora do pivô: não balança junto com a mina).
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(RING_RADIUS * 2.0, RING_RADIUS * 2.0)
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = load("res://scripts/fx/pulse_ring.gdshader")
	pm.material = _ring_mat
	ring.mesh = pm
	ring.position.y = 0.07
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	if not Settings.is_mobile():
		_omni = OmniLight3D.new()
		_omni.light_color = COLOR_ARMED
		_omni.omni_range = 4.5
		_omni.shadow_enabled = false
		_omni.position.y = 0.6
		add_child(_omni)
	body_entered.connect(_on_body_entered)
	_animate(0.0)


func _process(delta: float) -> void:
	_age += delta
	_animate(delta)
	if _age > LIFETIME:
		queue_free()


func _animate(delta: float) -> void:
	var armed := _age >= ARM_TIME
	var brightness := 1.0
	var color := COLOR_ARMING
	if armed:
		color = COLOR_ARMED
		# Quanto mais perto um kart (que não seja o dono recente), mais rápido o pisca-pisca.
		var near := _nearest_kart_distance()
		var alert := 1.0 - clampf(near / WARN_DISTANCE, 0.0, 1.0)
		_phase += delta * lerpf(3.2, 13.0, alert)
		brightness = 0.12 + 0.88 * pow(0.5 + 0.5 * sin(_phase * TAU - PI * 0.5), 2.0)
		# Alerta: a mina estremece levemente quando alguém chega perto.
		_pivot.rotation = Vector3(0.0, 0.0, sin(_age * 60.0) * 0.03 * alert)
		_set_ring(fmod(_phase, 1.0), brightness, alert)
	else:
		# Armando: luz amarela estável e a mina cai do kart com um quique.
		_pivot.position.y = _drop_height(_age / ARM_TIME)
		_ring_mat.set_shader_parameter("intensity", 0.0)
	_light_mat.albedo_color = color
	_light_mat.emission = color
	_light_mat.emission_energy_multiplier = 1.0 + 7.0 * brightness
	_flare_mat.albedo_color = Color(color.r, color.g, color.b, brightness * 0.85)
	_flare.scale = Vector3.ONE * (0.5 + 0.9 * brightness)
	if _omni:
		_omni.light_color = color
		_omni.light_energy = 0.15 + 2.2 * brightness


## Mina terrestre cartunesca: disco largo e baixo em degraus, anel de listras de alerta,
## placa de pressão no centro e parafusos. Diâmetro ~1,1 m (um pouco menor que a largura do kart).
func _build_body(parent: Node3D) -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.2, 0.23, 0.17)
	metal.metallic = 0.55
	metal.roughness = 0.5
	var plate := StandardMaterial3D.new()
	plate.albedo_color = Color(0.34, 0.37, 0.3)
	plate.metallic = 0.7
	plate.roughness = 0.35
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.07, 0.07, 0.08)
	dark.metallic = 0.4
	dark.roughness = 0.6
	var hazard := StandardMaterial3D.new()
	hazard.albedo_texture = _hazard_texture()
	hazard.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	hazard.roughness = 0.55
	# Base larga + degrau superior + placa de pressão.
	_add_cylinder(parent, 0.56, 0.5, 0.16, 0.08, metal)
	_add_cylinder(parent, 0.46, 0.4, 0.07, 0.195, metal)
	_add_cylinder(parent, 0.3, 0.27, 0.07, 0.265, plate)
	# Anel de listras de alerta em volta da base.
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.575
	rm.bottom_radius = 0.575
	rm.height = 0.09
	rm.radial_segments = 32
	rm.rings = 1
	rm.cap_top = false
	rm.cap_bottom = false
	rm.material = hazard
	ring.mesh = rm
	ring.position.y = 0.075
	parent.add_child(ring)
	# Anel escuro embaixo da placa (a "folga" onde ela afunda) e a espoleta no centro.
	_add_cylinder(parent, 0.33, 0.33, 0.015, 0.3, dark)
	_add_cylinder(parent, 0.13, 0.13, 0.06, 0.335, dark)
	# Parafusos no degrau superior.
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.26
		var bolt := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.035
		bm.height = 0.07
		bm.radial_segments = 8
		bm.rings = 4
		bm.material = dark
		bolt.mesh = bm
		bolt.position = Vector3(cos(a) * 0.38, 0.23, sin(a) * 0.38)
		parent.add_child(bolt)


func _add_cylinder(parent: Node3D, top_r: float, bottom_r: float, h: float, y: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = h
	cm.radial_segments = 32
	cm.rings = 1
	cm.material = mat
	mi.mesh = cm
	mi.position.y = y
	parent.add_child(mi)


static var _hazard_tex: ImageTexture
## 24 listras amarelas/pretas em volta do anel.
static func _hazard_texture() -> ImageTexture:
	if _hazard_tex:
		return _hazard_tex
	var img := Image.create(48, 2, false, Image.FORMAT_RGB8)
	for x in 48:
		var c := Color(1.0, 0.78, 0.05) if ((x >> 1) % 2) == 0 else Color(0.06, 0.06, 0.07)
		img.set_pixel(x, 0, c)
		img.set_pixel(x, 1, c)
	_hazard_tex = ImageTexture.create_from_image(img)
	return _hazard_tex


## Queda com um quique curto: 0 -> 1 do tempo de armar.
func _drop_height(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	if t < 0.6:
		var u := t / 0.6
		return lerpf(0.9, 0.0, u * u)
	var b := (t - 0.6) / 0.4
	return sin(b * PI) * 0.12


func _set_ring(progress: float, brightness: float, alert: float) -> void:
	_ring_mat.set_shader_parameter("progress", progress)
	_ring_mat.set_shader_parameter("intensity", (0.35 + 0.65 * alert) * (0.4 + 0.6 * brightness))


func _nearest_kart_distance() -> float:
	var best := INF
	for k: Kart in get_tree().get_nodes_in_group("karts"):
		best = minf(best, k.global_position.distance_to(global_position))
	return best


func _on_body_entered(body: Node3D) -> void:
	if _age < ARM_TIME and body == owner_kart:
		return
	# Multijogador: só a máquina dona do kart atingido decide o acerto e avisa as outras.
	if body is Kart and not (body as Kart).remote:
		(body as Kart).hit(owner_kart)
		if has_meta("net_id"):
			get_tree().call_group("race_manager", "item_spent", get_meta("net_id"), global_position)
		Effects.burst(get_parent(), global_position + Vector3.UP * 0.5, Color(1.0, 0.5, 0.1))
		queue_free()
