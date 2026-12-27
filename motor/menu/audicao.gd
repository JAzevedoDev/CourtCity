class_name Audicao
extends RefCounted
## O volume a que se ouve neste computador: menu, episódio e excertos. Fica em user://, fora do
## projecto, e nunca entra no vídeo gravado, que só depende dos volumes de cada episódio.

const FICHEIRO := "user://audicao.json"
const NORMAL := {"volume": 40.0, "ligado": true}


static func ler() -> Dictionary:
	var lido := Recorte.ler_json(FICHEIRO) if FileAccess.file_exists(FICHEIRO) else {}
	return {
		"volume": clampf(float(lido.get("volume", NORMAL.volume)), 0.0, 100.0),
		"ligado": bool(lido.get("ligado", NORMAL.ligado)),
	}


static func guardar(d: Dictionary) -> void:
	FileAccess.open(FICHEIRO, FileAccess.WRITE).store_string(JSON.stringify(d) + "\n")
	usar(d)


static func usar(d := ler()) -> void:
	if OS.has_feature("movie"):
		return
	AudioServer.set_bus_mute(0, not d.ligado or d.volume <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(d.volume / 100.0, 0.0001)))
