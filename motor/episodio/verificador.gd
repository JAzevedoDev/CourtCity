class_name Verificador
extends RefCounted
## Lê o guião inteiro antes de começar e diz tudo o que está mal, com a parte e o número da
## linha. Um nome trocado aparece logo aqui, e não a meio de uma gravação.

const CAMPOS := ["personagem", "momento", "vozes", "expressao", "tipo", "fonte", "plano", "leva", "lado", "cenario", "zoom",
	"reaccoes", "gesto", "olha", "antes", "depois", "entra", "interrompe", "voz_off", "volume", "dura", "em", "actores",
	"cortes", "levantar", "agitacao", "mover", "ambiente", "som", "oraculo", "marca", "cartao", "transicao",
	"filtro", "efeitos", "quadro", "ambiente_em"]
const DO_ACTOR := ["expressao", "gesto", "accao", "acena", "olha", "cochicha", "anda", "dura", "ao_chegar",
	"em", "vira", "de_pe", "tomba", "usa", "vista", "de_lado", "segura", "da", "atira", "larga", "agarra"]
const VISTAS := ["frente", "costas", "esquerda", "direita"]

var _erros := PackedStringArray()
var _aqui := ""
var _lingua := ""
var _cenarios := {}
var _bonecos := {}
var _gestos: Dictionary
## A pessoa e as fotografias do ecrã das frases.
var _pessoa := {}


func aprovar(guiao: Dictionary, lingua: String, pasta: String) -> bool:
	_lingua = lingua
	_gestos = Recorte.ler_json((Personagem as Script).resource_path.get_base_dir().path_join("gestos.json"))
	if not guiao.has("partes"):
		_erros.append("Falta \"partes\" no guião.")
	_pessoa = guiao.get("quadro", {})
	_aqui = "quadro"
	for e in Quadro.erros_da_pessoa(_pessoa, pasta):
		_erro(e)
	var nomes := {}
	for parte: Dictionary in guiao.get("partes", []):
		var cenario := str(parte.get("cenario", guiao.get("cenario", "")))
		_aqui = str(parte.get("nome", "?"))
		if nomes.has(_aqui):
			_erro("há duas partes com este nome")
		nomes[_aqui] = true
		var falas: Array = parte.get("falas", [])
		for i in falas.size():
			_aqui = "%s, %d" % [parte.get("nome", "?"), i + 1]
			_ver(falas[i], cenario, pasta)
	_ver_extras(guiao)
	_aqui = "miniatura"
	for e in Miniatura.erros(Serie.dado("miniatura", {}), guiao.get("miniatura", {}), pasta):
		_erro(e)
	for e in _erros:
		push_error(e)
	return _erros.is_empty()


func _ver_extras(guiao: Dictionary) -> void:
	_aqui = "shorts e miniatura"
	var onde: Array = guiao.get("shorts", []).duplicate()
	if guiao.get("miniatura", {}).has("fala"):
		onde.append({"de": guiao.miniatura.fala, "ate": guiao.miniatura.fala})
	for s: Dictionary in onde:
		for ponta: String in ["de", "ate"]:
			var fala := str(s.get(ponta, ""))
			var parte: Array = guiao.partes.filter(func(p: Dictionary) -> bool: return p.nome == fala.get_slice(":", 0))
			if parte.is_empty() or int(fala.get_slice(":", 1)) < 1 or int(fala.get_slice(":", 1)) > parte[0].falas.size():
				_erro("não há a fala \"%s\"" % fala)


func erros() -> PackedStringArray:
	return _erros


func _ver(d: Dictionary, cenario: String, pasta := "") -> void:
	cenario = str(d.get("cenario", cenario))
	for campo: String in d:
		if not campo in CAMPOS:
			_erro("campo desconhecido \"%s\"" % campo)
	var c := _cenario(cenario)
	if c.is_empty():
		return
	if d.has("plano") and d.plano is Dictionary:
		for id: Variant in (d.plano.quem if d.plano.get("quem") is Array else [d.plano.get("quem")]):
			if id != "todos" and not id in c.ids:
				_erro("o plano enquadra %s, que não está no cenário %s" % [id, cenario])
		if not Realizador.TAMANHOS.has(d.plano.get("como", "perto")):
			_erro("tamanho de plano desconhecido \"%s\"; há: %s" % [d.plano.como, ", ".join(PackedStringArray(Realizador.TAMANHOS.keys()))])
	elif d.has("plano") and not c.planos.has(d.plano):
		_erro("o cenário %s não tem o plano \"%s\"" % [cenario, d.plano])
	if d.has("quadro"):
		for e in Quadro.erros(d.quadro, _pessoa, str(d.get("vozes", {}).get(_lingua, {}).get("fala", "")), _lingua):
			_erro(e)
	if d.has("personagem"):
		_ver_fala(d, c, cenario, pasta)
	for id: String in d.get("actores", {}):
		if not id in c.ids:
			_erro("%s não está no cenário %s" % [id, cenario])
			continue
		_ver_actor(id, d.actores[id], c, cenario)
	var movidos: Variant = d.get("mover", [])
	for m: Dictionary in (movidos if movidos is Array else [movidos]):
		if not m.grupo in c.grupos:
			_erro("o cenário %s não tem o grupo \"%s\"" % [cenario, m.grupo])
	var sons: Array = d.get("ambiente", {}).keys()
	for s: Variant in (d.get("som", []) if d.get("som") is Array else [d.get("som")]):
		if s != null:
			sons.append(s.nome if s is Dictionary else s)
	for s: String in sons:
		_ver_som(s)
	for nome: String in d.get("efeitos", {}):
		if not nome in ["chuva", "neve"]:
			_erro("efeito desconhecido \"%s\"" % nome)
	if d.has("transicao"):
		var nome := str(d.transicao.nome if d.transicao is Dictionary else d.transicao)
		if not nome in Transicoes.nomes():
			_erro("transição desconhecida \"%s\"" % nome)
		elif nome == "adereco" and not (d.transicao is Dictionary and Serie.existe("aderecos", str(d.transicao.get("adereco", "")))):
			_erro("a transição \"adereco\" precisa de um adereço que exista")
	if d.has("filtro") and not str(d.filtro) in Transicoes.FILTROS:
		_erro("filtro desconhecido \"%s\"" % d.filtro)
	var onde := cenario
	for corte: Dictionary in d.get("cortes", []):
		if not corte.has("em"):
			_erro("há um corte sem \"em\"")
		onde = str(corte.get("cenario", onde))
		_ver(corte, onde)


func _ver_fala(d: Dictionary, c: Dictionary, cenario: String, pasta: String) -> void:
	var id: String = d.personagem
	if not d.has("vozes") or not d.vozes.has(_lingua):
		_erro("falta a fala em \"%s\"; há: %s" % [_lingua, ", ".join(PackedStringArray(d.get("vozes", {}).keys()))])
	elif d.vozes[_lingua].has("audio") and not ResourceLoader.exists(pasta.path_join(d.vozes[_lingua].audio)):
		push_warning("%s: ainda não há %s; a fala passa sem som" % [_aqui, d.vozes[_lingua].audio])
	if d.get("tipo", "") == "facto" and str(d.get("fonte", "")) == "":
		_erro("uma fala do tipo \"facto\" tem de trazer a \"fonte\"")
	# Quem não está no cenário fala de fora, e isso é permitido.
	if id in c.ids:
		_ver_actor(id, {"expressao": d.get("expressao"), "gesto": d.get("gesto"), "olha": d.get("olha")}, c, cenario)
	elif not d.has("quadro") and not Serie.existe("elenco", id):
		_erro("não há nenhum boneco chamado \"%s\"" % id)


func _ver_actor(id: String, d: Dictionary, c: Dictionary, cenario: String) -> void:
	for campo: String in d:
		if not campo in DO_ACTOR:
			_erro("%s: campo desconhecido \"%s\"" % [id, campo])
	var b := _boneco(id)
	if d.get("expressao") != null and not Cara.expressoes().has(d.expressao):
		_erro("%s: expressão desconhecida \"%s\"" % [id, d.expressao])
	if d.get("gesto") != null and d.gesto != "pose" and not b.get("gestos", {}).has(d.gesto) and not _gestos.has(d.gesto):
		_erro("%s: gesto desconhecido \"%s\"" % [id, d.gesto])
	if d.has("accao") and not b.get("accoes", {}).has(d.accao):
		_erro("%s: acção desconhecida \"%s\"" % [id, d.accao])
	if d.get("usa") and not Serie.existe("aderecos", str(d.usa)):
		_erro("%s: não há o adereço \"%s\"" % [id, d.usa])
	if d.has("vista") and not d.vista in VISTAS:
		_erro("%s: vista desconhecida \"%s\"; há: %s" % [id, d.vista, ", ".join(PackedStringArray(VISTAS))])
	for lado: String in d.get("segura", {}):
		var coisa: Variant = d.segura[lado]
		var nome := str(coisa.get("nome", "") if coisa is Dictionary else coisa if coisa else "")
		if not lado in ["esq", "dir"]:
			_erro("%s: segura-se com \"esq\" ou \"dir\", não com \"%s\"" % [id, lado])
		elif nome != "" and not Serie.existe("aderecos", nome):
			_erro("%s: não há o adereço \"%s\"" % [id, nome])
	for verbo: String in ["da", "atira"]:
		if d.has(verbo):
			var pedido: Dictionary = d[verbo] if d[verbo] is Dictionary else {"a": d[verbo]}
			if pedido.has("a") and not pedido.a in c.ids:
				_erro("%s: \"%s\" aponta para %s, que não está no cenário %s" % [id, verbo, pedido.a, cenario])
			elif not pedido.has("a") and (verbo == "da" or not pedido.has("em")):
				_erro("%s: falta dizer a quem \"%s\"" % [id, verbo])
			if pedido.has("ao_chegar"):
				_ver(pedido.ao_chegar, cenario)
	for alvo: String in ["olha", "cochicha"]:
		if d.get(alvo) != null and d[alvo] != "camara" and not d[alvo] in c.ids:
			_erro("%s: \"%s\" aponta para %s, que não está no cenário %s" % [id, alvo, d[alvo], cenario])
	for lado: String in d.get("em", {}):
		if not c.marcas[id].has(lado):
			_erro("%s não tem marca no lado \"%s\" do cenário %s" % [id, lado, cenario])
	if d.has("ao_chegar"):
		_ver(d.ao_chegar, cenario)


func _ver_som(nome: String) -> void:
	if not ResourceLoader.exists(Serie.ficheiro("sons", nome)):
		# Há músicas que não podem ir para um repositório público: sem o ficheiro, o episódio passa sem ela.
		if nome in Serie.dado("musicas", []):
			push_warning("%s: falta a música %s; passa sem ela" % [_aqui, Serie.ficheiro("sons", nome)])
		else:
			_erro("não há o som \"%s\"" % nome)


func _cenario(nome: String) -> Dictionary:
	if _cenarios.has(nome):
		return _cenarios[nome]
	_cenarios[nome] = {}
	if not Serie.existe("cenarios", nome):
		_erro("não há o cenário \"%s\"" % nome)
		return {}
	var d := Serie.ler("cenarios", nome)
	var marcas := {}
	for a: Dictionary in d.get("actores", []):
		marcas[a.id] = a.marcas
		if not Serie.existe("elenco", a.id):
			_erro("o cenário %s pede o boneco \"%s\", que não existe" % [nome, a.id])
	_cenarios[nome] = {"planos": d.get("planos", {}), "ids": marcas.keys(), "marcas": marcas,
		"grupos": d.get("grupos", []).map(func(g: Dictionary) -> String: return g.nome)}
	return _cenarios[nome]


func _boneco(id: String) -> Dictionary:
	if not _bonecos.has(id):
		_bonecos[id] = Serie.ler("elenco", id)
	return _bonecos[id]


func _erro(texto: String) -> void:
	_erros.append("Guião (%s): %s" % [_aqui, texto])
