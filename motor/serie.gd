@tool
class_name Serie
extends RefCounted
## Diz ao motor onde está o conteúdo. É o único sítio em que o motor sabe da série, e lê-o
## de um serie.json. Os caminhos são relativos à pasta desse ficheiro. Ver motor/LEIAME.md.

const FICHEIRO := "serie.json"

static var _dados: Dictionary
static var _raiz := "res://"
## Bonecos, adereços e cenários escritos dentro do próprio guião. Passam à frente dos ficheiros.
static var _embutidos := {}


## O episódio escolhido no menu.
static var escolhido := ""


## O episódio a abrir: o do menu ou, à falta dele, o que estiver em "episodio" no serie.json.
static func episodio() -> String:
	return escolhido if escolhido != "" else caminho(str(dado("episodio", "")))


## Usa o serie.json mais próximo: procura na pasta dada e sobe até res://.
static func usar(pasta: String) -> void:
	var p := pasta.trim_suffix("/")
	while p.length() > "res:/".length():
		if FileAccess.file_exists(p.path_join(FICHEIRO)):
			_ler(p)
			return
		p = p.get_base_dir().trim_suffix("/")
	_ler("res://")


static func dado(chave: String, omissao: Variant = null) -> Variant:
	if _dados.is_empty():
		_ler("res://")
	return _dados.get(chave, omissao)


## Pasta de um tipo de conteúdo: "elenco", "aderecos", "cenarios" ou "sons".
static func pasta(tipo: String) -> String:
	return caminho(str(dado(tipo, tipo)))


## Caminho completo de um ficheiro indicado no serie.json.
static func caminho(relativo: String) -> String:
	if _dados.is_empty():
		_ler("res://")
	return relativo if relativo.begins_with("res://") else _raiz.path_join(relativo)


## Lê um boneco, um adereço ou um cenário pelo nome, esteja no guião ou num ficheiro.
static func ler(tipo: String, nome: String) -> Dictionary:
	var dentro: Dictionary = _embutidos.get(tipo, {})
	if dentro.has(nome):
		return dentro[nome]
	return Recorte.ler_json(ficheiro(tipo, nome))


static func existe(tipo: String, nome: String) -> bool:
	return _embutidos.get(tipo, {}).has(nome) or FileAccess.file_exists(ficheiro(tipo, nome))


static func ficheiro(tipo: String, nome: String) -> String:
	return pasta(tipo).path_join("{0}/{0}.json" if tipo == "cenarios" else "{0}.json").format([nome])


static func embutir(guiao: Dictionary) -> void:
	_embutidos = {}
	for tipo: String in ["elenco", "aderecos", "cenarios"]:
		_embutidos[tipo] = guiao.get(tipo, {})


static func _ler(raiz: String) -> void:
	_raiz = raiz
	var f := raiz.path_join(FICHEIRO)
	_dados = Recorte.ler_json(f) if FileAccess.file_exists(f) else {}
	if _dados.is_empty():
		_dados = {"nome": ""}
