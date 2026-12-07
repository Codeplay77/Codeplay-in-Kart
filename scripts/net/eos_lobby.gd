extends Node
## Lobby online pela Epic (EOS): login anônimo por Device ID, sala da Epic e conexão P2P
## (atravessa o roteador; se não der, a Epic faz o relay). Sem class_name de propósito:
## só o Net carrega este script, e só quando o plugin EOSG (fora do git) está instalado.

const SOCKET := "CodeplayKart" # igual para todos os jogadores (1 a 32 letras e números)

var lobby: HLobby
var error := ""
var _platform_ok := false
var _logged_in := false


## Inicia a plataforma e entra anonimamente. Retorna false e preenche `error` se falhar.
func login_async(display_name: String) -> bool:
	if _logged_in:
		return true
	var c: Dictionary = Net.eos_credentials()
	if c.is_empty():
		error = "Chaves da Epic não encontradas (secrets/eos.cfg)."
		return false
	if not _platform_ok:
		var creds := HCredentials.new()
		creds.product_name = str(c.get("product_name", "Codeplay in Kart"))
		creds.product_version = Net.game_version()
		creds.product_id = str(c.product_id)
		creds.sandbox_id = str(c.sandbox_id)
		creds.deployment_id = str(c.deployment_id)
		creds.client_id = str(c.client_id)
		creds.client_secret = str(c.client_secret)
		_platform_ok = await HPlatform.setup_eos_async(creds)
		if not _platform_ok:
			error = "Não foi possível iniciar os serviços da Epic."
			return false
		HLobbies.presence_enabled = false # sem integração com a presença da conta Epic
	_logged_in = await HAuth.login_anonymous_async(display_name.left(32))
	if not _logged_in:
		error = "Não foi possível entrar nos serviços da Epic. Confira a internet."
	return _logged_in


## Cria a sala da Epic e o peer P2P do anfitrião. Retorna o peer ou null.
func host_async(settings: Dictionary, host_name: String) -> MultiplayerPeer:
	await leave_async()
	var opts := EOS.Lobby.CreateLobbyOptions.new()
	opts.max_lobby_members = Net.MAX_PLAYERS
	opts.permission_level = EOS.Lobby.LobbyPermissionLevel.PublicAdvertised
	opts.bucket_id = _bucket()
	opts.presence_enabled = false
	opts.allow_invites = false
	opts.disable_host_migration = true # sem o anfitrião não há corrida
	lobby = await HLobbies.create_lobby_async(opts)
	if lobby == null:
		error = "A Epic não conseguiu criar a sala. Tente de novo."
		return null
	await advertise_async(settings, host_name, false, 1)
	var peer := EOSGMultiplayerPeer.new()
	if peer.create_server(SOCKET) != OK:
		error = "Não foi possível abrir a conexão P2P."
		await leave_async()
		return null
	peer.set_auto_accept_connection_requests(true)
	return peer


## Só o anfitrião: o que aparece na lista de salas dos outros.
func advertise_async(settings: Dictionary, host_name: String, racing: bool, players: int) -> void:
	if lobby == null or not lobby.is_owner():
		return
	lobby.add_attribute("host", host_name)
	lobby.add_attribute("track", str(settings.track))
	lobby.add_attribute("laps", int(settings.laps))
	lobby.add_attribute("racing", racing)
	lobby.add_attribute("players", players)
	await lobby.update_async()


## Salas abertas na mesma versão do jogo: [{host, track, laps, players, racing, ref}].
func list_async() -> Array:
	var found: Variant = await HLobbies.search_by_bucket_id_async(_bucket())
	var out: Array = []
	if not found is Array:
		error = "Não foi possível buscar as salas."
		return out
	for l: HLobby in found:
		out.append({
			"host": str(_attr(l, "host", "?")), "track": str(_attr(l, "track", "")),
			"laps": int(_attr(l, "laps", 3)), "players": int(_attr(l, "players", 1)),
			"racing": bool(_attr(l, "racing", false)), "ref": l,
		})
	return out


## Entra na sala e conecta no anfitrião por P2P. Retorna o peer ou null.
func join_async(room: Dictionary) -> MultiplayerPeer:
	await leave_async()
	lobby = await HLobbies.join_async(room.ref)
	if lobby == null:
		error = "A sala fechou ou está cheia."
		return null
	var peer := EOSGMultiplayerPeer.new()
	if peer.create_client(SOCKET, lobby.owner_product_user_id) != OK:
		error = "Não foi possível conectar ao anfitrião."
		await leave_async()
		return null
	return peer


func leave_async() -> void:
	if lobby == null:
		return
	var l := lobby
	lobby = null
	if l.is_owner():
		await l.destroy_async()
	else:
		await l.leave_async()


func _bucket() -> String:
	return "codeplayinkart:%s" % Net.game_version() # só lista salas da mesma versão


func _attr(l: HLobby, key: String, default: Variant) -> Variant:
	for a: Dictionary in l.attributes: # a Epic não diferencia maiúsculas nas chaves
		if str(a.get("key", "")).to_lower() == key:
			return a.get("value", default)
	return default
