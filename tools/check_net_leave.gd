extends SceneTree
## Multijogador: quem terminou não fica preso se o outro sai da corrida. Na raiz do projeto:
## godot --headless --path . -s tools/check_net_leave.gd -- <leave|kill|freeze|host_kill> <ai> <porta>
## leave = "Sair da partida"; kill = processo morto; freeze = conectado, mas mudo (app em segundo plano);
## host_kill = quem morre é o anfitrião, e o cliente que terminou volta ao lobby.

const LIMIT := 12.0

var net: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	net = root.get_node("Net")
	var a := OS.get_cmdline_user_args()
	if a[0] == "client":
		net.join_game("127.0.0.1", int(a[1]))
		if a[2] != "kill":
			while not net.go_received:
				await process_frame
			await create_timer(6.0).timeout
			if a[2] == "leave":
				current_scene.to_menu()
			else:
				current_scene.set_physics_process(false)
		return
	if a[0] == "host":
		net.host_game(int(a[1]))
		while net.players.size() < 2:
			await process_frame
		net.start_race()
		return
	var as_client := a[0] == "host_kill"
	if not as_client:
		net.host_game(int(a[2]))
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"-s", "tools/check_net_leave.gd", "--", "host" if as_client else "client", a[2], a[0]])
	if as_client:
		await create_timer(4.0).timeout # o outro processo abre a sala
		net.join_game("127.0.0.1", int(a[2]))
	else:
		while net.players.size() < 2:
			await process_frame
		net.set_settings({"ai": int(a[1]), "laps": 5})
		net.start_race()
	while not net.go_received or not current_scene.get("started"):
		await process_frame
	var race: Node = current_scene
	for k: Node in race.karts:
		if not k.remote: # o anfitrião e a IA já cruzaram
			k.finished = true
			k.finish_time = 1.0
	await create_timer(1.0).timeout
	var waited: bool = not race.finished_all # com o outro ainda correndo, tem que esperar
	if a[0].ends_with("kill"):
		OS.kill(pid)
	var t0 := Time.get_ticks_msec()
	var done := func() -> bool: return not net.is_online() if as_client else race.finished_all
	while not done.call() and Time.get_ticks_msec() - t0 < LIMIT * 1000.0:
		await process_frame
	var ok: bool = waited and done.call()
	print("%s %s ia=%s: esperou=%s terminou=%s em %.1f s" % ["OK" if ok else "FALHOU", a[0], a[1], waited, done.call(), (Time.get_ticks_msec() - t0) / 1000.0])
	OS.kill(pid)
	quit(0 if ok else 1)
