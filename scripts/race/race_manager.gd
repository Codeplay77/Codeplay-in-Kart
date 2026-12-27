class_name RaceManager
extends Node3D

signal countdown_tick(value: int) # 3, 2, 1, 0 (= VAI!)
signal lap_started(kart: Kart, lap: int)
signal race_finished(results: Array)
signal player_finished(kart: Kart)
signal player_drafted # o vácuo deu impulso ao jogador
signal new_record # o jogador fez a melhor volta no contra o relógio
signal player_scored(victim: Kart) # item do jogador acertou outro kart

const AI_NAMES := ["Nina Turbo", "Rex Pistão", "Duda Faísca", "Caio Drift", "Lia Nitro",
	"Beto Escapamento", "Mel Curva", "Tito Vácuo", "Zoe Ignição", "Gus Rampa"]
# Chance (%) de cada item: a mina segue a mais comum na frente, a orbe no meio e o turbo atrás.
const ITEMS_FRONT := {"mine": 35, "slick": 20, "shield": 20, "orb": 10, "turbo": 10, "shock": 5}
const ITEMS_MID := {"mine": 15, "slick": 10, "shield": 10, "orb": 30, "turbo": 15, "shock": 20}
const ITEMS_BACK := {"mine": 5, "slick": 5, "shield": 10, "orb": 20, "turbo": 40, "shock": 20}
const SHOCK_RADIUS := 11.0
# Vácuo: andar colado atrás de outro kart por DRAFT_TIME dá um impulso curto.
const DRAFT_GAP := Vector2(2.0, 10.0) # metros atrás do outro
const DRAFT_WIDTH := 1.4
const DRAFT_TIME := 1.2

var track: Track
var track_id := ""
var karts: Array[Kart] = []
var player: Kart
var camera: KartCamera
var hud: Node
var laps := 3
var race_time := 0.0
var started := false
var finished_all := false
var _loading := true # até a tela de carregamento sair (ver _end_loading)
var _countdown := 4.0
var _last_tick := 4
var _start_press_time := -1.0
var _player_finished_at := -1.0
var _wrong_way_time := 0.0
var _rng := RandomNumberGenerator.new()
# Multijogador (Net): cada máquina simula o próprio kart; quem hospeda simula a IA e fecha o resultado.
var online := false
var _by_slot: Array[Kart] = [] # vaga do grid -> kart (null se o jogador saiu)
var _waiting_net := false
var _send_t := 0.0
var _net_items := {}
var _item_seq := 0
var _humans_done_at := -1.0
var ghost: Ghost # só no contra o relógio
## O que o jogador fez até cruzar a chegada, para os desafios (Challenges.done).
var stats := {"rivals": 0, "place": 0, "items": 0, "hits": 0, "slips": 0, "purple": 0, "scored": 0, "drafts": 0,
	"mirrored": false, "beat_ghost": false}
var new_challenges: Array[String] = []


func _ready() -> void:
	add_to_group("race_manager")
	_rng.randomize()
	laps = GameState.current_laps()
	track_id = GameState.current_track_id()
	online = Net.is_online() and not Net.slots.is_empty()
	var time_trial := not online and GameState.is_time_trial()
	track = TrackCatalog.instantiate(track_id)
	track.with_items = not time_trial
	add_child(track)

	var ai_count := clampi(GameState.current_ai_count(), 0, 7)
	var cls := GameState.current_class()
	var skill: float = cls.skill
	var roster: Array = GameState.career.get("roster", [])
	var names := AI_NAMES.duplicate()
	names.erase(GameState.player_name())
	names.shuffle()
	if not time_trial: # contra o relógio, a pista é sempre igual
		track.add_puddles(int(Net.settings.get("seed", 0)) if online else _rng.randi())
	var total := Net.slots.size() if online else ai_count + 1
	for i in total:
		var k := Kart.new()
		k.name = "Kart%d" % i
		k.race_index = i
		add_child(k)
		k.add_to_group("karts")
		k.class_speed = cls.speed
		k.dust_color = track.theme.get("dust_color", k.dust_color)
		var is_player := i == total - 1
		if online:
			var slot: Dictionary = Net.slots[i]
			var peer := int(slot.peer)
			k.set_meta("peer", peer)
			k.setup(slot.config, str(slot.name))
			if peer == Net.my_id():
				player = k
				k.controller = PlayerController.new()
			elif peer == 0 and Net.is_host():
				k.controller = AIController.new(track, self, skill * _rng.randf_range(0.97, 1.03), _rng.randi())
			else:
				k.remote = true
				k.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
				k.freeze = true
				k.controller = NetPuppet.new()
		elif is_player:
			k.setup(GameState.player_config, str(GameState.player_config.get("driver_name", "Você")))
			player = k
			k.controller = PlayerController.new()
		else:
			var ai_skill := skill * _rng.randf_range(0.97, 1.03)
			if i < roster.size():
				k.setup(roster[i].config, roster[i].name)
				if roster[i].get("rival", false):
					ai_skill = skill * 1.03 # rival da copa (Story): sempre no topo da faixa da IA
			else:
				k.setup(KartCatalog.random_config(_rng), names[i % names.size()])
			k.controller = AIController.new(track, self, ai_skill, _rng.randi())
		k.place_at(track.get_grid_transform(i))
		k.track_offset = track.get_offset(k.global_position)
		k.race_distance = k.track_offset - track.length if k.track_offset > track.length * 0.5 else k.track_offset
		k.last_safe_offset = k.track_offset
		k.lap = floori(k.race_distance / track.length)
		k.item_used.connect(_on_item_used)
		k.got_hit.connect(_on_kart_hit)
		karts.append(k)
		# Faróis à noite (no celular só o do jogador: cada luz pesa muito na GPU).
		if track.theme.get("kart_lights", false) and (k == player or not Settings.is_mobile()):
			_add_headlight(k, k == player)

	if player == null: # a vaga deste jogador não veio no grid
		Net.leave()
		GameState.goto_scene(Net.LOBBY_SCENE)
		return
	if time_trial:
		ghost = Ghost.new(player.config, track_id, cls.id)
		add_child(ghost)
	stats.rivals = karts.size() - 1
	stats.mirrored = track.mirrored
	for k in karts:
		var engine := EngineAudio.new()
		engine.kart = k
		engine.is_player = k == player
		k.add_child(engine)
	player.wall_hit.connect(func(_k: Kart, impact: float) -> void:
		Sfx.play("crash", randf_range(0.92, 1.05), clampf(-14.0 + impact, -12.0, -2.0))
		camera.shake(clampf(impact / 25.0, 0.15, 0.6))
		InputSetup.rumble(0.3, clampf(impact / 25.0, 0.2, 0.9), 0.22))
	player.boosted.connect(func(_k: Kart) -> void:
		Sfx.play("boost", 1.0, -4.0)
		InputSetup.rumble(0.5, 0.0, 0.3))
	player.drift_level_changed.connect(func(_k: Kart, lvl: int) -> void:
		if lvl == 3:
			stats.purple += 1
		if lvl > 0:
			Sfx.play("drift_level", 1.0 + lvl * 0.12, -6.0)
			InputSetup.rumble(0.25 + lvl * 0.1, 0.0, 0.1))
	player.blocked.connect(func(_k: Kart) -> void:
		Sfx.play("bump", 1.5)
		InputSetup.rumble(0.4, 0.4, 0.2))
	player.slipped.connect(func(_k: Kart) -> void:
		stats.slips += 1
		Sfx.play("screech", randf_range(0.95, 1.1), -4.0)
		InputSetup.rumble(0.4, 0.2, 0.4))
	player.item_used.connect(func(_k: Kart, _i: String) -> void:
		stats.items += 1
		Sfx.play("shoot", 1.0, -4.0))
	lap_started.connect(func(k: Kart, lap: int) -> void:
		if k == player and lap > 1:
			Sfx.play("final_lap" if lap == laps else "lap", 1.0, -3.0 if lap == laps else 0.0))

	camera = KartCamera.new()
	camera.target = player
	add_child(camera)
	camera.current = true
	camera.snap()
	var ambient := AmbientFX.create(str(track.theme.get("id", "")))
	if ambient:
		camera.add_child(ambient)
	if Settings.post_fx_enabled():
		var post := PostFX.new()
		post.target = player
		add_child(post)

	var warmup := ShaderWarmup.run(self, player)
	hud = load("res://scripts/ui/hud.gd").new()
	hud.race = self
	add_child(hud)

	Music.play_race(track_id)
	if online:
		_by_slot = karts.duplicate()
		_waiting_net = not Net.go_received
	_end_loading(warmup)


## A pista já desenha atrás da tela de carregamento: ela sai (e a contagem começa) quando o
## ShaderWarmup termina e a pista já foi desenhada ao menos 10 vezes, ou depois de 8 s. No online,
## só então avisa o anfitrião, que larga quando todos estiverem prontos.
func _end_loading(warmup: Node) -> void:
	var frames := 0
	var t0 := Time.get_ticks_msec()
	while (is_instance_valid(warmup) or frames < 10) and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		frames += 1
	_loading = false
	LoadingScreen.close()
	if online:
		Net.report_loaded()


## O anfitrião confirmou que todos carregaram: começa a contagem.
func net_go() -> void:
	_waiting_net = false


func _physics_process(delta: float) -> void:
	if online:
		_send_states(delta)
		if _waiting_net:
			return
	if _loading:
		return
	if not started:
		_countdown -= delta
		var tick := ceili(_countdown)
		if tick != _last_tick and tick <= 3 and tick > 0:
			_last_tick = tick
			countdown_tick.emit(maxi(tick, 0))
			Sfx.play("beep")
		if _start_press_time < 0.0 and Input.is_action_just_pressed("accelerate"):
			_start_press_time = _countdown
		if _countdown <= 0.0:
			_start_race()
		return
	race_time += delta
	for k in karts:
		_update_progress(k)
	if ghost and not player.finished:
		ghost.tick(player.visual, race_time - _sum(player.lap_times))
	_resolve_kart_contacts()
	_update_drafts(delta)
	_check_stuck(delta)
	_update_places()
	_check_player_extras(delta)
	if online:
		if Net.is_host() and not finished_all:
			_check_online_finish()
		elif Net.is_online() and player.finished and not finished_all and karts.any(func(k: Kart) -> bool:
				return k.get_meta("peer", 0) == 1 and _is_silent(k)):
			Net._on_server_gone() # sem o anfitrião, o resultado nunca chegaria
	elif _player_finished_at > 0.0 and not finished_all:
		var all_done := karts.all(func(k: Kart) -> bool: return k.finished)
		if all_done or race_time - _player_finished_at > 25.0:
			_finish_race()


func _start_race() -> void:
	started = true
	_last_tick = 0
	countdown_tick.emit(0)
	Sfx.play("go")
	for k in karts:
		k.control_enabled = true
	if _start_press_time > 0.0 and _start_press_time < 0.55:
		player.apply_boost(1.2, 0.9)
	for k in karts:
		if k != player and not k.remote and _rng.randf() < 0.4:
			k.apply_boost(0.9, 0.7)


func _update_progress(k: Kart) -> void:
	if k.remote: # volta, distância e chegada vêm da máquina dona do kart
		return
	var off := track.get_offset(k.global_position)
	var d := off - k.track_offset
	if d < -track.length * 0.5:
		d += track.length
	elif d > track.length * 0.5:
		d -= track.length
	k.track_offset = off
	k.race_distance += d
	var reached := floori(k.race_distance / track.length)
	if reached > k.lap and not k.finished:
		if reached >= 1:
			k.lap_times.append(race_time - _sum(k.lap_times))
			if k == player and ghost:
				if ghost.lap_done(k.lap_times[-1]):
					stats.beat_ghost = ghost.had_record
					new_record.emit()
		k.lap = reached
		if reached >= laps:
			k.finished = true
			k.finish_time = race_time
			if k == player:
				_player_finished_at = race_time
				stats.place = karts.filter(func(o: Kart) -> bool: return o.finished).size()
				if not online:
					new_challenges = GameState.complete_challenges(Challenges.done(stats))
				Sfx.play("cheer", 1.0, -8.0)
				player.set_item("") # no piloto automático, não atira em quem ainda corre
				player.controller = AIController.new(track, self, 0.95, 7)
				player_finished.emit(k)
				Music.play_finish(karts.filter(func(o: Kart) -> bool: return o.finished).size(), karts.size())
		else:
			lap_started.emit(k, reached + 1)

	if k.grounded and k.surface == "road":
		k.last_safe_offset = off
	var center := track.sample(off).origin
	var lateral := Vector2(k.global_position.x - center.x, k.global_position.z - center.z).length()
	var outside := lateral > track.road_width * 0.5 + track.wall_distance + 4.0
	var lost := k.global_position.y < center.y - 15.0 or k.global_position.y < track.liquid_y + 0.2 or (outside and k.grounded)
	if lost or (k == player and Input.is_action_just_pressed("respawn") and k.control_enabled):
		k.respawn(track.get_respawn_transform(k.last_safe_offset))
		if k == player:
			camera.snap.call_deferred()


func _resolve_kart_contacts() -> void:
	for i in karts.size():
		var a := karts[i]
		for j in range(i + 1, karts.size()):
			var b := karts[j]
			var d := b.global_position - a.global_position
			if absf(d.y) > 1.3:
				continue
			d.y = 0.0
			var dist := d.length()
			if dist > 2.2 or dist < 0.001:
				continue
			var n := d / dist
			var reach := a.extent_towards(n) + b.extent_towards(-n)
			if dist >= reach:
				continue
			var approach := (a.linear_velocity - b.linear_velocity).dot(n) # > 0: aproximando
			var j_imp := maxf(approach, 0.0) * 1.15 + (reach - dist) * 7.0
			var total := a.mass + b.mass
			a.bump(-n * j_imp * b.mass / total)
			b.bump(n * j_imp * a.mass / total)
			if approach > 3.0 and (a == player or b == player):
				Sfx.play("bump", randf_range(0.9, 1.1), -4.0)
				camera.shake(0.25)
				InputSetup.rumble(0.35, 0.35, 0.12)


func _update_drafts(delta: float) -> void:
	for k in karts:
		if k.remote:
			continue
		var right := k.get_forward().cross(k.ground_normal)
		var tucked := k.forward_speed > 15.0 and not k.is_boosting() and karts.any(func(o: Kart) -> bool:
			var gap := o.race_distance - k.race_distance
			return gap > DRAFT_GAP.x and gap < DRAFT_GAP.y \
				and absf((o.global_position - k.global_position).dot(right)) < DRAFT_WIDTH)
		k.draft = k.draft + delta if tucked else maxf(0.0, k.draft - delta * 2.0)
		if k.draft >= DRAFT_TIME:
			k.draft = 0.0
			k.apply_boost(0.8, 0.4)
			if k == player:
				stats.drafts += 1
				player_drafted.emit()


var _stuck_time := 0.0


func _check_stuck(delta: float) -> void:
	if player.finished or not player.control_enabled or not (player.controller is PlayerController):
		_stuck_time = 0.0
		return
	var trying := player.in_throttle > 0.5 or player.in_brake > 0.5
	if trying and absf(player.forward_speed) < 1.5 and player.linear_velocity.length() < 1.5:
		_stuck_time += delta
	else:
		_stuck_time = maxf(0.0, _stuck_time - delta * 2.0)
	if _stuck_time > 3.0:
		_stuck_time = 0.0
		player.respawn(track.get_respawn_transform(player.last_safe_offset))
		camera.snap.call_deferred()


func _sum(a: Array[float]) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s


func _update_places() -> void:
	var order := karts.duplicate()
	order.sort_custom(func(a: Kart, b: Kart) -> bool:
		if a.finished != b.finished:
			return a.finished
		if a.finished:
			return a.finish_time < b.finish_time
		return a.race_distance > b.race_distance)
	for i in order.size():
		(order[i] as Kart).place = i + 1


func _check_player_extras(delta: float) -> void:
	var tf := track.sample(player.track_offset)
	var going_back := player.linear_velocity.dot(-tf.basis.z) < -4.0
	_wrong_way_time = _wrong_way_time + delta if going_back else 0.0


func is_wrong_way() -> bool:
	return _wrong_way_time > 1.0


func finish_now() -> void:
	if not finished_all:
		_finish_race()


func _finish_race() -> void:
	if online and not Net.is_host():
		return
	finished_all = true
	for k in karts:
		if not k.finished:
			var remaining := laps * track.length - k.race_distance
			var avg := maxf(k.race_distance / maxf(race_time, 1.0), 10.0)
			k.finish_time = race_time + remaining / avg
	var order := karts.duplicate()
	order.sort_custom(func(a: Kart, b: Kart) -> bool: return a.finish_time < b.finish_time)
	var results: Array = []
	for i in order.size():
		var k: Kart = order[i]
		var best := INF
		for t in k.lap_times:
			best = minf(best, t)
		results.append({
			"place": i + 1, "name": k.driver_name, "time": k.finish_time,
			"best_lap": best, "is_player": k == player, "config": k.config, "peer": k.get_meta("peer", 0),
		})
	if online:
		Net.send_results(results) # chega aqui também, em net_results
		return
	if ghost == null: # correr sozinho não conta como resultado de corrida
		GameState.last_results = results
	if GameState.is_career():
		GameState.record_race(results)
		for r: Dictionary in results:
			r["points"] = GameState.career.history[-1].get(r.name, 0)
	race_finished.emit(results)


func roll_item(k: Kart) -> void:
	if k.remote: # quem sorteia é a máquina dona do kart
		return
	k.set_item("rolling")
	if k == player:
		Sfx.play("pickup", 1.0, -3.0)
	var frac := float(k.place - 1) / maxf(karts.size() - 1, 1)
	var table: Dictionary = ITEMS_FRONT if frac < 0.3 else (ITEMS_MID if frac < 0.7 else ITEMS_BACK)
	var total := 0
	for v: int in table.values():
		total += v
	var r := _rng.randi() % total
	var chosen := "turbo"
	for key: String in table:
		r -= int(table[key])
		if r < 0:
			chosen = key
			break
	await get_tree().create_timer(1.1, false).timeout
	if is_instance_valid(k) and k.item == "rolling":
		k.set_item(chosen)
		if k == player:
			Sfx.play("item_ready", 1.0, -3.0)


func _on_item_used(k: Kart, item: String) -> void:
	match item:
		"turbo":
			k.apply_boost(1.6, 1.0)
		"orb":
			var o := OrbProjectile.spawn(self, k)
			_share_item(k, item, o, o.direction)
		"mine":
			var m := MineItem.spawn(self, k)
			_share_item(k, item, m, Vector3.ZERO)
		"slick":
			_share_item(k, item, Puddle.spawn(self, k, track.theme.puddle), Vector3.ZERO)
		"shield":
			k.shield_time = Kart.SHIELD_TIME
		"shock":
			_shockwave(k)
			if online:
				Net.send_item_spawn(k.race_index, item, "", k.global_position, Vector3.ZERO)


## Roda todos os karts em volta de `from`. Multijogador: cada máquina decide só os próprios karts.
func _shockwave(from: Kart) -> void:
	var center := from.global_position
	Effects.shock_ring(self, Transform3D(from._heading_basis(from.ground_normal), center), SHOCK_RADIUS)
	for k in karts:
		if k != from and not k.remote and k.global_position.distance_to(center) < SHOCK_RADIUS:
			k.hit(from)


func _on_kart_hit(k: Kart) -> void:
	if online and not k.remote:
		Net.send_kart_hit(k.race_index, k.last_hit_by.race_index if is_instance_valid(k.last_hit_by) else -1)
	if k == player:
		stats.hits += 1
		camera.shake(0.8)
		Sfx.play("hit")
		InputSetup.rumble(0.6, 1.0, 0.45)
	elif k.last_hit_by == player:
		stats.scored += 1
		player_scored.emit(k)
		Sfx.play("hit", 1.35, -6.0)
		InputSetup.rumble(0.25, 0.4, 0.15)


func player_distance() -> float:
	return player.race_distance if player else 0.0


func kart_ahead(k: Kart, max_dist: float) -> Kart:
	for o in karts:
		if o != k and o.race_distance > k.race_distance and o.race_distance - k.race_distance < max_dist:
			return o
	return null


func kart_behind(k: Kart, max_dist: float) -> Kart:
	for o in karts:
		if o != k and o.race_distance < k.race_distance and k.race_distance - o.race_distance < max_dist:
			return o
	return null


func _add_headlight(k: Kart, is_player: bool) -> void:
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.95, 0.85)
	spot.light_energy = 6.0 if is_player else 3.5
	spot.spot_range = 34.0 if is_player else 20.0
	spot.spot_angle = 32.0
	spot.spot_attenuation = 0.8
	spot.shadow_enabled = false
	spot.position = Vector3(0, 0.6, -1.0)
	spot.rotation_degrees.x = -8.0
	k.visual.add_child(spot)


func restart() -> void:
	GameState.goto_scene(GameState.RACE_SCENE)


func to_menu() -> void:
	if online:
		Net.leave()
		GameState.goto_scene(Net.LOBBY_SCENE)
	elif GameState.is_career():
		GameState.leave_career()
		GameState.goto_scene(GameState.CAREER_SCENE)
	else:
		GameState.goto_scene(GameState.MENU_SCENE)


func continue_career() -> void:
	if GameState.is_last_cup_race():
		GameState.goto_scene(GameState.CUP_RESULTS_SCENE)
	else:
		GameState.next_cup_race()


# --- multijogador ---

func _send_states(delta: float) -> void:
	_send_t -= delta
	if _send_t > 0.0:
		return
	_send_t = 1.0 / 30.0
	var data: Array = []
	for k in karts:
		if not k.remote:
			data.append(NetPuppet.pack(k))
	Net.send_states(data)


func _kart_at(slot: int) -> Kart:
	return _by_slot[slot] if slot >= 0 and slot < _by_slot.size() else null


## O remetente só manda no próprio kart; a IA é do anfitrião (id 1).
func _sent_by_owner(k: Kart, sender: int) -> bool:
	var peer: int = k.get_meta("peer", 0)
	return peer == sender or (peer == 0 and sender == 1)


func net_states(sender: int, data: Array) -> void:
	for s: Variant in data:
		if not (s is Array and (s as Array).size() == NetPuppet.SIZE):
			continue
		var k := _kart_at(int(s[0]))
		if k and k.remote and _sent_by_owner(k, sender):
			(k.controller as NetPuppet).receive(s)


func _share_item(k: Kart, item: String, node: Node3D, dir: Vector3) -> void:
	if not online:
		return
	_item_seq += 1
	var id := "%d:%d" % [Net.my_id(), _item_seq]
	node.set_meta("net_id", id)
	_net_items[id] = node
	Net.send_item_spawn(k.race_index, item, id, node.global_position, dir)


func net_item_spawn(sender: int, slot: int, item: String, id: String, pos: Vector3, dir: Vector3) -> void:
	var k := _kart_at(slot)
	if k == null or not k.remote or not _sent_by_owner(k, sender):
		return
	var node: Node3D
	match item:
		"orb":
			var o := OrbProjectile.spawn(self, k)
			o.direction = dir.normalized() if dir.length() > 0.1 else o.direction
			node = o
		"mine":
			node = MineItem.spawn(self, k)
		"slick":
			node = Puddle.spawn(self, k, track.theme.puddle)
		"shock":
			_shockwave(k)
			return
		_:
			return
	node.global_position = pos
	node.set_meta("net_id", id)
	_net_items[id] = node


## Um item acertou um kart desta máquina: as outras somem com a cópia dele.
func item_spent(id: String, pos: Vector3) -> void:
	_net_items.erase(id)
	Net.send_item_gone(id, pos)


func net_item_gone(id: String, pos: Vector3) -> void:
	var node: Node3D = _net_items.get(id)
	_net_items.erase(id)
	if is_instance_valid(node):
		Effects.burst(self, pos, Color(0.3, 1.0, 0.9) if node is OrbProjectile else Color(1.0, 0.5, 0.1))
		node.queue_free()


func net_kart_hit(sender: int, victim: int, by: int) -> void:
	var k := _kart_at(victim)
	if k and k.remote and _sent_by_owner(k, sender):
		k.shield_time = 0.0
		k.spin_time = 0.0 # o estado pela rede pode ter chegado antes do aviso
		k.hit(_kart_at(by))


func net_peer_left(id: int) -> void:
	for k in karts.duplicate():
		if k.get_meta("peer", 0) == id:
			karts.erase(k)
			_by_slot[k.race_index] = null
			k.queue_free()


func _is_silent(k: Kart) -> bool:
	return k.remote and (k.controller as NetPuppet).is_silent()


## Só o anfitrião: termina quando todos cruzaram, ou 25 s depois do último jogador humano.
## Não espera quem sumiu sem avisar.
func _check_online_finish() -> void:
	var humans := karts.filter(func(k: Kart) -> bool: return k.get_meta("peer", 0) != 0)
	if not humans.all(func(k: Kart) -> bool: return k.finished or _is_silent(k)):
		return
	if _humans_done_at < 0.0:
		_humans_done_at = race_time
	if karts.all(func(k: Kart) -> bool: return k.finished or _is_silent(k)) or race_time - _humans_done_at > 25.0:
		_finish_race()


func net_results(results: Array) -> void:
	finished_all = true
	for r: Dictionary in results:
		r.is_player = int(r.get("peer", 0)) == Net.my_id()
	GameState.last_results = results
	race_finished.emit(results)
