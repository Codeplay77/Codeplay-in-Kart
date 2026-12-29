extends Node
## Multijogador entre amigos. Duas formas de abrir a sala, com o mesmo jogo por cima:
## - Online (Epic Online Services): a sala aparece numa lista e a conexão é P2P pela Epic
##   (ver scripts/net/eos_lobby.gd; só existe se o plugin EOSG e secrets/eos.cfg estiverem no projeto).
## - Por IP (ENet/UDP): rede local, Hamachi, Radmin VPN, ZeroTier ou porta aberta no roteador.
## Cada máquina simula o próprio kart e envia o estado; quem hospeda simula a IA e fecha o resultado.

signal lobby_changed # jogadores ou configurações da sala mudaram
signal joined # o cliente entrou na sala
signal connection_failed(reason: String)
signal peer_left(id: int)

const PORT := 24577
const MAX_PLAYERS := 8
const LOBBY_SCENE := "res://scenes/ui/lobby.tscn"
const JOIN_TIMEOUT := 15.0 # o P2P da Epic pode levar alguns segundos para atravessar o roteador
const LOAD_TIMEOUT := 20.0
## Chaves da Epic (EOS) do lobby online. Fora do git (.gitignore), mas dentro do build
## (include_filter dos presets). Modelo em secrets/eos.example.cfg.
const CHUNK := 1000 # a Epic aceita no máximo ~1170 bytes por pacote P2P
const BIG_RPCS := {&"_register": false, &"_sync_lobby": true, &"_begin_race": true, &"_results": true} # true = só o anfitrião manda
const EOS_CREDENTIALS := "res://secrets/eos.cfg"
const EOS_CREDENTIALS_BIN := "res://secrets/eos.bin" # no build: o .cfg criptografado (addons/codeplay_export)
const EOS_PASS := "cK7-pL4n-Kart-9qZ2-eos" # só embaralha; ver addons/codeplay_export/eos_keys_export.gd

## id -> {"name": String, "config": Dictionary}. O anfitrião é sempre o id 1.
var players := {}
## Escolhidas pelo anfitrião. "ai" = karts da IA além dos jogadores.
var settings := {"track": "sunset_valley", "laps": 3, "class": 1, "ai": 0}
## Grid da corrida atual, na ordem de largada: [{"peer": id (0 = IA), "name", "config"}].
var slots: Array = []
## Motivo da última falha ou desconexão, para o lobby mostrar.
var last_error := ""
## O anfitrião mandou largar (pode chegar antes de a cena da corrida terminar de carregar).
var go_received := false

var _peer: MultiplayerPeer
var _eos: Node # scripts/net/eos_lobby.gd, criado só se o plugin EOSG estiver instalado
var _epic := false # a sala atual é da Epic (e não por IP)
var _in_race := false
var _loaded := {}
var _big := {} # remetente -> pedaços recebidos de uma mensagem grande


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _fail("Não foi possível conectar. Confira o IP e se a sala está aberta."))
	multiplayer.server_disconnected.connect(_on_server_gone)


func is_online() -> bool:
	return _peer != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func is_connecting() -> bool:
	return _peer != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING


func is_host() -> bool:
	return is_online() and multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id() if _peer else 0


## IPv4 desta máquina para passar aos amigos (a do Hamachi costuma começar com 25.).
func local_addresses() -> Array[String]:
	var out: Array[String] = []
	for a: String in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out


## Seção [eos] de EOS_CREDENTIALS_BIN (build) ou EOS_CREDENTIALS (editor); vazio se o arquivo não existe (clone do repositório sem as chaves).
func eos_credentials() -> Dictionary:
	var cf := ConfigFile.new()
	var err := cf.load_encrypted_pass(EOS_CREDENTIALS_BIN, EOS_PASS) if FileAccess.file_exists(EOS_CREDENTIALS_BIN) else cf.load(EOS_CREDENTIALS)
	if err != OK or not cf.has_section("eos"):
		return {}
	var out := {}
	for key: String in cf.get_section_keys("eos"):
		out[key] = cf.get_value("eos", key)
	return out


func host_game(port := PORT) -> Error:
	leave()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		last_error = tr("Não foi possível abrir a porta %d (%s). Outro programa pode estar usando.") % [port, error_string(err)]
		return err
	_start_host(p)
	return OK


## Lobby online da Epic disponível nesta cópia do jogo (plugin instalado e chaves presentes).
func eos_available() -> bool:
	return ClassDB.class_exists("EOSGMultiplayerPeer") and has_node("/root/HLobbies") and not eos_credentials().is_empty()


func is_epic() -> bool:
	return _epic and is_online()


## Cria uma sala online na Epic. Assíncrono: use com await. false = erro em last_error.
func host_online() -> bool:
	leave()
	var e := _eos_lobby()
	if not await e.login_async(GameState.player_name()):
		return _eos_fail(e)
	var rs := GameState.race_settings
	var s := {"track": rs.track, "laps": int(rs.laps), "class": int(rs.class), "ai": 0}
	var p: MultiplayerPeer = await e.host_async(s, GameState.player_name())
	if p == null:
		return _eos_fail(e)
	_start_host(p)
	_epic = true
	return true


## Salas online abertas na mesma versão. Assíncrono: use com await.
func list_online_rooms() -> Array:
	var e := _eos_lobby()
	if not await e.login_async(GameState.player_name()):
		_eos_fail(e)
		return []
	var rooms: Array = await e.list_async()
	if rooms.is_empty() and e.error != "":
		last_error = e.error
		e.error = ""
	return rooms


## Entra numa sala de list_online_rooms(). Assíncrono: use com await.
func join_online(room: Dictionary) -> bool:
	leave()
	var e := _eos_lobby()
	if not await e.login_async(GameState.player_name()):
		return _eos_fail(e)
	var p: MultiplayerPeer = await e.join_async(room)
	if p == null:
		return _eos_fail(e)
	_peer = p
	multiplayer.multiplayer_peer = p
	_epic = true
	last_error = ""
	_join_timeout(p, "A sala não respondeu. Tente de novo ou peça para quem hospeda recriar a sala.")
	return true


func join_game(address: String, port := PORT) -> Error:
	leave()
	address = address.strip_edges()
	if address.is_empty():
		last_error = "Digite o IP de quem criou a sala."
		return ERR_INVALID_PARAMETER
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(address, port)
	if err != OK:
		last_error = tr("Endereço inválido (%s).") % error_string(err)
		return err
	_peer = p
	multiplayer.multiplayer_peer = p
	last_error = ""
	_join_timeout(p, tr("A sala não respondeu. Confira o IP, a porta %d e o firewall de quem hospeda.") % port)
	return OK


func leave() -> void:
	if _peer:
		_peer.close()
	_peer = null
	_epic = false
	if _eos:
		_eos.leave_async() # sai ou fecha a sala da Epic em segundo plano
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players = {}
	slots = []
	_in_race = false
	go_received = false
	_big = {}


## Só o anfitrião. Mescla e avisa todos.
func set_settings(changes: Dictionary) -> void:
	if not is_host():
		return
	settings.merge(changes, true)
	settings.ai = clampi(int(settings.ai), 0, MAX_PLAYERS - players.size())
	_broadcast_lobby()


## Só o anfitrião: monta o grid (IA na frente, jogadores atrás em ordem aleatória) e larga.
func start_race() -> void:
	if not is_host():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var human_names: Array = players.values().map(func(p: Dictionary) -> String: return p.name)
	var names := RaceManager.AI_NAMES.filter(func(n: String) -> bool: return not n in human_names)
	names.shuffle()
	var grid: Array = []
	for i in clampi(int(settings.ai), 0, MAX_PLAYERS - players.size()):
		grid.append({"peer": 0, "name": names[i % names.size()], "config": KartCatalog.random_config(rng)})
	var ids := players.keys()
	ids.shuffle()
	for id: int in ids:
		grid.append({"peer": id, "name": players[id].name, "config": players[id].config})
	_loaded = {}
	settings.seed = rng.randi() # manchas da pista iguais para todos
	_send_big(&"_begin_race", [grid, settings], true)
	get_tree().create_timer(LOAD_TIMEOUT).timeout.connect(func() -> void:
		if _in_race and not go_received and is_host():
			_go.rpc())


## Chamado pela corrida quando a cena terminou de carregar.
func report_loaded() -> void:
	if is_host():
		_mark_loaded(1)
	elif is_online():
		_loaded_rpc.rpc_id(1)


## Só o anfitrião: todos voltam ao lobby com a mesma sala.
func return_to_lobby() -> void:
	if is_host():
		_to_lobby.rpc()


# --- corrida: a cena chama estes; o Net entrega para a RaceManager das outras máquinas ---

func send_states(data: Array) -> void:
	if not is_online(): # a conexão caiu e o aviso ainda não chegou à corrida
		return
	for st: Array in data: # um kart por pacote, para caber no limite da Epic
		_states.rpc([st])


func send_item_spawn(slot: int, item: String, net_id: String, pos: Vector3, dir: Vector3) -> void:
	_item_spawn.rpc(slot, item, net_id, pos, dir)


func send_item_gone(net_id: String, pos: Vector3) -> void:
	_item_gone.rpc(net_id, pos)


func send_kart_hit(victim: int, by: int) -> void:
	_kart_hit.rpc(victim, by)


func send_results(results: Array) -> void:
	_send_big(&"_results", [results], true)


# --- RPCs ---

func _register(info: Dictionary, version: String) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	var reason := "" # vai em português e sem números: a tela de quem recebe traduz
	if version != _version():
		reason = "Versões diferentes: atualize o jogo para a mesma versão da sala."
	elif _in_race:
		reason = "A corrida já começou. Tente de novo quando a sala voltar ao lobby."
	elif players.size() >= MAX_PLAYERS:
		reason = "A sala está cheia."
	if reason != "":
		_rejected.rpc_id(id, reason)
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			if _peer and id in multiplayer.get_peers():
				_peer.disconnect_peer(id))
		return
	players[id] = _sanitize(info)
	settings.ai = clampi(int(settings.ai), 0, MAX_PLAYERS - players.size())
	_broadcast_lobby()


@rpc("authority", "call_remote", "reliable")
func _rejected(reason: String) -> void:
	_fail(reason)


func _sync_lobby(p: Dictionary, s: Dictionary) -> void:
	var first := not players.has(my_id())
	players = p
	settings = s
	if first and players.has(my_id()):
		joined.emit()
	lobby_changed.emit()


func _begin_race(grid: Array, s: Dictionary) -> void:
	slots = grid
	settings = s
	_in_race = true
	go_received = false
	_advertise()
	GameState.leave_career()
	var rs := GameState.race_settings
	rs.track = str(s.track) if TrackCatalog.exists(str(s.track)) else "sunset_valley"
	rs.laps = clampi(int(s.laps), 1, 5)
	rs.class = clampi(int(s["class"]), 0, TrackCatalog.CLASSES.size() - 1)
	GameState.goto_scene(GameState.RACE_SCENE)


@rpc("any_peer", "call_remote", "reliable")
func _loaded_rpc() -> void:
	if is_host():
		_mark_loaded(multiplayer.get_remote_sender_id())


@rpc("authority", "call_local", "reliable")
func _go() -> void:
	go_received = true
	var race := _race()
	if race:
		race.net_go()


@rpc("authority", "call_local", "reliable")
func _to_lobby() -> void:
	_in_race = false
	slots = []
	_advertise()
	GameState.goto_scene(LOBBY_SCENE)


@rpc("any_peer", "call_remote", "unreliable") # a Epic não tem "unreliable_ordered"
func _states(data: Array) -> void:
	var race := _race()
	if race:
		race.net_states(multiplayer.get_remote_sender_id(), data)


@rpc("any_peer", "call_remote", "reliable")
func _item_spawn(slot: int, item: String, net_id: String, pos: Vector3, dir: Vector3) -> void:
	var race := _race()
	if race:
		race.net_item_spawn(multiplayer.get_remote_sender_id(), slot, item, net_id, pos, dir)


@rpc("any_peer", "call_remote", "reliable")
func _item_gone(net_id: String, pos: Vector3) -> void:
	var race := _race()
	if race:
		race.net_item_gone(net_id, pos)


@rpc("any_peer", "call_remote", "reliable")
func _kart_hit(victim: int, by: int) -> void:
	var race := _race()
	if race:
		race.net_kart_hit(multiplayer.get_remote_sender_id(), victim, by)


func _results(results: Array) -> void:
	var race := _race()
	if race:
		race.net_results(results)


## Mensagens grandes (lobby, grid, resultados) vão comprimidas e em pedaços pelo canal confiável,
## que entrega em ordem. to = 0: todos; local: roda aqui também (como call_local).
func _send_big(method: StringName, args: Array, local := false, to := 0) -> void:
	var data := var_to_bytes(args).compress(FileAccess.COMPRESSION_DEFLATE)
	for i in range(0, data.size(), CHUNK):
		var last := i + CHUNK >= data.size()
		if to:
			_chunk.rpc_id(to, method, data.slice(i, i + CHUNK), last)
		else:
			_chunk.rpc(method, data.slice(i, i + CHUNK), last)
	if local:
		callv(method, args)


@rpc("any_peer", "call_remote", "reliable")
func _chunk(method: StringName, part: PackedByteArray, last: bool) -> void:
	var from := multiplayer.get_remote_sender_id()
	var buf: PackedByteArray = _big.get(from, PackedByteArray()) + part
	_big.erase(from)
	if buf.size() > 1 << 20:
		return
	if not last:
		_big[from] = buf
		return
	if not BIG_RPCS.has(method) or (BIG_RPCS[method] and from != 1):
		return
	var args: Variant = bytes_to_var(buf.decompress_dynamic(1 << 22, FileAccess.COMPRESSION_DEFLATE)) # sem objetos
	if args is Array and (args as Array).size() == get_method_argument_count(method):
		callv(method, args)


# --- internos ---

func _race() -> RaceManager:
	return get_tree().get_first_node_in_group("race_manager") as RaceManager


func _me() -> Dictionary:
	return {"name": GameState.player_name(), "config": GameState.player_config.duplicate()}


func game_version() -> String:
	return _version()


func _version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


## Dados vindos de outra máquina: só aceita chaves e tipos conhecidos e peças que existem.
func _sanitize(info: Variant) -> Dictionary:
	var d: Dictionary = info if info is Dictionary else {}
	var cfg := KartCatalog.default_config()
	var raw: Dictionary = d.get("config", {}) if d.get("config", {}) is Dictionary else {}
	for k: String in cfg:
		var v: Variant = raw.get(k)
		if typeof(v) == typeof(cfg[k]):
			cfg[k] = v
	for kind: String in ["body", "wheels", "spoiler"]:
		if not KartCatalog.catalog(kind).has(cfg[kind]):
			cfg[kind] = KartCatalog.default_config()[kind]
	var name := str(d.get("name", "Piloto")).strip_edges().left(20)
	if name.is_empty():
		name = "Piloto"
	var base := name
	var n := 2
	while players.values().any(func(p: Dictionary) -> bool: return p.name == name):
		name = "%s %d" % [base, n]
		n += 1
	cfg.driver_name = name
	return {"name": name, "config": cfg}


func _broadcast_lobby() -> void:
	_send_big(&"_sync_lobby", [players, settings])
	lobby_changed.emit()
	_advertise()


## Sala da Epic: atualiza o que aparece na lista (pista, jogadores, se está correndo).
func _advertise() -> void:
	if _epic and _eos and is_host():
		_eos.advertise_async(settings, GameState.player_name(), _in_race, players.size())


func _start_host(p: MultiplayerPeer) -> void:
	_peer = p
	multiplayer.multiplayer_peer = p
	players = {1: _me()}
	var rs := GameState.race_settings
	settings = {"track": rs.track, "laps": int(rs.laps), "class": int(rs.class), "ai": 0}
	last_error = ""
	lobby_changed.emit()


func _join_timeout(p: MultiplayerPeer, reason: String) -> void:
	get_tree().create_timer(JOIN_TIMEOUT).timeout.connect(func() -> void:
		if _peer == p and not players.has(my_id()):
			_fail(reason))


func _eos_lobby() -> Node:
	if _eos == null:
		_eos = load("res://scripts/net/eos_lobby.gd").new()
		add_child(_eos)
	return _eos


func _eos_fail(e: Node) -> bool:
	last_error = e.error
	e.error = ""
	connection_failed.emit(last_error)
	return false


func _mark_loaded(id: int) -> void:
	_loaded[id] = true
	if not go_received and players.keys().all(func(p: int) -> bool: return _loaded.has(p)):
		_go.rpc()


func _on_connected() -> void:
	_send_big(&"_register", [_me(), _version()], false, 1)


func _on_peer_connected(_id: int) -> void:
	pass # o cliente se apresenta com _register


func _on_peer_disconnected(id: int) -> void:
	_big.erase(id)
	peer_left.emit(id)
	var race := _race()
	if race:
		race.net_peer_left(id)
	if is_host():
		players.erase(id)
		_loaded.erase(id)
		settings.ai = clampi(int(settings.ai), 0, MAX_PLAYERS - players.size())
		_broadcast_lobby()
		if _in_race and not go_received and players.keys().all(func(p: int) -> bool: return _loaded.has(p)):
			_go.rpc()


func _on_server_gone() -> void:
	_fail("Quem hospedava saiu ou a conexão caiu.")


func _fail(reason: String) -> void:
	var was_racing := _in_race
	leave()
	last_error = reason
	connection_failed.emit(reason)
	if was_racing or get_tree().current_scene is RaceManager:
		GameState.goto_scene(LOBBY_SCENE)
