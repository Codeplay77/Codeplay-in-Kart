class_name NetPuppet
extends RefCounted
## Controlador de um kart simulado em outra máquina: só reproduz o último estado recebido
## (o kart fica congelado, sem física local), prevendo o movimento entre um pacote e outro.

const SIZE := 22
const SILENT_TIME := 8.0 # a conexão em si pode levar 30 s ou mais para cair

var _s: Array = []
var _age := 0.0 # segundos desde o último pacote


## Estado que o dono do kart envia ~30 vezes por segundo.
static func pack(k: Kart) -> Array:
	return [k.race_index, k.global_position, k.linear_velocity, k.yaw, k.ground_normal, k.grounded, k.surface,
		k.forward_speed, k.in_steer, k.rev_throttle, k.drift_dir, k.drift_level, k.boost_time, k.boost_power,
		k.spin_time, k.item, k.race_distance, k.lap, k.finished, k.finish_time, k.lap_times, k.shield_time]


func receive(s: Array) -> void:
	if s.size() == SIZE and s[1] is Vector3 and s[2] is Vector3 and s[20] is Array:
		_s = s
		_age = 0.0


## O dono do kart parou de mandar notícias: app fechado à força, em segundo plano ou sem rede.
func is_silent() -> bool:
	return _age > SILENT_TIME


func update(k: Kart, delta: float) -> void:
	_age += delta
	if _s.is_empty():
		return
	var vel: Vector3 = _s[2]
	var target: Vector3 = (_s[1] as Vector3) + vel * minf(_age, 0.25)
	if k.global_position.distance_to(target) > 8.0: # reapareceu ou o pacote atrasou demais
		k.global_position = target
		k.reset_physics_interpolation()
	else:
		k.global_position = k.global_position.lerp(target, 1.0 - exp(-18.0 * delta))
	k.linear_velocity = vel # usada no empurrão entre karts
	k.yaw = lerp_angle(k.yaw, float(_s[3]), 1.0 - exp(-18.0 * delta))
	k.ground_normal = _s[4]
	k.grounded = bool(_s[5])
	k.surface = str(_s[6])
	k.forward_speed = float(_s[7])
	k.in_steer = float(_s[8])
	k.in_throttle = float(_s[9])
	k.drift_dir = int(_s[10])
	k.drift_level = int(_s[11])
	k.boost_time = float(_s[12])
	k.boost_power = float(_s[13])
	k.spin_time = float(_s[14])
	if k.item != str(_s[15]):
		k.set_item(str(_s[15]))
	k.race_distance = float(_s[16])
	k.lap = int(_s[17])
	k.finished = bool(_s[18])
	k.finish_time = float(_s[19])
	k.lap_times.assign(_s[20])
	k.shield_time = maxf(0.0, float(_s[21]) - _age)
