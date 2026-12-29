extends Node3D

var _showroom: Showroom
var _cfg: Dictionary
var _part_labels := {}
var _stat_bars := {}
var _desc: Label
var _slot: String = KartCatalog.COLOR_SLOTS.keys()[0]
var _chips := {}
var _swatches: Array[Button] = []
var _last_unlocked := {}
var _lock_label: Label
var _hint: Label
var nav_hints: Array[String] = ["RS Girar kart"]


func _ready() -> void:
	Music.play_menu()
	_cfg = GameState.player_config.duplicate()
	for kind: String in ["body", "wheels", "spoiler"]:
		_last_unlocked[kind] = _cfg[kind]
	_showroom = Showroom.new()
	_showroom.camera_offset = Vector3(-0.75, 1.9, 6.4)
	_showroom.look_offset = Vector3(-0.7, 0.4, 0.0)
	add_child(_showroom)
	_showroom.show_config(_cfg)

	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)

	UITheme.page_header(root, "GARAGEM", "Seu estilo. Sua máquina. Sua próxima vitória.", "garage")

	var left := PanelContainer.new()
	left.position = Vector2(36, 115)
	left.custom_minimum_size = Vector2(560, 0)
	root.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left.add_child(lv)

	var name_row := HBoxContainer.new()
	name_row.add_child(_fixed(UITheme.label("Piloto", 22, UITheme.MUTED), 150))
	var name_edit := LineEdit.new()
	name_edit.text = tr(str(_cfg.get("driver_name", "Você")))
	name_edit.max_length = 16
	name_edit.custom_minimum_size = Vector2(340, 44)
	name_edit.text_changed.connect(func(t: String) -> void: _cfg.driver_name = t if t.strip_edges() != "" else "Você")
	name_edit.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventJoypadButton and e.is_action_pressed("ui_accept"):
			if name_edit.is_editing():
				name_edit.unedit()
			else:
				name_edit.edit()
			name_edit.accept_event())
	name_row.add_child(name_edit)
	lv.add_child(name_row)

	_part_selector(lv, "body", "Carroceria", KartCatalog.BODIES)
	_part_selector(lv, "wheels", "Rodas", KartCatalog.WHEELS)
	_part_selector(lv, "spoiler", "Aerofólio", KartCatalog.SPOILERS)

	lv.add_child(HSeparator.new())
	_color_picker(lv)

	var right := PanelContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.position = Vector2(-460, 115)
	right.custom_minimum_size = Vector2(420, 0)
	root.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	rv.add_child(UITheme.label("ATRIBUTOS", 30, UITheme.ACCENT_2, true))
	for key: String in KartCatalog.STAT_KEYS:
		var row := HBoxContainer.new()
		row.add_child(_fixed(UITheme.label(KartCatalog.STAT_LABELS[key], 20), 130))
		var bar := ProgressBar.new()
		bar.max_value = 10
		bar.min_value = 0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(240, 18)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		rv.add_child(row)
		_stat_bars[key] = bar
	_lock_label = UITheme.label("", 18, Color(1.0, 0.65, 0.4))
	_lock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lock_label.custom_minimum_size = Vector2(380, 0)
	rv.add_child(_lock_label)
	_desc = UITheme.label("", 18, UITheme.MUTED)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(380, 0)
	rv.add_child(_desc)

	var buttons := HBoxContainer.new()
	buttons.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	buttons.position = Vector2(-560, -100)
	buttons.add_theme_constant_override("separation", 14)
	root.add_child(buttons)
	var rnd := Button.new()
	rnd.text = "Aleatório"
	UITheme.decorate_button(rnd, "shuffle")
	rnd.custom_minimum_size = Vector2(170, 60)
	rnd.pressed.connect(_randomize)
	buttons.add_child(rnd)
	var save := Button.new()
	save.text = "Salvar e voltar"
	UITheme.decorate_button(save, "save", true)
	save.custom_minimum_size = Vector2(320, 60)
	save.pressed.connect(_save_and_back)
	buttons.add_child(save)
	save.grab_focus.call_deferred()

	_hint = UITheme.label("", 16, Color(1, 1, 1, 0.45))
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-160, -40)
	root.add_child(_hint)
	_set_hint(InputSetup.last_device)
	InputSetup.device_changed.connect(_set_hint)

	_refresh()


func _set_hint(kind: String) -> void:
	_hint.text = {"pad": "Analógico direito gira o kart", "touch": "Arraste na tela para girar o kart"}.get(kind, "Arraste com o mouse para girar o kart")


func _fixed(c: Control, w: float) -> Control:
	c.custom_minimum_size.x = w
	return c


func _part_selector(parent: Control, key: String, title: String, catalog: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_fixed(UITheme.label(title, 22, UITheme.MUTED), 150))
	var prev := Button.new()
	UITheme.decorate_button(prev, "back")
	prev.tooltip_text = "Peça anterior"
	prev.custom_minimum_size = Vector2(52, 48)
	row.add_child(prev)
	var lbl := UITheme.label("", 24, UITheme.TEXT, true)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(230, 0)
	row.add_child(lbl)
	var next := Button.new()
	UITheme.decorate_button(next, "next")
	next.tooltip_text = "Próxima peça"
	next.custom_minimum_size = Vector2(52, 48)
	row.add_child(next)
	parent.add_child(row)
	_part_labels[key] = lbl
	var keys: Array = catalog.keys()
	var cycle := func(dir: int) -> void:
		var i := keys.find(_cfg[key])
		_cfg[key] = keys[posmod(i + dir, keys.size())]
		if GameState.is_part_unlocked(key, _cfg[key]):
			_last_unlocked[key] = _cfg[key]
		_showroom.show_config(_cfg)
		_refresh()
	prev.pressed.connect(cycle.bind(-1))
	next.pressed.connect(cycle.bind(1))


# À esquerda escolhe a parte, à direita a cor: uma paleta só, com alvos grandes para o dedo.
func _color_picker(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var slots := VBoxContainer.new()
	slots.add_theme_constant_override("separation", 6)
	row.add_child(slots)
	var group := ButtonGroup.new()
	for slot: String in KartCatalog.COLOR_SLOTS:
		var b := Button.new()
		b.text = KartCatalog.COLOR_SLOTS[slot]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 20)
		b.custom_minimum_size = Vector2(216, 48)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = slot == _slot
		b.pressed.connect(func() -> void:
			_slot = slot
			_refresh())
		var chip := Panel.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.position = Vector2(176, 11)
		chip.size = Vector2(26, 26)
		var sb := UITheme.box(Color.WHITE, 6, 2, Color(1, 1, 1, 0.6), 0)
		chip.add_theme_stylebox_override("panel", sb)
		b.add_child(chip)
		_chips[slot] = sb
		slots.add_child(b)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	row.add_child(grid)
	var locked := {} # cor -> dica de como liberar
	var colors := KartCatalog.PALETTE.duplicate()
	for id: String in KartCatalog.LOCKED_COLORS:
		var lc: Dictionary = KartCatalog.LOCKED_COLORS[id]
		colors.append(lc.color)
		if not "color:" + id in GameState.progress.unlocked:
			locked[lc.color] = tr("Cor %s") % tr(lc.name) + ": %s." % [ GameState.part_unlock_hint("color", id)]
	for c: Color in colors:
		var b := Button.new()
		b.custom_minimum_size = Vector2(74, 74)
		b.toggle_mode = true
		var ring := UITheme.box(Color.TRANSPARENT, 14, 3, Color.WHITE, 0)
		ring.set_expand_margin_all(4.0)
		b.add_theme_stylebox_override("focus", ring)
		b.add_theme_stylebox_override("normal", UITheme.box(c, 10, 2, Color(0, 0, 0, 0.5), 0))
		b.add_theme_stylebox_override("hover", UITheme.box(c.lightened(0.15), 10, 2, Color.WHITE, 0))
		var on := UITheme.box(c, 10, 4, Color.WHITE, 0)
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on) # sem isto o tema cobre a cor escolhida de marrom
		b.set_meta("color", c)
		var mark := Color.BLACK if c.get_luminance() > 0.5 else Color.WHITE
		b.draw.connect(func() -> void:
			if b.button_pressed:
				b.draw_polyline(PackedVector2Array([Vector2(22, 38), Vector2(33, 49), Vector2(53, 26)]), mark, 7.0, true))
		if locked.has(c):
			b.icon = UITheme.icon("lock")
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = locked[c]
		b.pressed.connect(func() -> void:
			if locked.has(c):
				_refresh()
				_lock_label.text = tr("BLOQUEADA — %s") % locked[c]
				return
			_cfg[_slot] = c
			_showroom.kart.apply_colors(_cfg)
			_refresh())
		grid.add_child(b)
		_swatches.append(b)


func _refresh() -> void:
	var locks := []
	for kind: String in ["body", "wheels", "spoiler"]:
		var cat: Dictionary = KartCatalog.catalog(kind)
		var lbl: Label = _part_labels[kind]
		var unlocked := GameState.is_part_unlocked(kind, _cfg[kind])
		lbl.text = tr(cat[_cfg[kind]].name) + ("" if unlocked else " " + tr("(bloq.)"))
		lbl.label_settings.font_color = UITheme.TEXT if unlocked else Color(1.0, 0.6, 0.4)
		if not unlocked:
			locks.append("%s: %s" % [tr(cat[_cfg[kind]].name), GameState.part_unlock_hint(kind, _cfg[kind])])
	_lock_label.text = tr("BLOQUEADO — %s. Só peças liberadas são salvas.") % "; ".join(locks) if not locks.is_empty() else ""
	_desc.text = KartCatalog.BODIES[_cfg.body].desc
	var stats := KartCatalog.compute_stats(_cfg)
	for key: String in _stat_bars:
		var bar: ProgressBar = _stat_bars[key]
		create_tween().tween_property(bar, "value", float(stats[key]), 0.25)
	for slot: String in _chips:
		(_chips[slot] as StyleBoxFlat).bg_color = _cfg[slot]
	for b: Button in _swatches:
		b.set_pressed_no_signal((b.get_meta("color") as Color).is_equal_approx(_cfg[_slot]))


func _randomize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var name_keep: String = _cfg.driver_name
	_cfg = KartCatalog.random_config(rng)
	_cfg.driver_name = name_keep
	for kind: String in ["body", "wheels", "spoiler"]:
		var options: Array = KartCatalog.catalog(kind).keys().filter(func(k: String) -> bool: return GameState.is_part_unlocked(kind, k))
		_cfg[kind] = options[rng.randi() % options.size()]
		_last_unlocked[kind] = _cfg[kind]
	_showroom.show_config(_cfg)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_save_and_back()
		get_viewport().set_input_as_handled()


func _save_and_back() -> void:
	for kind: String in ["body", "wheels", "spoiler"]:
		if not GameState.is_part_unlocked(kind, _cfg[kind]):
			_cfg[kind] = _last_unlocked[kind]
	GameState.player_config = _cfg
	GameState.save_garage()
	GameState.goto_scene("res://scenes/ui/main_menu.tscn")
