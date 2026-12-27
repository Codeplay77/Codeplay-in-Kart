class_name Puddle
extends Area3D
## Mancha no chão (óleo, água ou gelo, conforme o tema da pista) que faz o kart derrapar para um
## lado aleatório. A pista espalha algumas antes da largada (Track.add_puddles) e o item "slick" solta uma.

const SIZE := 3.4
const ITEM_LIFETIME := 30.0
const KINDS: Array[String] = ["oil", "water", "ice"] # na ordem do puddle.gdshader
const SPLASH := {"oil": Color(0.05, 0.03, 0.08), "water": Color(0.35, 0.7, 0.9), "ice": Color(0.7, 0.9, 1.0)}

static var _meshes := {} # uma malha e um material por tipo, para todas as manchas

var _kind := ""


static func create(kind: String) -> Puddle:
	var p := Puddle.new()
	p._kind = kind
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(kind)
	mi.position.y = 0.03
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 150.0
	p.add_child(mi)
	return p


## Item "slick": solta a mancha atrás do kart.
static func spawn(parent: Node, from: Kart, kind: String) -> Puddle:
	var p := create(kind)
	parent.add_child(p)
	p.global_transform = Transform3D(from._heading_basis(from.ground_normal), MineItem.ground_behind(from, 3.0))
	var mi := p.get_child(0) as Node3D # esparrama no chão em vez de surgir pronta
	mi.scale = Vector3.ONE * 0.15
	mi.create_tween().tween_property(mi, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	p.get_tree().create_timer(ITEM_LIFETIME, false).timeout.connect(p.queue_free)
	return p


func _ready() -> void:
	collision_layer = Kart.LAYER_ITEMS
	collision_mask = Kart.LAYER_KART
	monitorable = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(SIZE * 0.65, 1.2, SIZE * 0.65)
	cs.shape = bs
	cs.position.y = 0.6
	add_child(cs)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is Kart and absf((body as Kart).forward_speed) > Kart.DRIFT_MIN_SPEED:
		Effects.dust_puff(get_parent(), body.global_position - Vector3.UP * 0.3, SPLASH[_kind], 12, 1.3)
	# Multijogador: a derrapagem é da máquina dona do kart; as outras a veem pelo estado.
	if body is Kart and not (body as Kart).remote:
		(body as Kart).slip()


static func _mesh(kind: String) -> PlaneMesh:
	if not _meshes.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/fx/puddle.gdshader")
		m.set_shader_parameter("shape", FxTextures.puddle(kind == "ice"))
		m.set_shader_parameter("kind", KINDS.find(kind))
		var pm := PlaneMesh.new()
		pm.size = Vector2(SIZE, SIZE)
		pm.material = m
		_meshes[kind] = pm
	return _meshes[kind]
