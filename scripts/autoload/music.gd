extends Node

const DIR := "res://assets/audio/music/"
const MENU: Array[String] = ["v2/menu_apple_cider.ogg"]
const RACE_BY_THEME := {
	"valley": ["v2/drive.ogg", "v2/sideways_city.ogg"],
	"desert": ["v2/microwave.ogg", "v2/drive.ogg"],
	"beach": ["v2/happy_ukulele_island_surfing.ogg", "v2/sideways_city.ogg"],
	"autumn": ["v2/empty_stretch.ogg", "v2/drive.ogg"],
	"snow": ["v2/black_diamond.ogg"],
	"canyon": ["v2/super_wreck_roadway.ogg", "v2/microwave.ogg"],
	"night": ["v2/raspberry_jam.ogg", "v2/sideways_city.ogg"],
	"moor": ["v2/synesthesia.ogg"],
	"volcano": ["v2/super_wreck_roadway.ogg"],
}
const RACE: Array[String] = ["v2/drive.ogg", "v2/empty_stretch.ogg", "v2/sideways_city.ogg"]
const VICTORY: Array[String] = ["v2/podium_funky_victory_loop.ogg"]
const LEVELS := preload("res://scripts/audio/music_levels.gd")
const MIX_TRIM_DB := -4.0
const JINGLE_WIN := "jingle_finish_win.ogg"
const JINGLE_GOOD := "jingle_finish_good.ogg"
const JINGLE_LOSE := "jingle_finish_lose.ogg"
const FADE := 1.2
const USER_MAX_BYTES := 30 * 1024 * 1024
const USER_GAIN_DB := -10.0 # shortcut: ganho fixo (música comercial tem uns -10 LUFS; o jogo usa -20), medir cada uma se o volume variar demais

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _current := ""
var _tween: Tween
## Músicas da pasta escolhida pelo jogador. Havendo alguma, elas tocam nos menus e nas corridas.
var _user_files := PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80.0
		p.finished.connect(_on_finished.bind(p))
		add_child(p)
		_players.append(p)
	_user_files = _list_folder(str(Settings.get_value("audio", "music_folder", "")))


func play_menu() -> void:
	if _play_user():
		return
	if _current in MENU and _players[_active].playing:
		return
	_play(_pick(MENU, randi()))


func play_race(track_id: String) -> void:
	if _play_user():
		return
	var theme_id: String = TrackCatalog.get_def(track_id).get("theme", "")
	var list: Array[String] = []
	list.assign(RACE_BY_THEME.get(theme_id, RACE))
	var same := TrackCatalog.TRACKS.keys().filter(func(t: String) -> bool: return TrackCatalog.TRACKS[t].theme == theme_id)
	_play(_pick(list, maxi(same.find(TrackCatalog.base_id(track_id)), 0)))


func play_victory() -> void:
	_play(_pick(VICTORY, randi()))


## Uma faixa específica (caminho relativo a DIR), em loop. Usada pela história.
func play_file(file: String) -> void:
	if ResourceLoader.exists(DIR + file):
		_play(file)


func play_finish(place: int, total: int) -> void:
	var jingle := JINGLE_WIN if place <= 3 else (JINGLE_GOOD if place <= maxi(total / 2, 4) else JINGLE_LOSE)
	if not ResourceLoader.exists(DIR + jingle):
		return
	_play(jingle, false)
	var p := _players[_active]
	var token := _current
	await p.finished
	if _current == token:
		if place <= 3:
			play_victory()
		else:
			_current = ""


func stop(fade := FADE) -> void:
	_current = ""
	_fade_out(fade)


func user_count() -> int:
	return _user_files.size()


## Sem nenhuma música na pasta, mantém a escolha anterior e devolve false.
func set_user_folder(folder: String) -> bool:
	var files := _list_folder(folder)
	if files.is_empty():
		return false
	_keep_access(folder, true)
	_change_folder(folder, files)
	return true


func clear_user_folder() -> void:
	_change_folder("", PackedStringArray())


func _change_folder(folder: String, files: PackedStringArray) -> void:
	var old := str(Settings.get_value("audio", "music_folder", ""))
	if old != folder:
		_keep_access(old, false)
	Settings.set_value("audio", "music_folder", folder)
	_user_files = files
	play_menu()


## No Android, sem isso a permissão da pasta acaba quando o jogo fecha.
func _keep_access(folder: String, keep: bool) -> void:
	if folder.begins_with("content://"):
		Engine.get_singleton("AndroidRuntime").updatePersistableUriPermission(folder, keep)


func _play_user() -> bool:
	if _user_files.is_empty():
		return false
	if not _current in _user_files: # senão, a música atual segue do menu para a corrida
		_next_user()
	return true


func _next_user() -> void:
	var last := _current
	while not _user_files.is_empty():
		var options := _user_files.duplicate()
		if options.size() > 1:
			options.erase(last)
		var path := options[randi() % options.size()]
		_current = path
		# Abrir um MP3 lê o arquivo inteiro: fora da thread principal, para não travar a corrida.
		var stream: AudioStream = await _in_thread(_read_user.bind(path))
		if _current != path:
			return
		if stream:
			_start(stream, USER_GAIN_DB)
			return
		_user_files.erase(path) # apagada, grande demais ou inválida: tenta outra
	_play(_pick(RACE, randi()))


func _on_finished(player: AudioStreamPlayer) -> void:
	if player == _players[_active] and _current in _user_files:
		_next_user()


func _in_thread(job: Callable) -> Variant:
	var result := []
	var id := WorkerThreadPool.add_task(func() -> void: result.append(job.call()))
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	return result[0]


static func _list_folder(folder: String) -> PackedStringArray:
	var files := PackedStringArray()
	if folder.begins_with("content://"): # pasta do Android: o DirAccess não abre, só o ContentResolver
		var documents := folder + "/document/"
		var uri: Variant = JavaClassWrapper.wrap("android.net.Uri").parse(documents + folder.get_slice("/tree/", 1) + "/children")
		var resolver: Variant = Engine.get_singleton("AndroidRuntime").getApplicationContext().getContentResolver()
		var cursor: Variant = resolver.query(uri, PackedStringArray(["document_id", "_display_name"]), "", PackedStringArray(), "")
		while cursor and cursor.moveToNext():
			if _is_music(str(cursor.getString(1))):
				files.append(documents + str(cursor.getString(0)).uri_encode())
		if cursor:
			cursor.close()
	elif DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if _is_music(file):
				files.append(folder.path_join(file))
	return files


static func _is_music(file: String) -> bool:
	return file.get_extension().to_lower() in ["mp3", "ogg"]


static func _read_user(path: String) -> AudioStream:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > USER_MAX_BYTES:
		return null
	return _decode(file.get_buffer(file.get_length()))


## Decide pelo conteúdo: a extensão pode estar errada.
static func _decode(bytes: PackedByteArray) -> AudioStream:
	if bytes.size() < 4:
		return null
	var stream: AudioStream = null
	if bytes.slice(0, 4).get_string_from_ascii() == "OggS":
		stream = AudioStreamOggVorbis.load_from_buffer(bytes)
	elif bytes.slice(0, 3).get_string_from_ascii() == "ID3" or (bytes[0] == 0xFF and bytes[1] & 0xE0 == 0xE0):
		stream = AudioStreamMP3.load_from_buffer(bytes)
	return stream if stream and stream.get_length() > 0.0 else null


func _pick(list: Array[String], seed_value: int) -> String:
	var valid: Array[String] = []
	for f in list:
		if ResourceLoader.exists(DIR + f):
			valid.append(f)
	if valid.is_empty():
		return ""
	return valid[absi(seed_value) % valid.size()]


func _play(file: String, loop := true) -> void:
	if file == "":
		return
	if file == _current and _players[_active].playing:
		return
	var stream := load(DIR + file) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream = stream.duplicate()
		(stream as AudioStreamOggVorbis).loop = loop
	elif stream is AudioStreamMP3:
		stream = stream.duplicate()
		(stream as AudioStreamMP3).loop = loop
	_current = file
	_start(stream, float(LEVELS.GAIN_DB.get(file, MIX_TRIM_DB)))


func _start(stream: AudioStream, gain_db: float) -> void:
	var old := _players[_active]
	_active = 1 - _active
	var p := _players[_active]
	p.stream = stream
	p.volume_db = -80.0
	p.play()
	if _tween:
		_tween.kill()
	var target_gain := db_to_linear(gain_db)
	var old_gain := db_to_linear(old.volume_db) if old.playing else 0.0
	# Equal-power amplitude curves avoid the deep dip caused by interpolating dB.
	_tween = create_tween()
	_tween.tween_method(_crossfade.bind(p, old, target_gain, old_gain), 0.0, 1.0, FADE)
	_tween.tween_callback(old.stop)


func _crossfade(progress: float, incoming: AudioStreamPlayer, outgoing: AudioStreamPlayer, target_gain: float, old_gain: float) -> void:
	_set_amplitude(incoming, sin(progress * PI * 0.5) * target_gain)
	_set_amplitude(outgoing, cos(progress * PI * 0.5) * old_gain)


func _set_amplitude(player: AudioStreamPlayer, amplitude: float) -> void:
	player.volume_db = linear_to_db(maxf(amplitude, 0.0001))


func _fade_out(fade: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	# Both players may be audible if stop interrupts a crossfade.
	for player in _players:
		if player.playing:
			_tween.parallel().tween_method(_fade_amplitude.bind(player, db_to_linear(player.volume_db)), 0.0, 1.0, fade)
	_tween.chain().tween_callback(func() -> void:
		for player in _players:
			player.stop())


func _fade_amplitude(progress: float, player: AudioStreamPlayer, start_gain: float) -> void:
	_set_amplitude(player, cos(progress * PI * 0.5) * start_gain)
