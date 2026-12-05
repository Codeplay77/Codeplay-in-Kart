class_name PostFX
extends CanvasLayer
## Vinheta + aberração cromática + desfoque radial de velocidade/turbo.
## Fica abaixo do HUD (layer 10) para não afetar a interface.

var target: Kart
var _mat: ShaderMaterial
var _boost := 0.0
var _speed := 0.0


func _ready() -> void:
	layer = 1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/fx/post_fx.gdshader")
	rect.material = _mat
	add_child(rect)


func _process(delta: float) -> void:
	if target == null or _mat == null:
		return
	var boost_goal := 1.0 if target.is_boosting() else 0.0
	_boost = lerpf(_boost, boost_goal, 1.0 - exp(-(10.0 if boost_goal > _boost else 4.0) * delta))
	var speed_goal := clampf(absf(target.forward_speed) / maxf(target.max_speed * 1.2, 1.0), 0.0, 1.0)
	_speed = lerpf(_speed, speed_goal * speed_goal, 1.0 - exp(-3.0 * delta))
	_mat.set_shader_parameter("boost", _boost)
	_mat.set_shader_parameter("speed", _speed)
