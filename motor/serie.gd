@tool
class_name Serie
extends RefCounted
## Diz ao motor onde está o conteúdo. É o único sítio em que o motor sabe da série, e lê-o dos
## serie.json. Os caminhos são relativos à pasta de cada ficheiro. Ver motor/LEIAME.md.
##
## Há um serie.json por nível: o do episódio, o do canal e o de assets/, que é comum a todos. Cada um
## só diz o que muda. Um boneco ou um som procura-se pela mesma ordem, e ganha o mais próximo.

const FICHEIRO := "serie.json"
## Tudo o que é da série está aqui dentro. Sem esta pasta, fica o motor sozinho, com o exemplo.
const CONTEUDO := "res://assets"
## Cada pasta aqui dentro é um canal. Sem ela, o conteúdo todo é um canal só.
const CANAIS := CONTEUDO + "/canais"
const TIPOS := ["elenco", "aderecos", "cenarios", "sons"]

## Os serie.json que valem agora, do mais próximo para o mais geral: {"raiz", "dados"}.
static var _niveis: Array[Dictionary] = []
## Bonecos, adereços e cenários escritos dentro do próprio guião. Passam à frente dos ficheiros.
static var _embutidos := {}


## O episódio escolhido no menu.
static var escolhido := ""


## O episódio a abrir: o do menu, o do canal que o assets/serie.json indica ou, à falta deles, o exemplo.
static func episodio() -> String:
	if escolhido != "":
		return escolhido
	var lista := canais()
	var canal := CANAIS.path_join(str(_dados_de(CONTEUDO).get("canal", "")))
	if lista.is_empty():
		return exemplo()
	return primeiro(canal if canal in lista else lista[0])


## O episódio mínimo que vem com o motor.
static func exemplo() -> String:
	return (Serie as Script).resource_path.get_base_dir().path_join("exemplo")


# --- Canais -----------------------------------------------------------------

## As pastas dos canais, por ordem alfabética.
static func canais() -> PackedStringArray:
	var saida := PackedStringArray()
	if DirAccess.dir_exists_absolute(CANAIS):
		for d in DirAccess.get_directories_at(CANAIS):
			if not d.begins_with("."):
				saida.append(CANAIS.path_join(d))
	elif DirAccess.dir_exists_absolute(CONTEUDO):
		saida.append(CONTEUDO)
	return saida


## O nome pode ser um só ou um por língua: {"en": "Legends", "pt-PT": "Lendas"}. Sem língua, é o da principal.
static func nome_do_canal(canal: String, na_lingua := "") -> String:
	var d := _dados_de(canal)
	var nome: Variant = d.get("nome", canal.get_file().capitalize())
	if nome is Dictionary:
		nome = Recorte.da_lingua(nome, na_lingua if na_lingua != "" else _principal(d))
	return str(nome)


## O canal a que pertence uma pasta, ou "" se não for de nenhum.
static func canal_de(pasta: String) -> String:
	for c in canais():
		if pasta.begins_with(c + "/"):
			return c
	return ""


static func episodios(canal: String) -> PackedStringArray:
	return guioes(_pasta_dos_episodios(canal))


## O episódio com que um canal abre: o "episodio" do serie.json dele, ou o primeiro que tiver.
static func primeiro(canal: String) -> String:
	var p := canal.path_join(str(_dados_de(canal).get("episodio", "")))
	if FileAccess.file_exists(p.path_join("guiao.json")):
		return p
	var lista := episodios(canal)
	return exemplo() if lista.is_empty() else lista[0]


## Todos os guiões do projecto, arrumados: {"nome", "guioes"} por canal e, no fim, as experiências.
static func grupos() -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	var resto := Array(guioes("res://"))
	for c in canais():
		var lista := episodios(c)
		if not lista.is_empty():
			saida.append({"nome": nome_do_canal(c), "guioes": lista})
		for p in lista:
			resto.erase(p)
	if not resto.is_empty():
		saida.append({"nome": "Testes e exemplos", "guioes": PackedStringArray(resto)})
	return saida


## Enche uma lista de escolha com os guiões todos, separados por canal. O texto é a pasta.
static func encher(lista: OptionButton, escolhida: String) -> void:
	for g in grupos():
		lista.add_separator(g.nome)
		for p: String in g.guioes:
			lista.add_item(p)
			if p == escolhida:
				lista.select(lista.item_count - 1)


## Um sítio só deste episódio nesta língua, para as gravações: "lendas/en/L01", "tribunal/pt-PT/S01/E01".
## A língua vem antes do episódio, porque cada uma pode ser um canal à parte no YouTube.
static func sitio(pasta: String, na_lingua: String) -> String:
	var canal := canal_de(pasta)
	if canal == "":
		return "outros".path_join(na_lingua).path_join(pasta.get_file())
	var dentro := pasta.trim_prefix(_pasta_dos_episodios(canal) + "/").trim_prefix(canal + "/")
	return ("" if canal == CONTEUDO else canal.get_file()).path_join(na_lingua).path_join(dentro)


static func _pasta_dos_episodios(canal: String) -> String:
	return canal.path_join(str(_dados_de(canal).get("episodios", "episodios"))).simplify_path()


static func guioes(pasta: String) -> PackedStringArray:
	var saida := PackedStringArray()
	if not DirAccess.dir_exists_absolute(pasta):
		return saida
	if FileAccess.file_exists(pasta.path_join("guiao.json")):
		saida.append(pasta)
	for d in DirAccess.get_directories_at(pasta):
		if not d.begins_with("."):
			saida.append_array(guioes(pasta.path_join(d)))
	return saida


# --- Línguas ----------------------------------------------------------------

## A língua principal: a "lingua" do serie.json ou, sem ela, a primeira das "linguas".
static func lingua() -> String:
	if _niveis.is_empty():
		usar(CONTEUDO)
	for n in _niveis:
		if _principal(n.dados, "") != "":
			return _principal(n.dados)
	return "pt-PT"


## As línguas do canal e as que o guião já tiver, com a principal à frente.
static func linguas(guiao: Dictionary) -> Array[String]:
	var saida: Array[String] = []
	var todas: Array = dado("linguas", [])
	for f in _falas(guiao):
		todas = todas + f.vozes.keys()
	for l: String in [lingua()] + todas + guiao.get("titulo", {}).keys():
		if not l in saida and (l in todas or guiao.get("titulo", {}).has(l)):
			saida.append(l)
	return saida


## Quantas falas ainda não têm texto nesta língua.
static func faltam_falas(guiao: Dictionary, na_lingua: String) -> int:
	return _falas(guiao).filter(func(f: Dictionary) -> bool: return not f.vozes.has(na_lingua)).size()


## Quantos títulos, letreiros, cartões e nomes ainda não têm texto nesta língua. Sem ele, aparecem noutra.
static func faltam_letreiros(guiao: Dictionary, na_lingua: String) -> int:
	return _sem_lingua(guiao, na_lingua, linguas(guiao)) - faltam_falas(guiao, na_lingua)


## O guião como se já estivesse todo traduzido: o que falta fica com o texto de outra língua, sem som.
static func completar(guiao: Dictionary, na_lingua: String) -> Dictionary:
	if faltam_falas(guiao, na_lingua) == 0:
		return guiao
	var copia := guiao.duplicate(true)
	for f in _falas(copia):
		if not f.vozes.has(na_lingua) and not f.vozes.is_empty():
			f.vozes[na_lingua] = {"fala": str(Recorte.da_lingua(f.vozes, lingua()).get("fala", ""))}
	return copia


static func _falas(guiao: Dictionary) -> Array:
	var saida := []
	for p: Dictionary in guiao.get("partes", []):
		saida.append_array(p.get("falas", []).filter(func(f: Dictionary) -> bool: return f.has("vozes")))
	return saida


## Um texto por língua é um dicionário em que todas as chaves são línguas.
static func _sem_lingua(em: Variant, na_lingua: String, conhecidas: Array) -> int:
	var n := 0
	if em is Dictionary:
		if not em.is_empty() and em.keys().all(func(k: String) -> bool: return k in conhecidas):
			return 0 if em.has(na_lingua) else 1
		em = em.values()
	if em is Array:
		for v: Variant in em:
			n += _sem_lingua(v, na_lingua, conhecidas)
	return n


static func _principal(dados: Dictionary, omissao := "pt-PT") -> String:
	var lista: Array = dados.get("linguas", [])
	return str(dados.get("lingua", omissao if lista.is_empty() else lista[0]))


# --- Definições e ficheiros ---------------------------------------------------

## Junta os serie.json da pasta dada até res://. Se não houver nenhum, fica o do conteúdo.
static func usar(pasta: String) -> void:
	_niveis = []
	var p := pasta.trim_suffix("/")
	while p.length() > "res:/".length():
		# Um canal vale mesmo sem serie.json: basta a pasta.
		if FileAccess.file_exists(p.path_join(FICHEIRO)) or p.get_base_dir() == CANAIS:
			_niveis.append({"raiz": p, "dados": _dados_de(p)})
		p = p.get_base_dir().trim_suffix("/")
	if _niveis.is_empty():
		_niveis.append({"raiz": CONTEUDO, "dados": _dados_de(CONTEUDO)})


static func dado(chave: String, omissao: Variant = null) -> Variant:
	return _nivel(chave).dados.get(chave, omissao)


## Caminho completo de um ficheiro que o serie.json indica em "chave".
static func caminho(chave: String, relativo: String) -> String:
	return _completo(_nivel(chave).raiz, relativo)


## As pastas de um tipo de conteúdo (ver TIPOS), da mais próxima para a mais geral.
static func pastas(tipo: String) -> PackedStringArray:
	if _niveis.is_empty():
		usar(CONTEUDO)
	var saida := PackedStringArray()
	for n in _niveis:
		var valor: Variant = n.dados.get(tipo, tipo)
		for v: String in (valor if valor is Array else [valor]):
			var p := _completo(n.raiz, v)
			if not p in saida:
				saida.append(p)
	return saida


## Os nomes de tudo o que há de um tipo nas pastas que valem agora.
static func nomes(tipo: String) -> Array:
	var saida := {}
	for p in pastas(tipo):
		if DirAccess.dir_exists_absolute(p):
			for f in DirAccess.get_files_at(p):
				if f.get_extension() == ("ogg" if tipo == "sons" else "json"):
					saida[f.get_basename()] = true
	return saida.keys()


## Lê um boneco, um adereço ou um cenário pelo nome, esteja no guião ou num ficheiro.
static func ler(tipo: String, nome: String) -> Dictionary:
	var dentro: Dictionary = _embutidos.get(tipo, {})
	if dentro.has(nome):
		return dentro[nome]
	return Recorte.ler_json(ficheiro(tipo, nome))


static func existe(tipo: String, nome: String) -> bool:
	return _embutidos.get(tipo, {}).has(nome) or FileAccess.file_exists(ficheiro(tipo, nome))


## O ficheiro com este nome na pasta mais próxima que o tenha. Se nenhuma o tiver, o sítio onde devia estar.
static func ficheiro(tipo: String, nome: String) -> String:
	var modelo: String = {"cenarios": "{0}/{0}.json", "sons": "{0}.ogg"}.get(tipo, "{0}.json")
	var onde := pastas(tipo)
	for p in onde:
		var f := p.path_join(modelo.format([nome]))
		# Num som exportado só existe a versão importada.
		if FileAccess.file_exists(f) or (tipo == "sons" and ResourceLoader.exists(f)):
			return f
	return onde[0].path_join(modelo.format([nome]))


static func embutir(guiao: Dictionary) -> void:
	_embutidos = {}
	for tipo: String in ["elenco", "aderecos", "cenarios"]:
		_embutidos[tipo] = guiao.get(tipo, {})


## O nível mais próximo que fala desta chave.
static func _nivel(chave: String) -> Dictionary:
	if _niveis.is_empty():
		usar(CONTEUDO)
	for n in _niveis:
		if n.dados.has(chave):
			return n
	return _niveis[0]


static func _completo(raiz: String, relativo: String) -> String:
	return relativo if relativo.begins_with("res://") else raiz.path_join(relativo)


static func _dados_de(pasta: String) -> Dictionary:
	var f := pasta.path_join(FICHEIRO)
	return Recorte.ler_json(f) if FileAccess.file_exists(f) else {}
