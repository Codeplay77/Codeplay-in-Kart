@tool
extends EditorExportPlugin
## Troca secrets/eos.cfg (texto) por secrets/eos.bin (criptografado) no build: quem descompacta
## o APK ou o executável não lê as chaves direto.
## shortcut: a senha está no código (repositório público), então isto só esconde de quem descompacta;
## a proteção de verdade é a política mínima do cliente no portal da Epic.

const NET := preload("res://scripts/autoload/net.gd")


func _get_name() -> String:
	return "CodeplayEosKeys"


func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if path != NET.EOS_CREDENTIALS:
		return
	skip()
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		push_error("Chaves da Epic: não foi possível ler %s" % path)
		return
	var tmp := OS.get_cache_dir().path_join("codeplay_eos_export.bin")
	if cf.save_encrypted_pass(tmp, NET.EOS_PASS) != OK:
		push_error("Chaves da Epic: não foi possível criptografar")
		return
	add_file(NET.EOS_CREDENTIALS_BIN, FileAccess.get_file_as_bytes(tmp), false)
	DirAccess.remove_absolute(tmp)
