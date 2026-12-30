extends SceneTree
## Pasta de músicas do jogador: recusa pasta vazia, segue do menu para a corrida, pula arquivo ruim e volta às originais.
## godot --headless --path . --script tools/check_music.gd -- <pasta com 2 músicas boas e 1 inválida>
## Troca a pasta salva no perfil: rodar com um APPDATA separado.

var _fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FALHA ", what)
	_fails += int(not ok)

func _run() -> void:
	await process_frame
	var music := root.get_node("Music")
	var settings := root.get_node("Settings")
	var folder := OS.get_cmdline_user_args()[0]
	music.clear_user_folder()
	_check(music._current in music.MENU, "sem pasta, toca a do jogo")
	_check(not music.set_user_folder("res://scripts") and music._current in music.MENU, "recusa pasta sem músicas")
	_check(music.set_user_folder(folder) and music.user_count() == 3, "lista as músicas da pasta")
	_check(settings.get_value("audio", "music_folder") == folder, "guarda a pasta")
	await create_timer(1.5).timeout
	var first: String = music._current
	_check(first.begins_with(folder) and music._players[music._active].playing, "toca a música do jogador")
	music.play_race("vale")
	_check(music._current == first, "a música segue na corrida")
	var worst := 0
	var played := {}
	for n in 12:
		var before: String = music._current
		music._players[music._active].finished.emit()
		for i in 30:
			var t := Time.get_ticks_usec()
			await process_frame
			worst = maxi(worst, Time.get_ticks_usec() - t)
		_fails += int(music._current == before or not music._players[music._active].playing)
		played[music._current] = true
	_check(_fails == 0 and played.size() == 2 and music.user_count() == 2, "no fim toca outra e pula a inválida")
	print("maior quadro na troca: %.1f ms" % (worst / 1000.0))
	music._user_files = PackedStringArray([folder.path_join("apagada.mp3")])
	music._current = ""
	music.play_race("vale")
	await create_timer(0.5).timeout
	_check(music._current in music.RACE and music._players[music._active].playing, "sem nenhuma que sirva, volta às do jogo")
	music.clear_user_folder()
	_check(settings.get_value("audio", "music_folder") == "" and music._current in music.MENU, "volta às músicas do jogo")
	print("OK" if _fails == 0 else "FALHAS: %d" % _fails)
	quit(_fails)
