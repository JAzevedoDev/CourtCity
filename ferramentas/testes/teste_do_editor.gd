extends RefCounted
## Experimenta o editor sem imagem: cada operação tem de mudar só o que diz, e desfazer tem de
## repor o ficheiro letra por letra.

const EDITOR := "res://motor/editor/editor.tscn"
const RASCUNHO := "user://teste_do_editor"

var problemas: Array[String] = []


## tempos: o que cada fala demorou ao passar, para comparar com a linha do tempo.
func correr(pai: Node, pasta: String, tempos: Dictionary) -> Array[String]:
	_texto(FileAccess.get_file_as_string(pasta.path_join("guiao.json")))
	var e: EditorDoGuiao = load(EDITOR).instantiate()
	pai.add_child(e)
	e.abrir(pasta)
	while not e._por_medir.is_empty():
		e._medir_uma()
	_tempos(e, tempos)
	_operacoes(e)
	_guardar(e, pasta)
	await pai.get_tree().process_frame
	e.free()
	pai.get_tree().paused = false
	pai.get_tree().auto_accept_quit = true
	return problemas


func _texto(t: String) -> void:
	var antes: Dictionary = JSON.parse_string(t)
	for p: int in antes.partes.size():
		for f: int in antes.partes[p].falas.size():
			var c := ["partes", p, "falas", f]
			_igual("ler %d:%d" % [p, f], JSON.parse_string(TextoJson.ler(t, c)), antes.partes[p].falas[f])
	var c := ["partes", 0, "falas", 0]
	var com := TextoJson.por(t, c + ["leva"], 0.25)
	var devia := antes.duplicate(true)
	devia.partes[0].falas[0]["leva"] = 0.25
	_igual("acrescentar um campo", JSON.parse_string(com), devia)
	_igual("tirar o campo que se acrescentou", TextoJson.tirar(com, c + ["leva"]), t)
	for campo: String in antes.partes[0].falas[0]:
		devia = antes.duplicate(true)
		devia.partes[0].falas[0].erase(campo)
		_igual("tirar " + campo, JSON.parse_string(TextoJson.tirar(t, c + [campo])), devia)
	var dificil := {"a": "aspas \" e } e \\", "b": [1, 2.5, {"c": null}], "d": true, "vazio": {}, "nada": []}
	_igual("escrever e ler", JSON.parse_string(TextoJson.escrever(dificil)), JSON.parse_string(JSON.stringify(dificil)))
	_igual("aspas e chavetas dentro de um texto", TextoJson.ler(TextoJson.escrever(dificil), ["d"]), "true")
	_igual("juntar a uma lista vazia", TextoJson.por(TextoJson.escrever(dificil), ["nada", 0], 7).contains("\"nada\": [7]"), true)


func _tempos(e: EditorDoGuiao, tempos: Dictionary) -> void:
	var antes := 0.0
	for p: int in e.guiao.partes.size():
		e.escolher(p, 0)
		while not e._por_medir.is_empty():
			e._medir_uma()
		for i: int in e.falas().size():
			var onde: String = e._nome(p, i)
			if not tempos.has(onde):
				continue
			var demorou: float = tempos[onde].tempo - antes
			antes = tempos[onde].tempo
			if i + 1 < e.falas().size():
				var mostra: float = e._linha.falas[i + 1].entra_em - e._linha.falas[i].entra_em
				if absf(mostra - demorou) > 0.3:
					problemas.append("%s: na linha do tempo dura %.1f s e a passar dura %.1f s" % [onde, mostra, demorou])


func _operacoes(e: EditorDoGuiao) -> void:
	var original := e.texto
	var shorts: Array = e.guiao.get("shorts", []).duplicate(true)
	var p := 0
	if not shorts.is_empty():
		p = e.guiao.partes.map(func(x: Dictionary) -> String: return x.nome).find(shorts[0].de.get_slice(":", 0))
	e.escolher(p, 0)
	var n := e.falas().size()
	var feitas := 0
	for passo: Array in [
			["juntar uma fala", func() -> void: e.juntar(true), n + 1],
			["juntar um momento", func() -> void: e.juntar(false), n + 2],
			["duplicar", e.copiar, n + 3],
			["trocar com a seguinte", e.trocar.bind(1), n + 3],
			["juntar um corte", e.juntar_corte, n + 3],
			["juntar outro corte", e.juntar_corte, n + 3],
			["mudar um campo", func() -> void: e.por("dura", 3.0), n + 3],
			["apagar um corte", e.apagar, n + 3],
			["apagar", func() -> void:
				e.corte = -1
				e.apagar(), n + 2]]:
		var era := e.texto
		(passo[1] as Callable).call()
		if e.texto == era:
			problemas.append("%s: não mudou nada" % passo[0])
		else:
			feitas += 1
		_igual(passo[0] + ": número de falas", e.falas().size(), passo[2])
		if e._aviso.visible:
			problemas.append("%s: %s" % [passo[0], e._aviso.text])
	# Um Short continua a apontar para a mesma fala, que agora tem outro número.
	if not shorts.is_empty():
		var antigo: Dictionary = JSON.parse_string(original)
		var i := int(shorts[0].de.get_slice(":", 1)) - 1
		var agora := int(str(e.guiao.shorts[0].de).get_slice(":", 1)) - 1
		_igual("o Short segue a sua fala", e.falas()[agora], antigo.partes[p].falas[i])
	var era := e.texto
	e._refazer()
	e._aplicar_json()
	_igual("aplicar o JSON sem o mudar", e.texto == era, true)
	for i in feitas:
		e.desfazer()
	_igual("desfazer tudo", e.texto == original, true)
	e.escolher(p, 1)
	var f: Dictionary = e._linha.falas[1]
	var a: Dictionary = e._linha.falas[0]
	e._mexeu_na_linha(1, -1, "inicio", a.de + a.dura - 0.3)
	_igual("arrastar para cima da anterior", e.falas()[1].get("entra"), -0.3)
	e._mexeu_na_linha(1, -1, "inicio", a.de + a.dura + a.pausa + 1.0)
	_igual("arrastar para longe", [e.falas()[1].has("entra"), e.falas()[1].get("antes")], [false, 1.0])
	_igual("o bloco fica onde se largou", snappedf(e._linha.falas[1].de - a.de - a.dura - a.pausa, 0.01), 1.0)
	while not e._antes.is_empty():
		e.desfazer()
	_igual("desfazer os arrastos", e.texto == original, true)


## Guarda-se numa cópia. O áudio não vai atrás, por isso só com guiões que tragam tudo dentro.
func _guardar(e: EditorDoGuiao, pasta: String) -> void:
	if e.guiao.get("elenco", {}).is_empty():
		return
	DirAccess.make_dir_recursive_absolute(RASCUNHO)
	DirAccess.copy_absolute(pasta.path_join("guiao.json"), RASCUNHO.path_join("guiao.json"))
	# O rascunho está fora do projecto: precisa de um serie.json que aponte para o conteúdo do guião.
	var serie := {}
	for tipo: String in ["elenco", "aderecos", "cenarios", "sons"]:
		serie[tipo] = Serie.pasta(tipo)
	FileAccess.open(RASCUNHO.path_join(Serie.FICHEIRO), FileAccess.WRITE).store_string(JSON.stringify(serie))
	e.abrir(RASCUNHO)
	e.por("leva", 0.4)
	_igual("guardar", e.guardar(), true)
	_igual("ficou no ficheiro", FileAccess.get_file_as_string(RASCUNHO.path_join("guiao.json")), e.texto)
	e.por("leva", 0.6)
	FileAccess.open(RASCUNHO.path_join("guiao.json"), FileAccess.WRITE).store_string("{\"de\": \"outra pessoa\"}")
	_igual("não apagar o que outra pessoa mudou", e.guardar(), false)
	DirAccess.remove_absolute(RASCUNHO.path_join("guiao.json"))
	DirAccess.remove_absolute(RASCUNHO.path_join(Serie.FICHEIRO))
	DirAccess.remove_absolute(RASCUNHO)


func _igual(que: String, veio: Variant, devia: Variant) -> void:
	if typeof(veio) != typeof(devia) or veio != devia:
		problemas.append("%s: deu %s e devia dar %s" % [que, str(veio).left(160), str(devia).left(160)])
