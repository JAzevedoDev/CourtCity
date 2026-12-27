extends Node
## Passa todos os guiões a correr, sem imagem, e compara com o que se passava antes.
##
##   godot --headless --path . --fixed-fps 24 ferramentas/testes/testes.tscn
##
## Se uma diferença for de propósito, aceita-se o resultado novo:
##   … testes.tscn -- aceitar
## Só um guião:  -- so=E01

## O que se espera de cada guião fica ao pé dele: o do conteúdo sai com a pasta do conteúdo.
const ESPERADO := "res://ferramentas/testes/esperado"
const ESPERADO_DO_CONTEUDO := Serie.CONTEUDO + "/testes/esperado"
const EPISODIO := "res://motor/episodio/episodio.tscn"
## Quantas diferenças se escrevem de cada guião. As outras costumam vir atrás da primeira.
const MOSTRAR := 8

## Apanha os erros do motor e os dos guiões enquanto se corre.
class Ouvinte extends Logger:
	var erros: Array[String] = []

	func _log_error(_funcao: String, ficheiro: String, linha: int, codigo: String, razao: String, _editor: bool, tipo: int, _rasto: Array[ScriptBacktrace]) -> void:
		if tipo != ERROR_TYPE_WARNING:
			erros.append("%s (%s:%d)" % [razao if razao != "" else codigo, ficheiro.get_file(), linha])

var _ouvinte := Ouvinte.new()
var _falhas := 0
var _quadros := 0


func _ready() -> void:
	OS.add_logger(_ouvinte)
	var aceitar := "aceitar" in OS.get_cmdline_user_args()
	var so := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("so="):
			so = arg.trim_prefix("so=")
	await _bonecos()
	for pasta in _guioes("res://"):
		if so == "" or pasta.contains(so):
			await _testar(pasta, aceitar)
	print("\n", "Tudo igual." if _falhas == 0 else "%d testes falharam." % _falhas)
	OS.remove_logger(_ouvinte)
	get_tree().quit(1 if _falhas > 0 else 0)


func _process(_delta: float) -> void:
	_quadros += 1


## Todos os bonecos se montam e sabem todos os gestos, expressões e acções.
func _bonecos() -> void:
	var gestos := Recorte.ler_json("res://motor/personagens/gestos.json").keys()
	var elenco := Serie.pasta("elenco")
	for f in DirAccess.get_files_at(elenco) if DirAccess.dir_exists_absolute(elenco) else PackedStringArray():
		if not f.ends_with(".json"):
			continue
		var p := Personagem.new()
		p.id = f.get_basename()
		add_child(p)
		for g: String in gestos + p.dados.get("gestos", {}).keys():
			if not g.begins_with("_"):
				p.gesto(g)
				await get_tree().process_frame
		for x: String in Cara.expressoes():
			p.mostrar(x)
		p.free()
	_dizer("bonecos: montam-se e mexem-se", _ouvinte.erros)


func _testar(pasta: String, aceitar: bool) -> void:
	var do_conteudo := pasta.begins_with(Serie.CONTEUDO + "/")
	var nome := pasta.trim_prefix(Serie.CONTEUDO + "/" if do_conteudo else "res://").replace("/", "-")
	var esperado := ESPERADO_DO_CONTEUDO if do_conteudo else ESPERADO
	var visto := await _correr(pasta)
	_dizer(nome + ": sem erros", _ouvinte.erros)

	var ficheiro := esperado.path_join(nome + ".json")
	if aceitar or not FileAccess.file_exists(ficheiro):
		DirAccess.make_dir_recursive_absolute(esperado)
		FileAccess.open(ficheiro, FileAccess.WRITE).store_string(JSON.stringify(visto, "\t", false) + "\n")
		print("  guardado     ", nome)
	else:
		_dizer(nome + ": como antes", _comparar(Recorte.ler_json(ficheiro), visto))

	_ouvinte.erros.clear()
	var editor: Array[String] = await load("res://ferramentas/testes/teste_do_editor.gd").new().correr(self, pasta, visto)
	_dizer(nome + ": no editor", editor + _ouvinte.erros)

	# Com os planos todos escolhidos pelo motor também não pode haver erros.
	await _correr(pasta, "", true)
	_dizer(nome + ": realizado pelo motor", _ouvinte.erros)

	# Começar a meio tem de dar o mesmo que ver tudo até ali.
	var falas := visto.keys()
	for parte: float in [0.35, 0.7]:
		var i := int(falas.size() * parte)
		if i == 0:
			continue
		var salto := await _correr(pasta, falas[i])
		var difere: Array[String] = []
		for campo: String in ["cenario", "plano", "actores"]:
			var a: Variant = visto[falas[i]][campo]
			var b: Variant = salto.get(falas[i], {}).get(campo)
			if a is Dictionary and b is Dictionary:
				difere.append_array(_diferencas(falas[i], a, b))
			elif a != b:
				difere.append("%s: %s era %s e passou a %s" % [falas[i], campo, a, b])
		_dizer("%s: a partir de %s" % [nome, falas[i]], difere)


## Corre um guião e devolve como ficou tudo no fim de cada fala.
func _correr(pasta: String, de := "", planos_auto := false) -> Dictionary:
	_ouvinte.erros.clear()
	var visto := {}
	var e: Episodio = load(EPISODIO).instantiate()
	e.pasta = pasta
	e.com_generico = false
	e.fala = de
	e.planos_auto = planos_auto
	e.ate = de
	_quadros = 0
	e.passou.connect(func(onde: String) -> void: visto[onde] = _retrato(e.cenario))
	add_child(e)
	if not e.aprovado:
		_ouvinte.erros.append("o guião não foi aprovado")
	else:
		await e.acabou
	# Só se apaga depois de o episódio sair do sinal.
	await get_tree().process_frame
	e.free()
	return visto


func _retrato(c: Cenario) -> Dictionary:
	var actores := {}
	for id: String in c.actores:
		var p: Personagem = c.actores[id]
		if p.visible:
			var em := c.onde_esta(id)
			var cara := p.expressao if p.expressao != "" else "-"
			for lado: String in ["esq", "dir"]:
				if p.na_mao(lado).nome != str(p.dados.get("bracos", {}).get("segura_" + lado, "")):
					cara += ", na mão %s %s" % [lado, p.na_mao(lado).nome if p.na_mao(lado).nome != "" else "nada"]
			if p.vista != "frente":
				cara += ", " + p.vista
			# A meio de um passeio o sítio depende do instante exacto.
			actores[id] = cara + " a andar" if p.a_andar else "%s em %d, %d, %.1f" % [cara, roundi(em.x), roundi(em.y), em.z]
	return {"tempo": snappedf(_quadros / 24.0, 0.1), "cenario": str(c.name), "plano": c.camara.plano, "actores": actores}


func _comparar(antes: Dictionary, agora: Dictionary) -> Array[String]:
	var difere: Array[String] = []
	for onde: String in antes:
		if not agora.has(onde):
			difere.append("%s: já não passa" % onde)
			continue
		var a: Dictionary = antes[onde]
		var b: Dictionary = agora[onde]
		if absf(float(a.tempo) - float(b.tempo)) > 0.25:
			difere.append("%s: acabava aos %.1f s e acaba aos %.1f s" % [onde, a.tempo, b.tempo])
		for campo: String in ["cenario", "plano"]:
			if a[campo] != b[campo]:
				difere.append("%s: %s era %s e passou a %s" % [onde, campo, a[campo], b[campo]])
		difere.append_array(_diferencas(onde, a.actores, b.actores))
	for onde: String in agora:
		if not antes.has(onde):
			difere.append("%s: é nova" % onde)
	return difere


func _diferencas(onde: String, a: Dictionary, b: Dictionary) -> Array[String]:
	var difere: Array[String] = []
	for id: String in a.merged(b):
		if a.get(id) != b.get(id):
			difere.append("%s: %s era \"%s\" e passou a \"%s\"" % [onde, id, a.get(id, "fora do plano"), b.get(id, "fora do plano")])
	return difere


func _dizer(teste: String, problemas: Array) -> void:
	print("  certo         " if problemas.is_empty() else "  FALHOU        ", teste)
	for i in mini(problemas.size(), MOSTRAR):
		print("      ", problemas[i])
	if problemas.size() > MOSTRAR:
		print("      e mais %d" % (problemas.size() - MOSTRAR))
	if not problemas.is_empty():
		_falhas += 1


func _guioes(pasta: String) -> PackedStringArray:
	var saida := PackedStringArray()
	if FileAccess.file_exists(pasta.path_join("guiao.json")):
		saida.append(pasta)
	for d in DirAccess.get_directories_at(pasta):
		if not d.begins_with("."):
			saida.append_array(_guioes(pasta.path_join(d)))
	return saida
