class_name ShaderWarmup
extends SubViewport
## Compila os shaders dos efeitos antes de precisar deles (no começo da corrida), para não
## engasgar na primeira explosão, turbo ou drift. Desenha tudo uma vez num mundo 3D separado e
## invisível: nada aparece na tela e nada colide com a corrida.

const LIFETIME := 1.2

var _kart: Kart


static func run(parent: Node, kart: Kart) -> ShaderWarmup:
	var w := ShaderWarmup.new()
	w._kart = kart
	parent.add_child(w)
	return w


func _ready() -> void:
	size = Vector2i(160, 90)
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	msaa_3d = get_tree().root.msaa_3d
	var cam := Camera3D.new()
	add_child(cam)
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(0, 0, -5)
	# Itens: orbe e mina montam seus materiais no _ready; parados, só são desenhados.
	var orb := OrbProjectile.new()
	orb.owner_kart = _kart
	orb.direction = Vector3.FORWARD
	orb.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(orb)
	var mine := MineItem.new()
	mine.owner_kart = _kart
	mine.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(mine)
	mine.position = Vector3(1.5, 0, 0)
	for kind in Puddle.KINDS:
		var puddle := Puddle.create(kind)
		puddle.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(puddle)
		puddle.position = Vector3(-1.5, -0.5, 0)
	var shield := MeshInstance3D.new()
	shield.mesh = Kart._shield_sphere()
	root.add_child(shield)
	Effects.shock_ring(root, root.global_transform.translated(Vector3.DOWN * 0.5), 3.0)
	Effects.burst(root, root.global_position, Color(0.3, 1.0, 0.9))
	Effects.dust_puff(root, root.global_position, Color(0.6, 0.6, 0.6))
	# Efeitos do kart que só aparecem no drift/turbo: cópias ligadas.
	for p: GPUParticles3D in _kart._fx_sparks + _kart._fx_boost + _kart._fx_dust:
		var c := p.duplicate() as GPUParticles3D
		root.add_child(c)
		c.emitting = true
	for f: Node3D in _kart._fx_flames:
		var c := f.duplicate() as Node3D
		root.add_child(c)
		c.visible = true
		c.scale = Vector3.ONE
	get_tree().create_timer(LIFETIME).timeout.connect(queue_free)
