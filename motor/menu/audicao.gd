class_name Audicao
extends RefCounted
## O volume da música para quem está a ver o episódio neste computador. As vozes e os efeitos não
## mudam. Fica em user://, fora do projecto, e nunca entra no vídeo gravado, nem no excerto do
## ecrã de gravar, que se ouve como vai ficar no vídeo.

const FICHEIRO := "user://audicao.json"
const NORMAL := {"musica": 100.0, "musica_ligada": true}
## Canal dos fundos que são música: a lista "musicas" do serie.json. Passa pelo canal Fundos.
const CANAL := "Musica"


static func ler() -> Dictionary:
	var lido := Recorte.ler_json(FICHEIRO) if FileAccess.file_exists(FICHEIRO) else {}
	return {
		"musica": clampf(float(lido.get("musica", NORMAL.musica)), 0.0, 100.0),
		"musica_ligada": bool(lido.get("musica_ligada", NORMAL.musica_ligada)),
	}


static func guardar(d: Dictionary) -> void:
	FileAccess.open(FICHEIRO, FileAccess.WRITE).store_string(JSON.stringify(d) + "\n")


## "a_ver" é falso quando se grava ou se ouve um excerto: a música fica como no vídeo.
static func usar(a_ver: bool) -> void:
	var d := ler() if a_ver and not OS.has_feature("movie") else {"musica": 100.0, "musica_ligada": true}
	var i := AudioServer.get_bus_index(CANAL)
	AudioServer.set_bus_mute(i, not d.musica_ligada or d.musica <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(d.musica / 100.0, 0.0001)))
