extends Control
## Toca os capítulos de GameState.story_queue (Story.CHAPTERS) e depois vai para GameState.story_next.
## Cada quadro tem um movimento lento de câmera e as falas aparecem letra por letra. A cena avança
## sozinha ou com clique, toque, Enter ou A. Esc, B ou o botão Pular encerram tudo.

const TYPE_CPS := 45.0 # letras por segundo
const READ_CPS := 14.0 # tempo de leitura antes de avançar sozinho
const FADE := 0.8
const HOLD := 4.0 # tempo na tela de um quadro sem fala
## Movimento de câmera de quem não define "zoom" e "focus": aproxima, afasta e passeia para os lados, em rodízio.
const MOVES := [
	{"zoom": [1.0, 1.08], "focus": [Vector2(0.5, 0.5), Vector2(0.5, 0.45)]},
	{"zoom": [1.08, 1.0], "focus": [Vector2(0.5, 0.45), Vector2(0.5, 0.5)]},
	{"zoom": [1.07, 1.07], "focus": [Vector2(0.2, 0.5), Vector2(0.8, 0.5)]},
	{"zoom": [1.07, 1.07], "focus": [Vector2(0.8, 0.5), Vector2(0.2, 0.5)]},
]

var cinematic := true # MenuNav: esconde a barra de dicas dos menus
var _queue: Array = []
var _shots: Array = []
var _shot := -1
var _lines: Array = []
var _line := -1
var _wait := -1.0 # segundos até avançar sozinho (< 0 = parado)
var _busy := false # cartão de título na tela
var _done := false
var _imgs: Array[TextureRect] = []
var _bars: Array[ColorRect] = []
var _moves := 0 # quadros já mostrados, para o rodízio de MOVES
var _motion: Array[Tween] = [null, null]
var _front := 0
var _typing: Tween
var _box: PanelContainer
var _who: Label
var _text: Label
var _card: Control
var _card_title: Label
var _card_sub: Label
var _fade: ColorRect


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = UITheme.get_theme()
	_add(_rect(Color.BLACK))
	for i in 2:
		var r := TextureRect.new()
		r.set_anchors_preset(PRESET_FULL_RECT)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.modulate.a = 0.0
		_add(r)
		_imgs.append(r)
	for i in 2: # faixas de cinema (altura em _layout)
		var bar := _rect(Color.BLACK)
		bar.anchor_bottom = 0.0 if i == 0 else 1.0
		bar.anchor_top = bar.anchor_bottom
		_add(bar)
		_bars.append(bar)

	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", UITheme.box(Color(0.02, 0.03, 0.06, 0.84), 14, 1, Color(1, 1, 1, 0.12), 26))
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = -560.0
	_box.offset_right = 560.0
	_box.offset_top = -262.0
	_box.offset_bottom = -72.0
	_box.grow_vertical = GROW_DIRECTION_BEGIN # texto longo cresce para cima
	_box.visible = false
	_add(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_box.add_child(v)
	_who = UITheme.label("", 26, UITheme.ACCENT, true)
	v.add_child(_who)
	_text = UITheme.label("", 30, UITheme.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_text)

	_card = _rect(Color.BLACK)
	_card.visible = false
	_add(_card)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_card.add_child(center)
	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(cv)
	_card_title = UITheme.label("", 76, UITheme.ACCENT_2, true)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_card_title)
	_card_sub = UITheme.label("", 30, UITheme.MUTED)
	_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_card_sub)

	var hint := UITheme.label(_hint_text(), 18, UITheme.MUTED, false, 4)
	hint.set_anchors_preset(PRESET_BOTTOM_LEFT) # na faixa de baixo; o contador de FPS fica no alto
	hint.position = Vector2(32, -46)
	_add(hint)
	var skip := Button.new()
	skip.text = "Pular"
	UITheme.decorate_button(skip, "next")
	skip.focus_mode = FOCUS_NONE # Enter/A avançam a fala, não acionam o botão
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -190.0
	skip.offset_right = -30.0
	skip.offset_top = 10.0
	skip.offset_bottom = 56.0
	skip.pressed.connect(_finish)
	add_child(skip)
	_fade = _rect(Color(0, 0, 0, 0))
	_add(_fade)
	for c: Node in find_children("*", "Control", true, false):
		if c != skip:
			(c as Control).mouse_filter = MOUSE_FILTER_IGNORE # cliques e toques chegam a _unhandled_input
	resized.connect(_layout)
	_layout()

	_queue = GameState.story_queue.duplicate()
	GameState.story_queue = []
	_next_chapter.call_deferred()


func _process(delta: float) -> void:
	if _busy or _done or _wait < 0.0 or (_typing and _typing.is_running()):
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = -1.0
		_next_line()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_finish()
	elif event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		_advance()
	else:
		return
	get_viewport().set_input_as_handled()


func _advance() -> void:
	if _busy or _done:
		return
	if _typing and _typing.is_running():
		_typing.kill()
		_text.visible_ratio = 1.0
		return
	_next_line()


func _next_chapter() -> void:
	if _queue.is_empty():
		_finish()
		return
	var ch: Dictionary = Story.CHAPTERS.get(_queue.pop_front(), {})
	if ch.is_empty():
		_next_chapter()
		return
	if ch.has("music"):
		Music.play_file(ch.music)
	_shots = ch.shots
	_shot = -1
	_box.visible = false
	if not ch.has("title"):
		_next_shot()
		return
	_busy = true
	_card_title.text = ch.title
	_card_sub.text = ch.get("subtitle", "")
	_card.modulate.a = 0.0
	_card.visible = true
	var t := create_tween()
	t.tween_property(_card, "modulate:a", 1.0, 0.5)
	t.tween_interval(1.8)
	t.tween_callback(_next_shot)
	t.tween_property(_card, "modulate:a", 0.0, FADE)
	t.tween_callback(_hide_card)


func _hide_card() -> void:
	_card.visible = false
	_busy = false


func _next_shot() -> void:
	_shot += 1
	if _shot >= _shots.size():
		_next_chapter()
		return
	var shot: Dictionary = _shots[_shot]
	_front = 1 - _front
	var r := _imgs[_front]
	r.texture = load(Story.DIR + str(shot.img) + ".jpg")
	move_child(r, 2) # por cima do quadro anterior (filhos: fundo, imagem, imagem, faixas...)
	r.modulate.a = 0.0
	_lines = shot.get("lines", [])
	var dur := FADE + HOLD if _lines.is_empty() else FADE # o movimento dura o tempo das falas do quadro
	for l: Array in _lines:
		dur += 1.2 + str(l[1]).length() * (1.0 / TYPE_CPS + 1.0 / READ_CPS)
	var move: Dictionary = MOVES[_moves % MOVES.size()]
	_moves += 1
	var z: Array = shot.get("zoom", move.zoom)
	var f: Array = shot.get("focus", move.focus)
	var sz := r.size
	r.scale = Vector2.ONE * float(z[0])
	r.pivot_offset = sz * (f[0] as Vector2)
	if _motion[_front]:
		_motion[_front].kill()
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(r, "modulate:a", 1.0, FADE)
	t.tween_property(r, "scale", Vector2.ONE * float(z[1]), dur)
	t.tween_property(r, "pivot_offset", sz * (f[1] as Vector2), dur)
	_motion[_front] = t
	_line = -1
	_next_line()


func _next_line() -> void:
	_line += 1
	if _line >= _lines.size():
		if _line == 0: # quadro sem fala: só a imagem
			_box.visible = false
			_wait = HOLD
			return
		_next_shot()
		return
	var who: String = _lines[_line][0]
	var text: String = _lines[_line][1]
	_box.visible = true
	_who.visible = who != ""
	_who.text = who
	_who.label_settings.font_color = Story.SPEAKERS.get(who, UITheme.ACCENT)
	_text.label_settings.font_color = UITheme.TEXT if who != "" else UITheme.ACCENT_2
	_text.text = text
	_text.visible_ratio = 0.0
	if _typing:
		_typing.kill()
	_typing = create_tween()
	_typing.tween_property(_text, "visible_ratio", 1.0, text.length() / TYPE_CPS)
	_wait = 1.2 + text.length() / READ_CPS


func _finish() -> void:
	if _done:
		return
	_done = true
	var next := GameState.story_next if GameState.story_next != "" else GameState.CAREER_SCENE
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, 0.5)
	t.tween_callback(GameState.goto_scene.bind(next))


## Faixas só até o quadro ficar 2:1: em 16:9 a ilustração (2:1) aparece inteira; em telas mais largas
## não há faixa e ela perde um pouco do alto e do pé.
func _layout() -> void:
	var h := maxf(0.0, (size.y - size.x / 2.0) / 2.0)
	_bars[0].offset_bottom = h
	_bars[1].offset_top = -h
	for r in _imgs:
		r.offset_top = h
		r.offset_bottom = -h


func _hint_text() -> String:
	match InputSetup.last_device:
		"pad":
			return tr("%s avança   %s pula") % [InputSetup.pad_label("b:0"), InputSetup.pad_label("b:1")]
		"touch":
			return "Toque para avançar"
	return "Clique ou Enter para avançar   Esc para pular"


func _rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_preset(PRESET_FULL_RECT)
	return r


func _add(c: Control) -> void:
	add_child(c)
