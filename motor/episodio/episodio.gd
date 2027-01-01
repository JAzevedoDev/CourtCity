class_name Episodio
extends Node
## Passa um episódio do princípio ao fim a partir do guião: genérico, falas, momentos e fecho.
##
## Gravar em vídeo:
##   godot --path . --write-movie saida.avi --fixed-fps 24 motor/episodio/episodio.tscn
## Outra língua ou episódio: acrescentar  -- lingua=en pasta=res://assets/canais/...
## Só uma parte: -- partes=entrevistas,juri
## A partir de uma fala, e até outra: -- fala=audiencia:12 ate=audiencia:20
## Ver motor/episodio/LEIAME.md para os campos do guião.

## Vai começar uma fala ou um momento, por exemplo "audiencia:12".
signal comecou(onde: String)
## Acabou uma fala ou um momento, por exemplo "audiencia:12".
signal passou(onde: String)
signal acabou

const CENARIO := preload("../cenario/cenario.tscn")
const ZANGADAS := ["zangado", "berros"]
## Quem fala zangado ouve-se mais alto do que os outros, em decibéis.
const GRITO := 0.5
## Quanto dura a voz de quem é interrompido depois de o outro começar.
const ATROPELO := 0.22
## O silêncio que fica sempre a seguir a uma fala que não diga outra coisa em "depois".
const RESPIRO := 0.27

## Pasta com o guiao.json. Vazio: a que estiver em "episodio" no serie.json.
@export_dir var pasta := ""
## Muda tudo de uma vez: falas, áudios, legendas e letreiros. Vazio: a do serie.json.
@export var lingua := ""
@export var legendas := true
@export var com_generico := true
## Nomes de partes do guião, separados por vírgulas. Vazio: todas.
@export var partes := ""
## Começa nesta fala, com tudo como estaria se se tivesse visto até ali: "audiencia:12".
@export var fala := ""
## Ignora os planos do guião e deixa o motor escolhê-los todos.
@export var planos_auto := false
## Acaba nesta fala, sem o fecho.
@export var ate := ""

## Ficheiro onde escrever as legendas (.srt) no fim.
var srt := ""
## Em vez de passar o episódio, guarda uma fotografia do meio da primeira fala, com o título.
var foto := ""

## O guião já lido, para quem o tem em memória, como o editor. Vazio: lê-se o da pasta.
var guiao_dado := {}
## No fim, deixa a última imagem no ecrã.
var ficar := false
## Mostra só como fica o ecrã quando a fala "ate" começa, sem a passar nem fazer barulho. É do editor.
var parado := false
## Com "parado": até que corte da fala se vai. -1 é o princípio dela.
var parado_no_corte := -1
## A fala ou o momento que se está a ver. O que já aconteceu nela tem "_visto" (ver _anotar).
var em_cena := {}

var cenario: Cenario

var _cenarios := {}
## O que acontece quando cada actor acabar de andar.
var _ao_chegar := {}
var _de_lado := {}
var _vozes := {}
## O boneco que está a mexer a boca com cada voz. Pode ter ficado noutro cenário.
var _quem_fala := {}
## Se o guião passou na verificação.
var aprovado := false
var _ultimo := ""
var _ensaio: Ensaio
## Onde recomeçar depois de o guião mudar. Sobrevive à troca de cena.
static var _recomecar_em := ""
static var _recomecou := false
## O que se escolheu no menu: {"pasta", "lingua", "fala", "legendas"}.
static var _do_menu := {}
var _acabamento := Acabamento.new()
var _reaccoes := Reaccoes.new()
var _realizador := Realizador.new()
var _quadro := Quadro.new()
## A última fala está a passar, e a música desce com ela.
var _acaba := false
var _despedida: Tween

@onready var _som: SomDeSala = $Som
@onready var _ecra: EcraDoEpisodio = $Ecra
@onready var _transicoes: Transicoes = $Transicoes


## Para o menu dizer como se vê o próximo episódio.
static func preparar(escolhas: Dictionary) -> void:
	_do_menu = escolhas
	_recomecou = false


func _ready() -> void:
	var sozinho := get_tree().current_scene == self
	if sozinho:
		for campo: String in _do_menu:
			set(campo, _do_menu[campo])
	var estilo: Variant = null
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("pasta="):
			pasta = arg.trim_prefix("pasta=")
		elif arg.begins_with("lingua="):
			lingua = arg.trim_prefix("lingua=")
		elif arg.begins_with("partes="):
			partes = arg.trim_prefix("partes=")
		elif arg.begins_with("acabamento="):
			estilo = arg.trim_prefix("acabamento=")
		elif arg.begins_with("srt="):
			srt = arg.trim_prefix("srt=")
		elif arg.begins_with("foto="):
			foto = arg.trim_prefix("foto=")
			fala = fala if fala != "" else "?"
		elif arg == "sem_legendas":
			legendas = false
		elif arg == "planos=auto":
			planos_auto = true
		elif arg.begins_with("fala="):
			fala = arg.trim_prefix("fala=")
		elif arg.begins_with("ate="):
			ate = arg.trim_prefix("ate=")
		elif arg == "sem_generico":
			com_generico = false
	if _recomecou:
		fala = _recomecar_em
	if pasta == "":
		pasta = Serie.episodio()
	Serie.usar(pasta)
	add_child(_acabamento)
	add_child(_quadro)
	if lingua == "":
		lingua = Serie.lingua()
	_ecra.legendas = legendas
	_reaccoes.ligadas = Serie.dado("reaccoes", true)
	_preparar_som()
	var guiao := guiao_dado.duplicate(true) if not guiao_dado.is_empty() else Recorte.ler_json(pasta.path_join("guiao.json"))
	Serie.embutir(guiao)
	_quadro.usar(guiao.get("quadro", {}), pasta, lingua)
	_acabamento.usar(estilo if estilo != null else guiao.get("acabamento", Serie.dado("acabamento", "")))
	var verificador := Verificador.new()
	if not OS.has_feature("movie") and foto == "" and sozinho:
		_ensaiar()
	if guiao.is_empty() or not verificador.aprovar(guiao, lingua, pasta):
		if _ensaio:
			_ensaio.erros(verificador.erros() if not guiao.is_empty() else PackedStringArray(["O JSON não se consegue ler: falta ou sobra uma vírgula, aspas ou chavetas."]))
			if fala != "":
				_ensaio.falas = [fala]
				_ensaio.onde = 0
		if OS.has_feature("movie"):
			get_tree().quit(1)
		return
	aprovado = true
	if foto != "":
		com_generico = false
		_fotografar(guiao)
	var fila := _fila(guiao)
	if _ensaio:
		_ensaio.preparar(fila)
	if com_generico and fala == "":
		await _generico("generico")
	await _passar_fila(fila)
	if com_generico and ate == "":
		_ecra.creditos(_na_lingua(guiao.get("creditos", {}), []))
		await _generico("fecho")
	if srt != "":
		FileAccess.open(srt, FileAccess.WRITE).store_string(_ecra.srt())
	acabou.emit()
	if OS.has_feature("movie"):
		# Liberta os sons antes de fechar.
		_som.free()
		await get_tree().process_frame
		get_tree().quit()
	elif sozinho and Menu.aberto:
		Menu.voltar(get_tree())


## A cena vem do serie.json. Tem de ter o sinal "terminou"; "lingua" e "comecar_em" são opcionais.
func _generico(qual: String) -> void:
	var d: Dictionary = Serie.dado(qual, {})
	if d.is_empty():
		return
	var cena: Node = load(Serie.caminho(qual, d.cena)).instantiate()
	for campo: String in ["lingua", "comecar_em"]:
		if campo in cena:
			cena.set(campo, lingua if campo == "lingua" else d.get(campo, 0.0))
	add_child(cena)
	await cena.terminou
	cena.queue_free()


## As falas e os momentos das partes pedidas, por ordem, já com o que herdam da parte.
func _fila(guiao: Dictionary) -> Array:
	var fila: Array = []
	for parte: Dictionary in guiao.partes:
		if partes == "" or parte.nome in partes.split(","):
			for i: int in parte.falas.size():
				var f: Dictionary = parte.falas[i]
				f["_cenario"] = parte.get("cenario", guiao.cenario)
				f["_auto"] = parte.get("planos", guiao.get("planos", Serie.dado("planos", ""))) == "auto"
				f["_nova"] = i == 0
				if parte.has("lado") and not f.has("lado"):
					f["lado"] = parte.lado
				f["_onde"] = "%s:%d" % [parte.nome, i + 1]
				f["_titulo"] = str(parte.get("titulo", parte.nome))
				fila.append(f)
	return fila


func _passar_fila(fila: Array) -> void:
	var nomes := PackedStringArray(fila.map(func(f: Dictionary) -> String: return f._onde))
	var primeira := maxi(nomes.find(fala), 0)
	if fala != "" and not fala in nomes:
		push_error("Não há a fala %s" % fala)
	for i in primeira:
		_saltar(fila[i])
	if planos_auto:
		for i in range(primeira, fila.size()):
			_sem_planos(fila[i])
	for i in range(primeira, fila.size()):
		if _ensaio:
			_ensaio.vai_em(i)
		em_cena = fila[i]
		comecou.emit(fila[i]._onde)
		# Uma fala com "entra" negativo começa antes de a anterior acabar.
		var seguinte: Dictionary = fila[i + 1] if i + 1 < fila.size() else {}
		var ultima: bool = fila[i]._onde == ate
		_acaba = (ultima or i == fila.size() - 1) and not ficar
		await _passar(fila[i], 0.0 if ultima else minf(float(seguinte.get("entra", 0.0)), 0.0))
		passou.emit(fila[i]._onde)
		if ultima:
			break
	if ficar:
		return
	_som.calar_tudo()
	_ecra.tirar_cartao()
	_ecra.tirar_oraculo()
	_ecra.marca("")
	_quadro.tirar()
	# Os últimos fotogramas do vídeo já não têm cenário: ficam pretos, e não cinzentos.
	RenderingServer.set_default_clear_color(Color.BLACK)
	for c: Cenario in _cenarios.values():
		c.free()
	_cenarios.clear()
	cenario = null


## Os cenários que não estão a ser vistos estão fora da árvore, e ninguém os apagava.
func _exit_tree() -> void:
	for c: Cenario in _cenarios.values():
		if is_instance_valid(c) and c.get_parent() == null:
			c.free()
	_cenarios.clear()


## Cada parte pode ter o seu cenário. O que sai de cena fica guardado tal como estava.
func _abrir_cenario(nome: String) -> void:
	if _cenarios.has(nome) and _cenarios[nome] == cenario:
		return
	if cenario:
		remove_child(cenario)
	var novo := false
	if not _cenarios.has(nome):
		# Um cenário só precisa do JSON. Se tiver cena própria, com luz ou código seus, usa-se essa.
		var cena := Serie.ficheiro("cenarios", nome).get_basename() + ".tscn"
		var c: Cenario = (load(cena) if ResourceLoader.exists(cena) else CENARIO).instantiate()
		if not ResourceLoader.exists(cena):
			c.nome_na_serie = nome
		c.lingua = lingua
		if "ensaio" in c:
			c.ensaio = false
		c.pediu_som.connect(func(som: String) -> void:
			if not parado:
				_som.tocar(som))
		c.chegou.connect(_chegou)
		_cenarios[nome] = c
		novo = true
	cenario = _cenarios[nome]
	add_child(cenario)
	if novo:
		cenario.objectos.chegou.connect(func(d: Dictionary) -> void: _encenar(d))
	cenario.camara.make_current()


## Tira os planos escritos, menos os que vêm com uma mudança de cenário.
static func _sem_planos(f: Dictionary) -> void:
	f["_auto"] = true
	if not f.has("cenario"):
		if f.get("plano") is String:
			f["_plano_era"] = f.plano
		f.erase("plano")
	f.erase("zoom")
	var fora := false
	for c: Dictionary in f.get("cortes", []):
		fora = c.cenario != f._cenario if c.has("cenario") else fora
		var alguem_anda: bool = c.get("actores", {}).values().any(func(a: Dictionary) -> bool: return a.has("anda"))
		if not fora and not c.has("cenario") and not alguem_anda:
			c.erase("plano")


## A miniatura vem de "miniatura", no guião: {"fala": "audiencia:37", "em": 0.5, "plano": …,
## "texto": {"pt-PT": …}}. Sem isso, serve a primeira fala, com o título. O aspecto é o do molde do
## canal, "miniatura" no serie.json (ver motor/miniatura/LEIAME.md); sem molde, é só o texto.
func _fotografar(guiao: Dictionary) -> void:
	var m: Dictionary = guiao.get("miniatura", {})
	fala = str(m.get("fala", ""))
	for parte: Dictionary in guiao.partes:
		for i: int in parte.falas.size():
			var f: Dictionary = parte.falas[i]
			if fala == "" and f.has("personagem"):
				fala = "%s:%d" % [parte.nome, i + 1]
			if fala == "%s:%d" % [parte.nome, i + 1]:
				f.erase("oraculo")
				if m.has("plano"):
					f["plano"] = m.plano
	ate = fala
	var molde: Dictionary = Serie.dado("miniatura", {})
	if not molde.is_empty():
		_ecra.legendas = false
		_ecra.get_node("Area").hide()
		var miniatura := Miniatura.new()
		add_child(miniatura)
		miniatura.montar(molde, {"texto": guiao.get("titulo", {})}.merged(m, true), pasta, lingua)
	# O que passa até à fotografia não se vê: sem o desenhar, demora muito menos.
	RenderingServer.render_loop_enabled = false
	await _esperar(float(m.get("em", 0.9)))
	RenderingServer.render_loop_enabled = true
	if molde.is_empty():
		_ecra.cartaz(str(_na_lingua(m.get("texto", guiao.get("titulo", {})), "")).replace("*", "").replace("\n", " "))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(foto)
	get_tree().quit()


func _ensaiar() -> void:
	_ensaio = Ensaio.new()
	add_child(_ensaio)
	_ensaio.barra.connect(_ecra.subir)
	_ensaio.vigiar([pasta] + Array(Serie.pastas("elenco") + Serie.pastas("aderecos") + Serie.pastas("cenarios")))
	_ensaio.recomecar.connect(func(onde: String) -> void:
		_recomecou = true
		_recomecar_em = onde
		get_tree().reload_current_scene())


## Deixa tudo como a fala deixaria, sem a passar: quem mudou de sítio, de cara ou de cenário.
func _saltar(f: Dictionary) -> void:
	_por_ja(f, f._cenario)
	if f.has("personagem") and not f.get("voz_off", false) and cenario.actores.has(f.personagem):
		_dirigir(cenario.actores[f.personagem], _sem_tempo({"expressao": f.get("expressao"), "gesto": f.get("gesto")}))
	for c: Dictionary in f.get("cortes", []):
		_por_ja(c)


func _por_ja(d: Dictionary, onde := "") -> void:
	var fica := d.duplicate()
	fica["_ja"] = true
	for campo: String in ["transicao", "som", "oraculo", "cartao", "leva"]:
		fica.erase(campo)
	if fica.has("mover"):
		fica.mover = (d.mover if d.mover is Array else [d.mover]).map(func(m: Dictionary) -> Dictionary: return m.merged({"dura": 0.01, "espera": 0}, true))
	var actores: Dictionary = d.get("actores", {})
	fica["actores"] = {}
	for id: String in actores:
		fica.actores[id] = _sem_tempo(actores[id])
	_encenar(fica, onde)
	for id: String in actores:
		cenario.objectos.ja(cenario.actores[id], actores[id], cenario.actores)
		if actores[id].has("vista"):
			cenario.actores[id].por_vista(actores[id].vista, true)
		if actores[id].get("atira") is Dictionary:
			_por_ja(actores[id].atira.get("ao_chegar", {}))
		if actores[id].has("anda"):
			cenario.por_em(id, cenario.lado if cenario.tem_marca(id, cenario.lado) else cenario.lado_para([id]), actores[id].anda)
			_por_ja(actores[id].get("ao_chegar", {}))


## Só o que fica: tira as acções que passam.
static func _sem_tempo(d: Dictionary) -> Dictionary:
	var fica := {}
	for campo: String in d:
		if d[campo] != null and not campo in ["anda", "ao_chegar", "accao", "acena", "cochicha", "de_lado", "vista", "da", "atira", "larga", "agarra"]:
			fica[campo] = d[campo]
	return fica


# --- Uma fala ou um momento sem falas ---------------------------------------

func _passar(f: Dictionary, avanco: float) -> void:
	_ecra.tirar_cartao()
	var escolhe: bool = f._auto and not f.has("plano")
	if escolhe:
		_abrir_cenario(f.get("cenario", f._cenario))
		if f.has("_plano_era") and cenario.camara.planos.has(f._plano_era):
			f["lado"] = cenario.lado_do_plano(f._plano_era)
		var plano := _realizador.escolher(f, cenario, f._nova)
		if not plano.is_empty():
			f["plano"] = plano
			if not f.has("leva"):
				f["leva"] = plano.get("leva", 0.0)
	if parado:
		_parar(f)
		return
	await _encenar(f, f._cenario)
	await _esperar(f.get("antes", 0.0))
	var dura := float(f.get("dura", 0.0))
	if f.has("personagem"):
		dura = _dizer(f)
		if f.has("quadro"):
			# A frase fica o tempo que o guião manda. Só uma voz gravada mais comprida a prolonga.
			var com_voz: bool = _vozes[f.personagem].stream != null
			dura = maxf(dura if com_voz else 0.0, _quadro.segundos() - RESPIRO)
	if f.has("zoom"):
		cenario.camara.aproximar(f.zoom, dura)
	_despedir(dura + float(f.get("depois", 0.15 if f.has("personagem") else 0.0)))

	var passou := 0.0
	var no_fim: Array = []
	for c: Dictionary in f.get("cortes", []) if f.has("cortes") or not escolhe else _realizador.a_meio(f, cenario, dura):
		if c.em is String:
			no_fim.append(c)
			continue
		var em := float(c.em) * dura
		if em > dura + avanco:
			break
		await _esperar(em - passou)
		passou = maxf(em, passou)
		_encenar(c)
	if avanco < 0.0:
		await _esperar(maxf(dura - passou + avanco, 0.1))
		return
	await _esperar(dura - passou + (0.12 if f.has("personagem") else 0.0))
	for c: Dictionary in no_fim:
		_encenar(c)
		await _esperar(c.get("dura", 0.8))
	await _esperar(f.get("depois", 0.15 if f.has("personagem") else 0.0))


## Na última fala, a música desce devagar e acaba com ela: "musica_sai" do serie.json, em segundos.
func _despedir(falta: float) -> void:
	if _despedida:
		_despedida.kill()
	var sai := minf(float(Serie.dado("musica_sai", 0.0)), falta)
	if not _acaba or sai <= 0.0:
		return
	_despedida = create_tween()
	_despedida.tween_interval(maxf(falta - sai, 0.01))
	_despedida.tween_callback(_som.calar_tudo.bind(sai, true))


## O ecrã como fica quando a fala começa, ou num corte dela.
func _parar(f: Dictionary) -> void:
	for d: Dictionary in [f] + f.get("cortes", []).slice(0, parado_no_corte + 1):
		for campo: String in ["transicao", "leva"]:
			d.erase(campo)
		_encenar(d, f._cenario if d == f else "")
	if f.has("personagem"):
		if not f.get("voz_off", false):
			_virar_se(cenario.actores.get(f.personagem), f)
		_ecra.legenda(f.personagem, VozDoBoneco.sem_etiquetas(f.vozes[lingua].fala), 3600.0)


## Começa a fala e diz quanto dura. Não espera por ela, para as falas se poderem sobrepor.
func _dizer(f: Dictionary) -> float:
	var id: String = f.personagem
	if f.get("interrompe", false) and _ultimo != id:
		_reaccoes.interrompido(cenario.actores.get(_ultimo))
		_calar(_ultimo, ATROPELO)
	_calar(id)
	# Quem não está neste cenário só se ouve, como a voz do estúdio num directo.
	var quem: Personagem = null if f.get("voz_off", false) else cenario.actores.get(id)
	_virar_se(quem, f)

	var dito: Dictionary = f.vozes[lingua]
	var texto := VozDoBoneco.sem_etiquetas(dito.fala)
	var caminho := pasta.path_join(str(dito.get("audio", "")))
	var voz: VozDoBoneco
	var leitor := AudioStreamPlayer.new()
	leitor.bus = "Vozes"
	add_child(leitor)
	if dito.has("audio") and ResourceLoader.exists(caminho):
		leitor.stream = load(caminho)
		voz = VozDoBoneco.de_audio(leitor.stream, texto)
		leitor.volume_db = voz.ganho_db + float(f.get("volume", GRITO if f.get("expressao", "") in ZANGADAS else 0.0))
		leitor.play(voz.inicio)
	else:
		voz = VozDoBoneco.de_texto(texto)
	if quem:
		quem.falar_bocas(voz.bocas, quem.expressao in ZANGADAS, voz.aberturas)
	_ecra.legenda(id, texto, voz.duracao)
	_vozes[id] = leitor
	_quem_fala[id] = quem
	_ultimo = id
	_acabar(id, leitor, voz.duracao)
	var ocupados: Array = f.get("actores", {}).keys()
	for c: Dictionary in f.get("cortes", []):
		ocupados.append_array(c.get("actores", {}).keys())
	_reaccoes.a_fala(cenario, quem, f, voz.duracao, ocupados)
	return voz.duracao


## Quem vai falar põe a sua cara e o seu gesto, e os outros olham para ele.
func _virar_se(quem: Personagem, f: Dictionary) -> void:
	if quem == null:
		return
	if f.has("expressao"):
		quem.mostrar(f.expressao)
	if f.has("gesto"):
		quem.gesto(f.gesto)
	_olhares(quem, str(f.get("olha", "camara")))


func _acabar(id: String, leitor: AudioStreamPlayer, dura: float) -> void:
	await _esperar(dura + 0.1)
	if is_instance_valid(leitor) and _vozes.get(id) == leitor:
		_calar(id)


func _calar(id: String, daqui_a := 0.0) -> void:
	if not _vozes.has(id):
		return
	var leitor: AudioStreamPlayer = _vozes[id]
	if daqui_a > 0.0:
		await _esperar(daqui_a)
		if _vozes.get(id) != leitor:
			return
	_vozes.erase(id)
	_ecra.tirar_legenda(id)
	if is_instance_valid(_quem_fala.get(id)):
		_quem_fala[id].calar()
	_quem_fala.erase(id)
	var t := create_tween()
	t.tween_property(leitor, "volume_db", -40.0, 0.08)
	t.tween_callback(leitor.queue_free)


## Tudo o que pode acontecer numa fala, num momento ou num corte a meio deles.
func _encenar(d: Dictionary, onde := "") -> void:
	if d.has("transicao"):
		# A fotografia da imagem antiga leva-se sem letras, senão a legenda ficava lá dentro.
		_ecra.hide()
		await _transicoes.comecar(d.transicao)
		_ecra.show()
	if d.has("cenario") or onde != "":
		_abrir_cenario(d.get("cenario", onde))
	if d.has("personagem"):
		cenario.principal = d.personagem
	# O quadro fica num corte a meio, e sai com uma fala ou um momento que não o traga.
	if d.has("quadro"):
		_quadro.mostrar(d.quadro, str(d.get("vozes", {}).get(lingua, {}).get("fala", "")), parado or d.has("_ja"))
	elif onde != "":
		_quadro.tirar()
	_ecra.calada = _quadro.visible
	# Uma fala nova sem "filtro" volta ao aspecto normal; um corte a meio mantém o que está.
	if d.has("filtro") or onde != "":
		_transicoes.filtrar(d.get("filtro", ""))
	# Os lugares vêm antes do corte, para ninguém saltar à vista.
	var actores: Dictionary = d.get("actores", {})
	for id: String in actores:
		if actores[id].has("em"):
			for lado: String in actores[id].em:
				cenario.por_em(id, lado, actores[id].em[lado])
	if d.has("plano"):
		cenario.cortar(d.plano, float(d.get("leva", 0.0)))
	_anotar(d)
	for id: String in actores:
		_dirigir(cenario.actores[id], actores[id])
	if d.has("levantar"):
		cenario.levantar(d.levantar)
	if d.has("agitacao"):
		cenario.agitacao = float(d.agitacao)
	if d.has("mover"):
		for m: Dictionary in (d.mover if d.mover is Array else [d.mover]):
			cenario.mover(m)
	if d.has("efeitos"):
		for nome: String in d.efeitos:
			cenario.efeito(nome, float(d.efeitos[nome]))
	if d.has("ambiente") and not parado:
		_som.ambiente(d.ambiente, float(d.get("ambiente_em", 0.8)), d.has("ambiente_em"))
	if d.has("som") and not parado:
		for s: Variant in (d.som if d.som is Array else [d.som]):
			if s is Dictionary:
				_som.tocar(s.nome, float(s.get("volume", 0.0)))
			else:
				_som.tocar(s)
	if d.has("oraculo"):
		var o: Array = _na_lingua(d.oraculo, ["", ""])
		_ecra.oraculo(o[0], o[1])
	if d.has("marca"):
		_ecra.marca(str(_na_lingua(d.marca, "")) if d.marca else "")
	if d.has("cartao"):
		var o: Array = _na_lingua(d.cartao, ["", ""])
		_ecra.cartao(o[0], o[1])


## Para o editor saber onde e de que lado isto aconteceu, e de onde parte quem vai andar.
func _anotar(d: Dictionary) -> void:
	var sitios := {}
	for id: String in cenario.actores:
		if cenario.tem_marca(id, cenario.lado):
			sitios[id] = cenario.onde_esta(id)
	d["_visto"] = {"cenario": cenario, "lado": cenario.lado, "sitios": sitios}


func _dirigir(p: Personagem, d: Dictionary) -> void:
	if d.has("expressao"):
		p.mostrar(d.expressao)
	if d.has("gesto"):
		if d.gesto == "pose":
			p.pose_inicial()
		else:
			p.gesto(d.gesto)
	if d.has("vira"):
		cenario.virar(p.id, d.vira)
	if d.has("tomba"):
		p.tombar(float(d.tomba))
	if d.has("usa"):
		p.usar(d.usa if d.usa else "")
	if d.has("accao"):
		p.accao(d.accao)
	if d.has("acena"):
		p.acenar(d.acena)
	if d.has("olha"):
		p.olhar_para(cenario.actores.get(d.olha))
	if d.has("vista"):
		p.por_vista(d.vista)
	if d.has("segura"):
		for lado: String in d.segura:
			var coisa: Variant = d.segura[lado]
			if coisa is Dictionary:
				p.segurar(lado, coisa.nome, float(coisa.get("tamanho", 0.0)))
			else:
				p.segurar(lado, coisa if coisa else "")
	if d.has("da"):
		var pedido: Dictionary = d.da if d.da is Dictionary else {"a": d.da}
		cenario.objectos.dar(p, cenario.actores[pedido.a], pedido.get("coisa", ""))
	if d.has("atira"):
		var pedido: Dictionary = d.atira if d.atira is Dictionary else {"a": d.atira}
		cenario.objectos.atirar(p, pedido, cenario.actores.get(pedido.get("a", "")), cenario.ponto(pedido.get("em", [0, 0])))
	if d.has("larga"):
		cenario.objectos.deixar_cair(p, d.larga if d.larga is String else "")
	if d.has("agarra"):
		cenario.objectos.agarrar(p, d.agarra)
	if d.has("cochicha"):
		p.cochichar(cenario.actores[d.cochicha])
	if d.has("anda"):
		_ao_chegar[p.id] = d.get("ao_chegar", {})
		if d.get("de_lado", false):
			p.por_vista("direita" if float(d.anda[0]) > cenario.onde_esta(p.id).x else "esquerda")
			_de_lado[p.id] = true
		cenario.andar(p.id, d.anda, float(d.get("dura", 2.0)))
	if d.has("de_pe"):
		cenario.levantar(d.de_pe, [p.id])


func _chegou(id: String) -> void:
	if _de_lado.erase(id):
		cenario.actores[id].por_vista("frente")
	var d: Dictionary = _ao_chegar.get(id, {})
	_ao_chegar.erase(id)
	_encenar(d)


## Todos olham para quem fala. Quem fala olha para o alvo; "camara" é olhar em frente.
func _olhares(quem: Personagem, alvo: String) -> void:
	for id: String in cenario.actores:
		if cenario.actores[id] != quem:
			cenario.actores[id].olhar_para(quem)
	quem.olhar_para(cenario.actores.get(alvo))


func _na_lingua(textos: Dictionary, omissao: Variant) -> Variant:
	var t: Variant = Recorte.da_lingua(textos, lingua)
	return t if t != null else omissao


func _esperar(s: float) -> void:
	if s > 0.0:
		await get_tree().create_timer(s, false).timeout


## As vozes, os sons e os fundos têm cada um o seu canal, e um limitador evita que distorçam.
func _preparar_som() -> void:
	if AudioServer.get_bus_index("Vozes") < 0:
		for canal: String in Mistura.CANAIS:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, canal)
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, Audicao.CANAL)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, SomDeSala.CANAL_FUNDOS)
		var limite := AudioEffectHardLimiter.new()
		limite.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limite)
	Mistura.usar(Mistura.ler(pasta))
	Audicao.usar(get_tree().current_scene == self)
