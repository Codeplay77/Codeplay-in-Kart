class_name Ghost
extends Node3D
## Fantasma do contra o relógio: grava a volta do jogador e reproduz a melhor já feita
## (uma por pista e classe, em user://fantasmas). Não tem física nem colisão.

const RATE := 15.0 # amostras por segundo; entre uma e outra, interpola
const DIR := "user://fantasmas/"

var best_time := INF
var had_record := false # já existia um recorde antes desta corrida
var _path := ""
var _pos := PackedVector3Array()
var _rot := PackedVector4Array()
var _rec_pos := PackedVector3Array()
var _rec_rot := PackedVector4Array()


func _init(config: Dictionary, track_id: String, class_id: String) -> void:
	_path = path_for(track_id, class_id)
	var best := load_best(_path)
	if not best.is_empty():
		had_record = true
		best_time = best.time
		_pos = best.pos
		_rot = best.rot
	var visual := KartVisual.new()
	visual.build(config)
	visual.merge_materials()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/fx/glow_shell.gdshader")
	mat.set_shader_parameter("color", Color(0.35, 0.7, 1.0))
	mat.set_shader_parameter("energy", 0.9)
	mat.set_shader_parameter("power", 1.4)
	mat.set_shader_parameter("flicker", 0.0)
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	visible = false


static func path_for(track_id: String, class_id: String) -> String:
	return DIR + "%s_%s.dat" % [track_id, class_id]


## {time, pos, rot} do arquivo, ou {} se não existe ou está corrompido.
static func load_best(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = f.get_var()
	if d is Dictionary and d.get("time") is float and d.get("pos") is PackedVector3Array \
			and d.get("rot") is PackedVector4Array and d.pos.size() == d.rot.size():
		return d
	return {}


## Grava e move. `t`: segundos desde o começo da volta atual.
func tick(visual: Node3D, t: float) -> void:
	while _rec_pos.size() <= t * RATE:
		var q := visual.global_basis.get_rotation_quaternion()
		_rec_pos.append(visual.global_position)
		_rec_rot.append(Vector4(q.x, q.y, q.z, q.w))
	var i := int(t * RATE)
	var was_visible := visible
	visible = i + 1 < _pos.size()
	if not visible:
		return
	var f := t * RATE - i
	global_position = _pos[i].lerp(_pos[i + 1], f)
	quaternion = _quat(_rot[i]).slerp(_quat(_rot[i + 1]), f)
	if not was_visible or i == 0: # recomeçou: não arrasta do fim da volta até a largada
		reset_physics_interpolation()


## Fim da volta. Devolve true se foi recorde (e salva).
func lap_done(time: float) -> bool:
	var record := time < best_time
	if record:
		best_time = time
		_pos = _rec_pos.duplicate()
		_rot = _rec_rot.duplicate()
		DirAccess.make_dir_recursive_absolute(DIR)
		var f := FileAccess.open(_path, FileAccess.WRITE)
		if f:
			f.store_var({"time": time, "pos": _pos, "rot": _rot})
		else:
			push_warning("Não foi possível salvar o fantasma: %s" % error_string(FileAccess.get_open_error()))
	_rec_pos.clear()
	_rec_rot.clear()
	return record


static func _quat(v: Vector4) -> Quaternion:
	return Quaternion(v.x, v.y, v.z, v.w).normalized()
