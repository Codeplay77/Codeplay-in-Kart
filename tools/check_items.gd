extends SceneTree
## Verificação dos itens, manchas, pistas espelhadas, fantasma e desafios. Na raiz do projeto:
## godot --headless --path . -s tools/check_items.gd
## Usa load() porque os autoloads só existem depois que o script principal compila.

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("FALHOU: ", what)


func _run() -> void:
	await process_frame
	TranslationServer.set_locale("pt") # as dicas são comparadas em português
	var race: GDScript = load("res://scripts/race/race_manager.gd")
	var tops := {"mine": race.ITEMS_FRONT, "orb": race.ITEMS_MID, "turbo": race.ITEMS_BACK}
	for top: String in tops:
		var table: Dictionary = tops[top]
		_check(table.values().reduce(func(a: int, b: int) -> int: return a + b) == 100, "chances somam 100 (%s)" % top)
		_check(table.values().max() == table[top], "%s é o mais comum na sua tabela" % top)
		for item: String in table:
			_check(ResourceLoader.exists("res://assets/ui/icons/%s.svg" % item), "ícone de %s" % item)

	var catalog: GDScript = load("res://scripts/track/track_catalog.gd")
	for id: String in catalog.ids():
		var a := await _puddles(catalog, id, 7)
		_check(a.size() == 6, "%s tem 6 manchas (tem %d)" % [id, a.size()])
		if id == "pico_nevado":
			_check(a == await _puddles(catalog, id, 7), "mesma semente, mesmas manchas")
			_check(a != await _puddles(catalog, id, 8), "outra semente, outras manchas")
			var m := await _puddles(catalog, catalog.with_mirror(id, true), 7)
			_check(m.size() == 6, "pista espelhada também tem manchas")
	for id: String in ["sunset_valley", "praia_coqueiral"]: # uma com cena própria, outra gerada
		var t: Node3D = catalog.instantiate(id)
		var e: Node3D = catalog.instantiate(catalog.with_mirror(id, true))
		root.add_child(t)
		root.add_child(e)
		for o: float in [100.0, 400.0, 800.0]:
			_check(t.sample(o).origin.distance_to(e.sample(o).origin * Vector3(-1, 1, 1)) < 0.1, "%s espelhada em %d m" % [id, o])
		for i in t._ramps.size():
			_check(absf(t._ramps[i][0] - e._ramps[i][0]) < 0.1 and t._ramps[i][1] == -e._ramps[i][1], "rampa espelhada em " + id)
		t.free()
		e.free()
	_check(not catalog.exists("nao_existe") and catalog.exists("pico_nevado" + catalog.MIRROR), "pistas que existem")

	var ghost: GDScript = load("res://scripts/race/ghost.gd")
	var path: String = ghost.path_for("verificacao", "0")
	var cfg: Dictionary = load("res://scripts/kart/kart_catalog.gd").default_config()
	var g: Node3D = ghost.new(cfg, "verificacao", "0")
	root.add_child(g)
	var runner := Node3D.new()
	root.add_child(runner)
	for i in 31:
		runner.position.x = i
		g.tick(runner, i / 15.0)
	_check(g.lap_done(2.0), "primeira volta é recorde")
	g.tick(runner, 1.0)
	_check(g.visible and absf(g.position.x - 15.0) < 0.1, "fantasma repete a volta gravada")
	_check(not g.lap_done(3.0), "volta mais lenta não é recorde")
	_check(ghost.load_best(path).get("time") == 2.0, "recorde salvo em disco")
	DirAccess.remove_absolute(path)
	g.free()
	runner.free()

	var ch: GDScript = load("res://scripts/race/challenges.gd")
	var base := {"rivals": 7, "place": 1, "items": 1, "hits": 1, "slips": 1, "purple": 0, "scored": 0, "drafts": 0, "mirrored": false, "beat_ghost": false}
	_check(ch.done(base).is_empty(), "vitória comum não cumpre desafio")
	_check(ch.done(base.merged({"items": 0}, true)) == ["volante"], "vencer sem itens")
	_check(ch.done(base.merged({"items": 0, "rivals": 0}, true)).is_empty(), "sozinho não vale")
	_check(ch.done(base.merged({"beat_ghost": true}, true)) == ["fantasma"], "bater o recorde")
	var gs := root.get_node("GameState")
	var menu: GDScript = load("res://scripts/ui/career_menu.gd")
	for id: String in ch.LIST:
		var reward: String = ch.LIST[id].reward
		_check(menu.reward_name(reward) != reward, "recompensa de %s existe" % id)
		if not reward.begins_with("color:"):
			_check(ResourceLoader.exists(load("res://scripts/kart/kart_catalog.gd").catalog(reward.get_slice(":", 0))[reward.get_slice(":", 1)].scene), "modelo de " + reward)
			_check(ch.LIST[id].name in gs.part_unlock_hint(reward.get_slice(":", 0), reward.get_slice(":", 1)), "dica de " + reward)

	var k: Node = load("res://scripts/kart/kart.gd").new()
	k.shield_time = 5.0
	k.forward_speed = 20.0
	k.slip()
	_check(k.slip_time == 0.0, "escudo ignora a mancha")
	k.hit()
	_check(k.spin_time == 0.0 and k.shield_time == 0.0, "escudo absorve um acerto e acaba")
	k.slip()
	_check(k.slip_time > 0.0 and absi(k.slip_dir) == 1, "mancha faz derrapar")
	k.hit()
	_check(k.spin_time > 0.0, "sem escudo, o acerto roda o kart")
	k.free()
	print("OK" if _fails == 0 else "%d falha(s)" % _fails)
	quit(mini(_fails, 1))


func _puddles(catalog: GDScript, id: String, seed_: int) -> Array:
	var puddle: GDScript = load("res://scripts/track/puddle.gd")
	var t: Node3D = catalog.instantiate(id)
	root.add_child(t)
	t.add_puddles(seed_)
	var out := t.get_children().filter(func(n: Node) -> bool: return is_instance_of(n, puddle)).map(func(n: Node3D) -> Vector3: return n.position)
	t.queue_free()
	await process_frame
	return out
