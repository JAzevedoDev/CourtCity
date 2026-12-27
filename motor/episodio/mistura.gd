class_name Mistura
extends RefCounted
## O volume de cada episódio, em percentagem, acertado no ecrã de gravar. Fica em volumes.json,
## na pasta do episódio, e vale a ver e a gravar. Soma-se ao "volumes" do serie.json.

const FICHEIRO := "volumes.json"
## 100 é o volume com que o episódio foi feito. A música de fundo fica muito abaixo das vozes.
const NORMAL := {"total": 100.0, "vozes": 100.0, "fundos": 20.0, "sons": 100.0}
const CANAIS := ["Vozes", "Sons", "Fundos"]


static func ler(pasta: String) -> Dictionary:
	var f := pasta.path_join(FICHEIRO)
	var lidos := Recorte.ler_json(f) if FileAccess.file_exists(f) else {}
	var niveis := NORMAL.duplicate()
	for nome: String in NORMAL:
		niveis[nome] = clampf(float(lidos.get(nome, NORMAL[nome])), 0.0, 200.0)
	return niveis


static func guardar(pasta: String, niveis: Dictionary) -> void:
	FileAccess.open(pasta.path_join(FICHEIRO), FileAccess.WRITE).store_string(JSON.stringify(niveis, "\t") + "\n")


## O total entra em cada canal, e não no fim, para o limitador ainda travar o que ficar alto de mais.
static func usar(niveis: Dictionary) -> void:
	var serie: Dictionary = Serie.dado("volumes", {})
	for canal: String in CANAIS:
		var i := AudioServer.get_bus_index(canal)
		if i < 0:
			continue
		var nome := canal.to_lower()
		var parte: float = niveis[nome] * niveis.total / 10000.0
		# Sem valor próprio, os fundos seguem o dos sons.
		var base := float(serie.get(nome, serie.get("sons", 0.0) if nome == "fundos" else 0.0))
		AudioServer.set_bus_mute(i, parte <= 0.0)
		AudioServer.set_bus_volume_db(i, base + linear_to_db(maxf(parte, 0.0001)))
