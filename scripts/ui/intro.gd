extends Control
## Abertura (cena principal). Começa igual à tela de boot (application/boot_splash: o logo do jogo e,
## pequeno, o crédito do estúdio). Depois a arte da corrida entra por trás, o logo sobe para o céu
## dela e o slogan aparece; então escurece e vai para o menu. Toque, clique, tecla ou botão do controle pulam.
## As camadas splash_*.png têm 1920x1080 e encaixam na tela como a tela de boot (modo Keep).

const BG := Color("#070d19") # = boot_splash/bg_color
const ART := "res://assets/ui/keyart.jpg" # o piloto fica à direita; o céu da esquerda fica livre para o logo
# Onde o logo para, em relação ao centro da tela (base 1600x900): alto à esquerda, longe do capacete.
const LOGO_SCALE := 0.62
const LOGO_END := Vector2(-400, -274)

var _started := 0
var _done := false


func _ready() -> void:
	_started = Time.get_ticks_msec()
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	var art := _layer(ART, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	art.modulate.a = 0.0
	var grad := GradientTexture2D.new() # escurece o céu da arte para o logo se destacar
	grad.gradient = Gradient.new()
	grad.gradient.colors = PackedColorArray([Color(BG, 0.9), Color(BG, 0.0)])
	grad.gradient.offsets = PackedFloat32Array([0.0, 0.6])
	grad.fill_to = Vector2(0, 1)
	var shade := TextureRect.new()
	shade.texture = grad
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(PRESET_FULL_RECT)
	shade.modulate.a = 0.0
	add_child(shade)
	var credit := _layer("res://assets/ui/splash_credit.png")
	var logo := _layer("res://assets/ui/splash_logo.png")
	var tagline := UITheme.label("DOMINE O DRIFT. CONQUISTE CADA CURVA.", 26, UITheme.TEXT, false, 6)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.set_anchors_preset(PRESET_CENTER) # embaixo do logo, quando ele chega em LOGO_END
	tagline.offset_left = LOGO_END.x - 300
	tagline.offset_right = LOGO_END.x + 300
	tagline.offset_top = -205
	tagline.offset_bottom = -165
	tagline.modulate.a = 0.0
	add_child(tagline)

	var t := create_tween()
	t.tween_interval(0.15)
	t.tween_callback(Sfx.play.bind("boost", 1.0, -10.0))
	t.tween_property(art, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(shade, "modulate:a", 1.0, 0.9)
	t.parallel().tween_property(art, "scale", Vector2.ONE, 2.4).from(Vector2(1.1, 1.1)) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(credit, "modulate:a", 0.0, 0.4)
	t.parallel().tween_property(logo, "position", LOGO_END, 0.9).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	t.parallel().tween_property(logo, "scale", Vector2.ONE * LOGO_SCALE, 0.9).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	t.parallel().tween_property(tagline, "modulate:a", 1.0, 0.5).set_delay(0.8)
	t.tween_property(self, "modulate:a", 0.0, 0.3) # some no azul do fundo (default_clear_color) antes do menu
	t.tween_callback(_finish)


func _layer(path: String, stretch := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(path)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = stretch
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.set_anchors_preset(PRESET_FULL_RECT)
	r.resized.connect(func() -> void: r.pivot_offset = r.size / 2.0)
	add_child(r)
	return r


func _input(event: InputEvent) -> void:
	if Time.get_ticks_msec() - _started < 300 or not event.is_pressed():
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch \
			or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		_finish.call_deferred()


## Sem change_scene: ele tira a cena atual um quadro antes de pôr a nova, e a tela ficaria vazia
## enquanto o menu monta. Assim a intro continua na tela até o menu estar pronto.
func _finish() -> void:
	if _done:
		return
	_done = true
	var menu := (load(GameState.MENU_SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	queue_free()
