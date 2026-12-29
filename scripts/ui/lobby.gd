extends Node3D
## Multijogador: criar ou entrar numa sala e, dentro dela, ver os pilotos e combinar a corrida.
## A tela é montada uma vez; os sinais do Net só atualizam textos e seleções (não roubam o foco).

const ERROR_COLOR := Color(1, 0.6, 0.5)

var _state := "" # "fora" ou "sala": troca de estado move o foco
var _out: Control
var _room: Control
var _host_btn: Button
var _join_btn: Button
var _ip: LineEdit
var _status: Label
var _players_title: Label
var _players_box: VBoxContainer
var _my_ip: Label
var _leave_btn: Button
var _track_lists: GridContainer
var _track_buttons := {}
var _preview: TrackPreview
var _track_info: Label
var _laps: OptionButton
var _mirror: OptionButton
var _cls: OptionButton
var _ai: OptionButton
var _go: Button
var _waiting: Label
var _online_host: Button
var _online_refresh: Button
var _rooms_box: VBoxContainer
var _busy := false # esperando a Epic (login, busca, criar ou entrar)


func _ready() -> void:
	Music.play_menu()
	GameState.leave_career()
	var sr := Showroom.new()
	sr.camera_offset = Vector3(-1.6, 1.25, 4.4)
	sr.look_offset = Vector3(-0.9, 0.55, 0.0)
	add_child(sr)
	sr.show_config(GameState.player_config)

	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	layer.add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	UITheme.page_header(root, "MULTIJOGADOR", "Corra com os amigos pela internet ou na rede local.", "helmet")

	_build_out(root)
	_build_room(root)
	Net.lobby_changed.connect(_refresh)
	Net.joined.connect(_refresh)
	Net.connection_failed.connect(_on_failed)
	_refresh()
	if Net.eos_available() and not Net.is_online():
		_list_rooms()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _room.visible:
		_leave()
	else:
		_back()


func _build_out(root: Control) -> void:
	_out = Control.new()
	_out.set_anchors_preset(Control.PRESET_FULL_RECT)
	_out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_out)
	var v := VBoxContainer.new()
	v.position = Vector2(52, 130)
	v.custom_minimum_size = Vector2(660, 0)
	v.add_theme_constant_override("separation", 12)
	_out.add_child(v)
	v.add_child(UITheme.label(tr("Seu piloto: %s") % tr(GameState.player_name()), 26, UITheme.ACCENT_2))
	v.add_child(UITheme.label("Para trocar o nome, vá na Garagem.", 18, UITheme.MUTED))

	v.add_child(UITheme.label("REDE LOCAL / POR IP", 24, UITheme.ACCENT_2, true))
	_host_btn = Button.new()
	_host_btn.text = "Criar sala por IP"
	_host_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_host_btn.custom_minimum_size = Vector2(410, 62)
	_host_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UITheme.decorate_button(_host_btn, "race")
	_host_btn.pressed.connect(_host)
	v.add_child(_host_btn)

	v.add_child(UITheme.label("Ou entre na sala de um amigo pelo IP dele:", 20, UITheme.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	_ip = LineEdit.new()
	_ip.placeholder_text = "Ex.: 192.168.0.10"
	_ip.text = str(Settings.get_value("network", "last_ip", ""))
	_ip.custom_minimum_size = Vector2(400, 56)
	_ip.text_submitted.connect(func(_t: String) -> void: _join())
	row.add_child(_ip)
	_join_btn = Button.new()
	_join_btn.text = "Entrar"
	_join_btn.custom_minimum_size = Vector2(200, 56)
	UITheme.decorate_button(_join_btn, "next")
	_join_btn.pressed.connect(_join)
	row.add_child(_join_btn)

	_status = UITheme.label("", 20, ERROR_COLOR)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(660, 0)
	v.add_child(_status)

	var help := UITheme.label(tr("Na mesma rede (Wi-Fi ou cabo), use o IP que aparece para quem criou a sala.\n"
		+ "Amigos longe? Usem o Hamachi, o Radmin VPN ou o ZeroTier e digitem o IP mostrado pelo programa.\n"
		+ "Quem cria a sala pode precisar liberar o jogo no Firewall do Windows (porta UDP %d).") % Net.PORT, 18, UITheme.MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(660, 0)
	v.add_child(help)

	var back := Button.new()
	back.text = "Voltar"
	UITheme.decorate_button(back, "back")
	back.custom_minimum_size = Vector2(200, 56)
	back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	back.position = Vector2(48, -90)
	back.pressed.connect(_back)
	_out.add_child(back)
	_build_online()


func _build_online() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(760, 130)
	panel.custom_minimum_size = Vector2(780, 0)
	_out.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(UITheme.label("SALAS ONLINE", 28, UITheme.ACCENT, true))
	if not Net.eos_available():
		var na := UITheme.label("O lobby online não está disponível nesta cópia do jogo. Use a sala por IP.", 20, UITheme.MUTED)
		na.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(na)
		return
	var hint := UITheme.label("Pela internet, sem IP nem VPN: crie uma sala ou entre numa da lista.", 19, UITheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	_online_host = Button.new()
	_online_host.text = "Criar sala online"
	_online_host.custom_minimum_size = Vector2(330, 58)
	UITheme.decorate_button(_online_host, "race", true)
	_online_host.pressed.connect(_host_online)
	row.add_child(_online_host)
	_online_refresh = Button.new()
	_online_refresh.text = "Atualizar lista"
	_online_refresh.custom_minimum_size = Vector2(240, 58)
	UITheme.decorate_button(_online_refresh, "shuffle")
	_online_refresh.pressed.connect(_list_rooms)
	row.add_child(_online_refresh)
	_rooms_box = VBoxContainer.new()
	_rooms_box.add_theme_constant_override("separation", 6)
	v.add_child(_rooms_box)


func _list_rooms() -> void:
	if _busy:
		return
	_set_busy(true)
	var rooms: Array = await Net.list_online_rooms()
	_set_busy(false)
	if not is_inside_tree():
		return
	for c in _rooms_box.get_children():
		c.queue_free()
	if rooms.is_empty():
		_rooms_box.add_child(UITheme.label("Nenhuma sala aberta agora. Crie a sua!", 20, UITheme.MUTED))
	for r: Dictionary in rooms:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var track: String = tr(TrackCatalog.get_def(r.track).name) if TrackCatalog.exists(r.track) else "?"
		var full: bool = int(r.players) >= Net.MAX_PLAYERS
		var info := tr("Sala de %s") % r.host + "  ·  %s  ·  %d/%d%s" % [track, r.players, Net.MAX_PLAYERS, "  ·  " + tr("correndo") if r.racing else ""]
		var l := UITheme.label(info, 20, UITheme.MUTED if r.racing or full else UITheme.TEXT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		h.add_child(l)
		var b := Button.new()
		b.text = "Entrar"
		b.custom_minimum_size = Vector2(150, 48)
		b.disabled = r.racing or full
		b.pressed.connect(_join_online.bind(r))
		h.add_child(b)
		_rooms_box.add_child(h)
	_refresh()


func _host_online() -> void:
	if _busy:
		return
	_set_busy(true)
	await Net.host_online()
	_set_busy(false)
	if is_inside_tree():
		_refresh()


func _join_online(room: Dictionary) -> void:
	if _busy:
		return
	_set_busy(true)
	await Net.join_online(room)
	_set_busy(false)
	if is_inside_tree():
		_refresh()


func _set_busy(on: bool) -> void:
	_busy = on
	if is_inside_tree():
		_refresh_out()


func _build_room(root: Control) -> void:
	_room = Control.new()
	_room.set_anchors_preset(Control.PRESET_FULL_RECT)
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_room)

	var left := PanelContainer.new()
	left.position = Vector2(40, 120)
	left.custom_minimum_size = Vector2(420, 0)
	_room.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	_players_title = UITheme.label("", 28, UITheme.ACCENT, true)
	lv.add_child(_players_title)
	_players_box = VBoxContainer.new()
	_players_box.add_theme_constant_override("separation", 4)
	lv.add_child(_players_box)
	lv.add_child(HSeparator.new())
	_my_ip = UITheme.label("", 19, UITheme.CYAN)
	_my_ip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_my_ip.custom_minimum_size = Vector2(380, 0)
	lv.add_child(_my_ip)
	_leave_btn = Button.new()
	_leave_btn.text = "Sair da sala"
	UITheme.decorate_button(_leave_btn, "exit")
	_leave_btn.custom_minimum_size = Vector2(0, 56)
	_leave_btn.pressed.connect(_leave)
	lv.add_child(_leave_btn)

	var right := PanelContainer.new()
	right.position = Vector2(480, 120)
	_room.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	rv.add_child(UITheme.label("CORRIDA", 28, UITheme.ACCENT_2, true))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	rv.add_child(cols)

	_track_lists = GridContainer.new()
	_track_lists.columns = 2
	_track_lists.add_theme_constant_override("h_separation", 14)
	_track_lists.add_theme_constant_override("v_separation", 12)
	cols.add_child(_track_lists)
	var group := ButtonGroup.new()
	for cup: Dictionary in TrackCatalog.CUPS:
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		cv.add_child(UITheme.label(cup.name, 20, cup.color, true))
		for tid: String in cup.tracks:
			var b := Button.new()
			b.text = TrackCatalog.get_def(tid).name
			b.toggle_mode = true
			b.button_group = group
			b.custom_minimum_size = Vector2(250, 40)
			b.add_theme_font_size_override("font_size", 19)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.pressed.connect(_pick_track.bind(tid))
			b.focus_entered.connect(_pick_track.bind(tid))
			cv.add_child(b)
			_track_buttons[tid] = b
		_track_lists.add_child(cv)

	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 10)
	cols.add_child(side)
	_preview = TrackPreview.new()
	_preview.custom_minimum_size = Vector2(420, 220)
	side.add_child(_preview)
	_track_info = UITheme.label("", 20, UITheme.MUTED)
	side.add_child(_track_info)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 8)
	side.add_child(grid)

	_mirror = OptionButton.new()
	_mirror.add_item("Normal")
	_mirror.add_item("Espelhado")
	_mirror.item_selected.connect(func(i: int) -> void:
		Net.set_settings({"track": TrackCatalog.with_mirror(str(Net.settings.track), i == 1)}))
	_row(grid, "Traçado", _mirror)
	_laps = OptionButton.new()
	for n in [1, 2, 3, 4, 5]:
		_laps.add_item(UITheme.laps_text(n))
	_laps.item_selected.connect(func(i: int) -> void: Net.set_settings({"laps": i + 1}))
	_row(grid, "Voltas", _laps)
	_cls = OptionButton.new()
	for c: Dictionary in TrackCatalog.CLASSES:
		_cls.add_item(c.name)
	_cls.item_selected.connect(func(i: int) -> void: Net.set_settings({"class": i}))
	_row(grid, "Classe", _cls)
	_ai = OptionButton.new()
	for n in Net.MAX_PLAYERS:
		_ai.add_item("%d" % n)
	_ai.item_selected.connect(func(i: int) -> void: Net.set_settings({"ai": i}))
	_row(grid, "Karts da IA", _ai)

	_go = Button.new()
	_go.text = "LARGAR!"
	UITheme.decorate_button(_go, "race", true)
	_go.custom_minimum_size = Vector2(260, 60)
	_go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_go.pressed.connect(Net.start_race)
	side.add_child(_go)
	_waiting = UITheme.label("Aguardando o anfitrião largar…", 22, UITheme.ACCENT_2)
	side.add_child(_waiting)


func _row(grid: GridContainer, text: String, ctrl: Control) -> void:
	grid.add_child(UITheme.label(text, 22, UITheme.TEXT))
	ctrl.custom_minimum_size = Vector2(240, 44)
	grid.add_child(ctrl)


func _refresh() -> void:
	var in_room := Net.is_online() and Net.players.has(Net.my_id())
	_out.visible = not in_room
	_room.visible = in_room
	if in_room:
		_refresh_room()
	else:
		_refresh_out()
	var state := "sala" if in_room else "fora"
	if state != _state:
		_state = state
		_focus.call_deferred()


func _refresh_out() -> void:
	# Online sem estar na lista = conectado, esperando o anfitrião aceitar.
	var busy := _busy or Net.is_connecting() or Net.is_online()
	_host_btn.disabled = busy
	_join_btn.disabled = busy
	_ip.editable = not busy
	if _online_host:
		_online_host.disabled = busy
		_online_refresh.disabled = busy
		for row in _rooms_box.get_children():
			for b in row.get_children():
				if b is Button:
					b.visible = not busy
	_status.text = ("Falando com a Epic…" if _busy else "Conectando…") if busy else Net.last_error
	_status.label_settings.font_color = UITheme.CYAN if busy else ERROR_COLOR


func _refresh_room() -> void:
	var host := Net.is_host()
	_players_title.text = tr("PILOTOS  %d/%d") % [Net.players.size(), Net.MAX_PLAYERS]
	for c in _players_box.get_children():
		c.queue_free()
	var ids := Net.players.keys()
	ids.sort()
	for id: int in ids:
		var text: String = tr(Net.players[id].name) + ("  " + tr("(anfitrião)") if id == 1 else "")
		_players_box.add_child(UITheme.label(text, 22, UITheme.ACCENT_2 if id == Net.my_id() else UITheme.TEXT))
	var addrs := ", ".join(Net.local_addresses())
	_my_ip.text = tr("Seu IP para os amigos:\n%s  (porta %d)") % [addrs if addrs != "" else tr("não encontrado"), Net.PORT]
	if Net.is_epic():
		_my_ip.text = "Sala online: seus amigos a encontram em Salas online, no menu Multijogador."
	_my_ip.visible = host

	var s := Net.settings
	var tid := str(s.track)
	if TrackCatalog.exists(tid):
		if _preview.track_id != tid:
			_preview.set_track(tid)
		var def := TrackCatalog.get_def(tid)
		var theme_label: String = TrackThemes.THEMES[def.theme].label
		_track_info.text = "%s  ·  %s  ·  %d m" % [tr(def.name), tr(theme_label), int(TrackPreview.track_length(tid))]
		(_track_buttons[TrackCatalog.base_id(tid)] as Button).button_pressed = true
		_mirror.select(1 if TrackCatalog.is_mirrored(tid) else 0)
	_laps.select(clampi(int(s.laps) - 1, 0, 4))
	_cls.select(clampi(int(s["class"]), 0, TrackCatalog.CLASSES.size() - 1))
	var max_ai := Net.MAX_PLAYERS - Net.players.size()
	for i in _ai.item_count:
		_ai.set_item_disabled(i, i > max_ai)
	_ai.select(clampi(int(s.ai), 0, max_ai))
	for o: OptionButton in [_mirror, _laps, _cls, _ai]:
		o.disabled = not host
	_track_lists.visible = host
	_go.visible = host
	_waiting.visible = not host


func _focus() -> void:
	if not is_inside_tree():
		return
	if not _room.visible:
		(_online_host if _online_host else _host_btn).grab_focus()
	elif Net.is_host():
		(_track_buttons.get(TrackCatalog.base_id(str(Net.settings.track)), _go) as Button).grab_focus()
	else:
		_leave_btn.grab_focus()


func _pick_track(tid: String) -> void:
	tid = TrackCatalog.with_mirror(tid, TrackCatalog.is_mirrored(str(Net.settings.track)))
	if str(Net.settings.track) != tid:
		Net.set_settings({"track": tid})


func _host() -> void:
	Net.host_game()
	_refresh() # em caso de erro o Net não emite sinal


func _join() -> void:
	if _join_btn.disabled:
		return
	Settings.set_value("network", "last_ip", _ip.text.strip_edges())
	Net.join_game(_ip.text)
	_refresh()


func _leave() -> void:
	Net.leave()
	_refresh()


func _back() -> void:
	Net.leave() # cancela uma conexão em andamento
	GameState.goto_scene(GameState.MENU_SCENE)


func _on_failed(_reason: String) -> void:
	_refresh()
