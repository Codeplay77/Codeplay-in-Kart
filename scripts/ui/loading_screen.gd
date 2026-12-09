class_name LoadingScreen
extends CanvasLayer
## Tela de carregamento da corrida. Cobre a montagem da pista (que trava a tela por alguns
## segundos no celular) e o aquecimento dos shaders (ShaderWarmup), para o jogo não parecer
## travado. Fica na raiz da árvore, então continua na tela durante a troca de cena.
## Quem abre é GameState.goto_scene; quem fecha é a corrida (RaceManager), quando a contagem pode começar.

static var _current: LoadingScreen

var _root: Control
var _spinner: Control
var _angle := 0.0


## Mostra a tela da pista `track_id`. Devolve false se ela já estava aberta.
static func open(tree: SceneTree, track_id: String) -> bool:
	if is_instance_valid(_current):
		return false
	_current = LoadingScreen.new()
	_current._build(track_id)
	tree.root.add_child.call_deferred(_current) # a raiz pode estar ocupada montando a cena
	return true


static func close() -> void:
	if not is_instance_valid(_current):
		return
	var s := _current
	_current = null
	var t := s.create_tween()
	t.tween_property(s._root, "modulate:a", 0.0, 0.3)
	t.tween_callback(s.queue_free)


func _build(track_id: String) -> void:
	layer = 50 # acima do HUD; abaixo do contador de FPS
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var bg := ColorRect.new() # também segura os cliques que iriam para a tela de baixo
	bg.color = Color("#070d19")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 14)
	_root.add_child(box)
	for l: Label in [UITheme.label("PRÓXIMA PISTA", 18, UITheme.CYAN),
			UITheme.label(TrackCatalog.get_def(track_id).name, 60, UITheme.TEXT, true)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	var preview := TrackPreview.new()
	preview.custom_minimum_size = Vector2(760, 280)
	box.add_child(preview)
	preview.set_track(track_id)

	var status := HBoxContainer.new()
	status.alignment = BoxContainer.ALIGNMENT_CENTER
	status.add_theme_constant_override("separation", 12)
	box.add_child(status)
	_spinner = Control.new()
	_spinner.custom_minimum_size = Vector2(28, 28)
	_spinner.draw.connect(func() -> void:
		_spinner.draw_arc(_spinner.size / 2.0, 11.0, _angle, _angle + TAU * 0.7, 24, UITheme.ACCENT, 4.0, true))
	status.add_child(_spinner)
	status.add_child(UITheme.label("Preparando a pista…", 20, UITheme.MUTED))


func _process(delta: float) -> void:
	_angle = fmod(_angle + delta * 6.0, TAU)
	_spinner.queue_redraw()
