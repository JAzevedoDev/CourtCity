class_name EditorDoGuiao
extends Control
## Editor de episódios: a imagem, os campos da fala escolhida e a linha do tempo. Abre-se com F6.
## Escreve no guiao.json só o que mudou; o resto do ficheiro fica como estava. Ver o LEIAME.md.

const EPISODIO := preload("../episodio/episodio.tscn")
const CORES := ["#d9534a", "#4f8fd0", "#58a868", "#d69a3c", "#9a6cc4", "#3fa7a0", "#c96a94", "#8a9a4a"]
## Quanto tempo passa entre a última tecla e a mudança no guião.
const PAUSA := 0.7
const NA_MESMA := "(composto: ver em JSON)"

var pasta := ""
var lingua := ""
var texto := ""
var guiao := {}
## A parte que se vê na linha do tempo, a fala escolhida e, se for caso disso, o corte.
var parte := 0
var fala := 0
var corte := -1

var _gravado := ""
var _antes: Array = []
var _depois: Array = []
var _episodio: Episodio
var _a_tocar := ""
var _tocou := 0.0
## Quantas vezes se recomeçou, para não ligar a sinais de um episódio que já se apagou.
var _vez := 0
var _duracoes := {}
var _por_medir: Array = []
## Uma mudança que está à espera de que se acabe de escrever.
var _pendente := Callable()
var _quando := 0.0
var _a_ver_disco := 0.0

@onready var _ecra: SubViewport = %Ecra
@onready var _moldura: AspectRatioContainer = %Moldura
@onready var _palco: Palco = %Palco
@onready var _linha: LinhaDoTempo = %Linha
@onready var _campos: VBoxContainer = %Campos
@onready var _partes: OptionButton = %Partes
@onready var _pasta: OptionButton = %Pasta
@onready var _lingua: OptionButton = %Lingua
@onready var _aviso: Label = %Aviso
@onready var _json: TextEdit = %Json
@onready var _titulo: Label = %Titulo


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_ecra.process_mode = PROCESS_MODE_PAUSABLE
	get_tree().auto_accept_quit = false
	var janela := get_window()
	janela.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	janela.content_scale_factor = clampf(DisplayServer.screen_get_dpi() / 96.0, 1.0, 2.0)
	if DisplayServer.get_name() != "headless" and not OS.has_feature("movie"):
		janela.mode = Window.MODE_MAXIMIZED
	_ligar()
	var menu := Menu.botao_de_voltar()
	if menu:
		$V/Cima.add_child(menu)
		$V/Cima.move_child(menu, 0)
		menu.pressed.connect(_ao_menu)
	var escolhida := Serie.episodio()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("pasta="):
			escolhida = arg.trim_prefix("pasta=")
	Serie.encher(_pasta, escolhida)
	if _pasta.item_count > 0:
		abrir(_pasta.get_item_text(_pasta.selected))


func _ligar() -> void:
	_pasta.item_selected.connect(func(i: int) -> void: _sem_perder(func() -> void: abrir(_pasta.get_item_text(i))))
	_partes.item_selected.connect(func(i: int) -> void: escolher_e_ver(i, 0))
	_lingua.item_selected.connect(func(i: int) -> void:
		_despachar()
		lingua = _lingua.get_item_text(i)
		_refazer()
		tocar())
	%Guardar.pressed.connect(guardar)
	%Desfazer.pressed.connect(desfazer)
	%Refazer.pressed.connect(refazer)
	%Tocar.pressed.connect(tocar_ou_parar)
	%SoEsta.pressed.connect(tocar.bind(true))
	%AoAlto.toggled.connect(func(sim: bool) -> void:
		_moldura.ratio = 9.0 / 16.0 if sim else 16.0 / 9.0
		# O episódio vê a forma do ecrã quando começa, e a nova só existe no quadro seguinte.
		await get_tree().process_frame
		await get_tree().process_frame
		tocar(true))
	%NovaFala.pressed.connect(juntar.bind(true))
	%NovoMomento.pressed.connect(juntar.bind(false))
	%Copiar.pressed.connect(copiar)
	%Subir.pressed.connect(trocar.bind(-1))
	%Descer.pressed.connect(trocar.bind(1))
	%Apagar.pressed.connect(apagar)
	%NovoCorte.pressed.connect(juntar_corte)
	%Aplicar.pressed.connect(_aplicar_json)
	%Sair.add_button("Sair sem guardar", true, "sair")
	%Sair.confirmed.connect(func() -> void:
		if guardar():
			_ao_responder.call())
	%Sair.custom_action.connect(func(_a: String) -> void:
		%Sair.hide()
		_ao_responder.call())
	_linha.escolheu.connect(func(f: int, c: int) -> void: escolher_e_ver(parte, f, c))
	_linha.abriu.connect(func(_f: int) -> void: tocar())
	_linha.mexeu.connect(_mexeu_na_linha)
	_palco.pegou.connect(_pegou_no_palco)
	_palco.escolheu.connect(_mostrar_estado)
	_palco.mexeu.connect(_mexeu_no_palco)
	%Frente.pressed.connect(_mudar_fundo.bind(1))
	%Tras.pressed.connect(_mudar_fundo.bind(-1))


# --- Abrir e guardar ----------------------------------------------------------

func abrir(qual: String) -> void:
	pasta = qual
	Serie.usar(pasta)
	texto = _do_disco()
	_gravado = texto
	_antes.clear()
	_depois.clear()
	_duracoes.clear()
	parte = 0
	fala = 0
	corte = -1
	lingua = Serie.lingua()
	_ler()
	_lingua.clear()
	for l in Serie.linguas(guiao):
		_lingua.add_item(l)
		if l == lingua:
			_lingua.select(_lingua.item_count - 1)
	_refazer()
	tocar(true)


func guardar() -> bool:
	_despachar()
	if _do_disco() != _gravado:
		_avisar("O ficheiro mudou fora do editor desde que o abriste. Não guardei, para não apagar essa mudança. Copia o que precisares e volta a abrir o episódio.")
		return false
	var f := FileAccess.open(pasta.path_join("guiao.json"), FileAccess.WRITE)
	if f == null:
		_avisar("Não consigo escrever em %s." % pasta)
		return false
	f.store_string(texto)
	f.close()
	_gravado = texto
	_mostrar_estado()
	return true


func _do_disco() -> String:
	return FileAccess.get_file_as_bytes(pasta.path_join("guiao.json")).get_string_from_utf8()


var _ao_responder := Callable()

## Faz uma coisa que perderia as mudanças por guardar, depois de perguntar.
func _sem_perder(coisa: Callable) -> void:
	_despachar()
	if texto == _gravado:
		coisa.call()
		return
	_ao_responder = coisa
	%Sair.popup_centered()


func _ao_menu() -> void:
	_sem_perder(func() -> void: Menu.voltar(get_tree()))


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_CLOSE_REQUEST:
		_sem_perder(func() -> void: get_tree().quit())


# --- Mudar o guião --------------------------------------------------------------

## Todas as mudanças passam por aqui. Se o guião novo tiver erros, diz quais e não toca.
## Com "parado" vê-se logo como ficou, sem passar a fala.
func mudar(novo: String, refaz_campos := true, parado := false) -> void:
	if novo == texto:
		return
	_antes.append([texto, parte, fala, corte])
	_depois.clear()
	texto = novo
	_ler()
	_refazer(refaz_campos)
	if parado:
		mostrar()
	else:
		tocar(true)


func desfazer() -> void:
	_despachar()
	_voltar(_antes, _depois)


func refazer() -> void:
	_despachar()
	_voltar(_depois, _antes)


func _voltar(de: Array, para: Array) -> void:
	if de.is_empty():
		return
	para.append([texto, parte, fala, corte])
	var estado: Array = de.pop_back()
	texto = estado[0]
	_ler()
	parte = estado[1]
	fala = estado[2]
	corte = estado[3]
	_refazer()
	tocar(true)


func _ler() -> void:
	var lido: Variant = JSON.parse_string(texto)
	guiao = lido if lido is Dictionary else {}
	Serie.embutir(guiao)
	# O que o motor acrescenta a cada fala antes de a passar.
	for p: Dictionary in guiao.get("partes", []):
		p.get_or_add("falas", [])


func falas() -> Array:
	return guiao.partes[parte].falas if parte < guiao.get("partes", []).size() else []


func a_fala() -> Dictionary:
	var fs := falas()
	return fs[fala] if fala >= 0 and fala < fs.size() else {}


func caminho() -> Array:
	return ["partes", parte, "falas", fala] + (["cortes", corte] if corte >= 0 else [])


func _nome(p: int, f: int) -> String:
	return "%s:%d" % [guiao.partes[p].nome, f + 1]


## Muda, acrescenta ou tira (com null) um campo do que está escolhido.
func por(campo: String, valor: Variant) -> void:
	var c := caminho() + [campo]
	mudar(TextoJson.tirar(texto, c) if valor == null else TextoJson.por(texto, c, valor), false)


func juntar(com_voz: bool) -> void:
	_despachar()
	var f := {"momento": "Alguma coisa acontece.", "dura": 1.5}
	if com_voz:
		var quem: Array = no_cenario().actores + _elenco() + ["narrador"]
		f = {"personagem": str(a_fala().get("personagem", quem[0])), "expressao": "neutro",
			"vozes": {lingua: {"fala": "Texto da fala."}}}
		# Num episódio de frases não há bonecos: a fala nova é mais uma frase no ecrã.
		if a_fala().has("quadro"):
			f["quadro"] = {}
	_juntar_texto(TextoJson.escrever(f))


func copiar() -> void:
	_despachar()
	if not a_fala().is_empty():
		_juntar_texto(TextoJson.ler(texto, ["partes", parte, "falas", fala]))


func _juntar_texto(novo: String) -> void:
	var t: String
	if falas().is_empty():
		t = TextoJson.por_texto(texto, ["partes", parte, "falas", 0], novo)
		fala = -1
	else:
		t = TextoJson.juntar_depois(texto, ["partes", parte, "falas", fala], novo)
	var daqui := fala + 1
	t = _acertar_nomes(t, func(n: int) -> int: return n + 1 if n >= daqui else n)
	corte = -1
	mudar(t)
	escolher(parte, daqui)


func apagar() -> void:
	_despachar()
	if a_fala().is_empty():
		return
	var t := TextoJson.tirar(texto, caminho())
	if corte >= 0:
		if a_fala().cortes.size() == 1:
			t = TextoJson.tirar(texto, caminho().slice(0, -1))
		corte = -1
		mudar(t)
		return
	if falas().size() == 1:
		_avisar("Uma parte tem de ter pelo menos uma fala.")
		return
	var daqui := fala
	t = _acertar_nomes(t, func(n: int) -> int: return n - 1 if n > daqui else n)
	fala = mini(fala, falas().size() - 2)
	mudar(t)


func trocar(para: int) -> void:
	_despachar()
	var de := fala + mini(para, 0)
	if de < 0 or de + 1 >= falas().size():
		return
	var t := TextoJson.trocar_com_seguinte(texto, ["partes", parte, "falas", de])
	t = _acertar_nomes(t, func(n: int) -> int: return de + 1 if n == de else de if n == de + 1 else n)
	fala += para
	corte = -1
	mudar(t)


func juntar_corte() -> void:
	_despachar()
	var f := a_fala()
	if f.is_empty():
		return
	var plano: Variant = no_cenario().planos[0] if not no_cenario().planos.is_empty() else {"quem": "todos"}
	var novo := TextoJson.escrever({"em": 0.5, "plano": plano})
	var cs: Array = f.get("cortes", [])
	var n := cs.filter(func(c: Dictionary) -> bool: return not c.em is String and float(c.em) <= 0.5).size()
	var onde := ["partes", parte, "falas", fala, "cortes"]
	var t: String
	if cs.is_empty():
		t = TextoJson.por_texto(texto, onde, "[%s]" % novo)
	elif n == 0:
		# Não há nada antes: entra depois do primeiro e troca com ele.
		t = TextoJson.trocar_com_seguinte(TextoJson.juntar_depois(texto, onde + [0], novo), onde + [0])
	else:
		t = TextoJson.juntar_depois(texto, onde + [n - 1], novo)
	corte = n
	mudar(t)


## Os Shorts e a miniatura apontam para falas pelo número. Quando os números mudam, vão atrás.
func _acertar_nomes(t: String, novo: Callable) -> String:
	var onde: Array = [["miniatura", "fala"]]
	for i: int in guiao.get("shorts", []).size():
		onde.append_array([["shorts", i, "de"], ["shorts", i, "ate"]])
	for c: Array in onde:
		var era := TextoJson.ler(t, c).trim_prefix("\"").trim_suffix("\"")
		if era.get_slice(":", 0) == guiao.partes[parte].nome:
			t = TextoJson.por(t, c, "%s:%d" % [era.get_slice(":", 0), int(novo.call(int(era.get_slice(":", 1)) - 1)) + 1])
	return t


func _mexeu_na_linha(qual: int, k: int, que: String, valor: float) -> void:
	_despachar()
	var f: Dictionary = _linha.falas[qual]
	var c := ["partes", parte, "falas", qual]
	match que:
		"dura":
			mudar(TextoJson.por(texto, c + ["dura"], snappedf(valor, 0.05)))
		"corte":
			mudar(TextoJson.por(texto, c + ["cortes", k, "em"], snappedf((valor - f.de) / maxf(f.dura, 0.01), 0.01)))
		"inicio":
			# Antes do fim da outra, fala-lhe por cima. Depois, espera.
			var antes: Dictionary = _linha.falas[qual - 1]
			var folga: float = valor - (antes.de + antes.dura)
			var t := TextoJson.tirar(TextoJson.tirar(texto, c + ["antes"]), c + ["entra"])
			if folga < 0.0:
				t = TextoJson.por(t, c + ["entra"], snappedf(folga, 0.05))
			elif folga > antes.pausa + 0.05:
				t = TextoJson.por(t, c + ["antes"], snappedf(folga - antes.pausa, 0.05))
			mudar(t)


# --- Bonecos na imagem ------------------------------------------------------------

## O que se arrasta é o que se está a ver: a correr, pode já não ser a fala escolhida.
func _pegou_no_palco() -> void:
	_despachar()
	if not is_instance_valid(_episodio) or not _episodio.em_cena.has("_onde"):
		return
	var onde: String = _episodio.em_cena._onde
	if _a_tocar != "":
		get_tree().paused = true
	if onde != _nome(parte, fala):
		var nomes: Array = guiao.partes.map(func(p: Dictionary) -> String: return p.nome)
		escolher(nomes.find(onde.get_slice(":", 0)), int(onde.get_slice(":", 1)) - 1)
	_palco.corte = corte
	_mostrar_estado()


## mudancas: [[caminho dentro da fala, valor]]
func _mexeu_no_palco(mudancas: Array) -> void:
	var t := texto
	for m: Array in mudancas:
		t = TextoJson.por(t, ["partes", parte, "falas", fala] + m[0], m[1])
	mudar(t, true, true)


func _mudar_fundo(para: int) -> void:
	_pegou_no_palco()
	_palco.mudar_fundo(para)


# --- Ver ------------------------------------------------------------------------

func tocar_ou_parar() -> void:
	if get_tree().paused:
		get_tree().paused = false
	elif _a_tocar != "" and is_instance_valid(_episodio):
		get_tree().paused = true
	else:
		tocar()
	_mostrar_estado()


## Recomeça na fala escolhida. Com só_esta, fica parado no fim dela.
func tocar(so_esta := false) -> void:
	if not _preparar():
		return
	_episodio.ate = _episodio.fala if so_esta else ""
	# Adiado, porque pode levar a recomeçar, e isso apaga o episódio que deu o sinal.
	_episodio.comecou.connect(_comecou.bind(_vez), CONNECT_DEFERRED)
	_episodio.acabou.connect(func() -> void:
		_a_tocar = ""
		_mostrar_estado())
	_por_no_ecra()


## Mostra o princípio da fala escolhida, ou o corte, sem a passar.
func mostrar() -> void:
	if not _preparar():
		return
	_episodio.ate = _episodio.fala
	_episodio.parado = true
	_episodio.parado_no_corte = corte
	_por_no_ecra()


## Um episódio novo que começa na fala escolhida. Falso se não houver nada para ver.
func _preparar() -> bool:
	get_tree().paused = false
	if is_instance_valid(_episodio):
		_episodio.free()
	_palco.episodio = null
	_a_tocar = ""
	_vez += 1
	if falas().is_empty():
		return false
	var v := Verificador.new()
	# Numa língua por acabar, vê-se o que falta com o texto de outra.
	var para_ver := Serie.completar(guiao, lingua)
	if not v.aprovar(para_ver, lingua, pasta):
		_avisar("\n".join(v.erros()))
		return false
	_avisar("")
	_episodio = EPISODIO.instantiate()
	_episodio.pasta = pasta
	_episodio.lingua = lingua
	_episodio.guiao_dado = para_ver
	_episodio.com_generico = false
	_episodio.ficar = true
	_episodio.fala = _nome(parte, fala)
	return true


func _por_no_ecra() -> void:
	_ecra.add_child(_episodio)
	_palco.episodio = _episodio
	_palco.corte = corte
	_mostrar_estado()


func _comecou(onde: String, vez: int) -> void:
	if vez != _vez:
		return
	_a_tocar = onde
	_tocou = 0.0
	var nomes: Array = guiao.partes.map(func(p: Dictionary) -> String: return p.nome)
	var p := nomes.find(onde.get_slice(":", 0))
	if p != parte:
		escolher(p, 0)


func _process(delta: float) -> void:
	if _pendente.is_valid():
		_quando -= delta
		if _quando <= 0.0:
			_despachar()
	if not _por_medir.is_empty():
		_medir_uma()
	if _a_tocar != "" and not get_tree().paused:
		_tocou += delta
		var i := int(_a_tocar.get_slice(":", 1)) - 1
		if i < _linha.falas.size():
			_linha.cursor = _linha.falas[i].entra_em + _tocou
			_linha.ver(_linha.cursor)
			_linha.queue_redraw()
	_a_ver_disco += delta
	if _a_ver_disco > 1.0:
		_a_ver_disco = 0.0
		if texto == _gravado and pasta != "" and _do_disco() != _gravado and JSON.parse_string(_do_disco()) is Dictionary:
			_gravado = _do_disco()
			mudar(_gravado)


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed():
		return
	var tecla := e as InputEventKey
	var feito := true
	if tecla.is_command_or_control_pressed():
		match tecla.keycode:
			KEY_S: guardar()
			KEY_Z: refazer() if tecla.shift_pressed else desfazer()
			KEY_Y: refazer()
			KEY_D: copiar()
			_: feito = false
	else:
		match tecla.keycode:
			KEY_SPACE: tocar_ou_parar()
			KEY_RIGHT: escolher_e_ver(parte, mini(fala + 1, falas().size() - 1))
			KEY_LEFT: escolher_e_ver(parte, maxi(fala - 1, 0))
			KEY_R: tocar(true)
			KEY_DELETE: apagar()
			KEY_ESCAPE when Menu.aberto:
				# Pode trocar de cena logo ali: a tecla dá-se por usada antes.
				get_viewport().set_input_as_handled()
				_ao_menu()
				return
			_: feito = false
	if feito:
		get_viewport().set_input_as_handled()


# --- Linha do tempo -----------------------------------------------------------------

func escolher(p: int, f: int, c := -1) -> void:
	_despachar()
	parte = clampi(p, 0, maxi(guiao.get("partes", []).size() - 1, 0))
	fala = clampi(f, 0, maxi(falas().size() - 1, 0))
	corte = c
	_refazer()


## Escolhe e põe na imagem, para se poder mexer nos bonecos dali.
func escolher_e_ver(p: int, f: int, c := -1) -> void:
	escolher(p, f, c)
	mostrar()


func _refazer(com_campos := true) -> void:
	_partes.clear()
	for p: Dictionary in guiao.get("partes", []):
		_partes.add_item("%s: %s" % [p.nome, p.titulo] if p.has("titulo") else str(p.nome))
	parte = clampi(parte, 0, maxi(_partes.item_count - 1, 0))
	fala = clampi(fala, 0, maxi(falas().size() - 1, 0))
	if corte >= a_fala().get("cortes", []).size():
		corte = -1
	if _partes.item_count > 0:
		_partes.select(parte)
	_refazer_linha()
	if com_campos:
		_fazer_campos()
	if not _json.has_focus() or com_campos:
		_json.text = TextoJson.ler(texto, caminho()).replace("\n" + _margem(), "\n")
	_mostrar_estado()


func _refazer_linha() -> void:
	var das_faixas: Array = []
	var ids: Array = []
	for f: Dictionary in falas():
		var id := str(f.get("personagem", ""))
		if id != "" and not id in ids:
			ids.append(id)
			var boneco: Dictionary = Serie.ler("elenco", id) if Serie.existe("elenco", id) else {}
			das_faixas.append({"nome": str(boneco.get("nome", id)), "cor": Color(CORES[(ids.size() - 1) % CORES.size()])})
	das_faixas.append({"nome": "Momentos", "cor": Color("#7d8696")})
	das_faixas.append({"nome": "Sons", "cor": Color("#e8c14a")})
	var blocos: Array = []
	var t := 0.0
	_por_medir.clear()
	for f: Dictionary in falas():
		var com_voz := f.has("personagem")
		var dura := _dura(f)
		if not blocos.is_empty():
			var entra := minf(float(f.get("entra", 0.0)), 0.0)
			var a: Dictionary = blocos[-1]
			t = a.de + (maxf(a.dura + entra, 0.1) if entra < 0.0 else a.dura + a.pausa)
		var b := {"entra_em": t, "de": t + float(f.get("antes", 0.0)), "dura": dura, "momento": not com_voz,
			"faixa": ids.find(f.personagem) if com_voz else ids.size(),
			"texto": str(f.vozes[lingua].fala) if com_voz and f.get("vozes", {}).has(lingua) else str(f.get("momento", "")),
			"plano": _nome_do_plano(f.plano) if f.has("plano") else "", "cortes": [], "sons": [],
			"pausa": (0.12 if com_voz else 0.0) + float(f.get("depois", 0.15 if com_voz else 0.0))}
		if f.has("som"):
			b.sons.append(b.entra_em)
		var no_fim := 0.0
		for c: Dictionary in f.get("cortes", []):
			var preso: bool = c.em is String
			var em: float = b.de + dura + no_fim if preso else b.de + float(c.em) * dura
			b.cortes.append({"em": em, "preso": preso, "plano": _nome_do_plano(c.plano) if c.has("plano") else ""})
			if c.has("som"):
				b.sons.append(em)
			if preso:
				no_fim += float(c.get("dura", 0.8))
		b.pausa += no_fim
		blocos.append(b)
	_linha.escolhida = fala
	_linha.corte = corte
	_linha.mostrar(blocos, das_faixas)
	if _a_tocar == "" and fala < blocos.size():
		_linha.cursor = blocos[fala].entra_em
		_linha.ver(_linha.cursor)


## Quanto dura uma fala. As frases ficam no ecrã o tempo que o guião manda; só uma voz mais comprida as prolonga.
func _dura(f: Dictionary) -> float:
	if not f.has("quadro") or not f.has("personagem"):
		return _dura_a_voz(f)
	var audio := str(f.get("vozes", {}).get(lingua, {}).get("audio", ""))
	var com_voz := audio != "" and ResourceLoader.exists(pasta.path_join(audio))
	var voz := _dura_a_voz(f) if com_voz else 0.0
	return maxf(Quadro.dura_de(guiao.get("quadro", {}), voz) - Episodio.RESPIRO, voz)


## Medir o áudio demora, por isso começa-se por calcular pelo texto.
func _dura_a_voz(f: Dictionary) -> float:
	if not f.has("personagem"):
		return float(f.get("dura", 0.0))
	var dito: Dictionary = f.get("vozes", {}).get(lingua, {})
	var chave := "%s|%s" % [dito.get("audio", ""), dito.get("fala", "")]
	if not _duracoes.has(chave):
		if dito.has("audio") and ResourceLoader.exists(pasta.path_join(dito.audio)):
			_por_medir.append([chave, pasta.path_join(dito.audio), dito.fala])
			return str(dito.fala).length() / 15.0
		_duracoes[chave] = VozDoBoneco.de_texto(str(dito.get("fala", ""))).duracao
	return _duracoes[chave]


func _medir_uma() -> void:
	var m: Array = _por_medir.pop_front()
	_duracoes[m[0]] = VozDoBoneco.de_audio(load(m[1]), m[2]).duracao
	if _por_medir.is_empty():
		_refazer_linha()


static func _nome_do_plano(p: Variant) -> String:
	if p is Dictionary:
		var quem: Variant = p.get("quem", "?")
		return "%s: %s" % [p.get("como", "perto"), " e ".join(PackedStringArray(quem)) if quem is Array else str(quem)]
	return str(p)


# --- Campos da fala --------------------------------------------------------------------

## O que há no cenário da fala escolhida.
func no_cenario() -> Dictionary:
	var f := a_fala()
	var nome := str(f.get("cenario", guiao.partes[parte].get("cenario", guiao.get("cenario", ""))))
	for k in corte + 1:
		nome = str(f.cortes[k].get("cenario", nome))
	if not Serie.existe("cenarios", nome):
		return {"planos": [], "actores": []}
	var d := Serie.ler("cenarios", nome)
	return {"planos": d.get("planos", {}).keys(), "actores": d.get("actores", []).map(func(a: Dictionary) -> String: return a.id)}


func _fazer_campos() -> void:
	for no in _campos.get_children():
		_campos.remove_child(no)
		no.queue_free()
	var f := a_fala()
	if f.is_empty():
		_titulo.text = "Nada escolhido"
		return
	var c := no_cenario()
	if corte >= 0:
		_titulo.text = "Corte %d de %s" % [corte + 1, _nome(parte, fala)]
		var d: Dictionary = f.cortes[corte]
		if not d.em is String:
			_numero("Quando, de 0 a 1", "em", float(d.em), 0.0, 1.0, 0.5, 0.01)
		_lista("Plano", "plano", _planos(c, d), d.get("plano"))
		_lista("Transição", "transicao", _simples(Transicoes.nomes()), d.get("transicao"))
		_lista("Som", "som", _simples(_sons()), d.get("som"))
		return
	_titulo.text = _nome(parte, fala)
	var com_voz := f.has("personagem")
	if com_voz:
		_lista("Quem fala", "personagem", _elenco().map(func(id: String) -> Array: return [id, id]), f.personagem)
		_escrita("Fala", str(f.get("vozes", {}).get(lingua, {}).get("fala", "")), ["vozes", lingua, "fala"])
		_nota("Áudio", _que_audio(f))
		_lista("Expressão", "expressao", _simples(Cara.expressoes().keys()), f.get("expressao"))
		_lista("Gesto", "gesto", _simples(_gestos(f.personagem)), f.get("gesto"))
		_lista("Olha para", "olha", [["em frente", null]] + c.actores.filter(func(id: String) -> bool: return id != f.personagem).map(func(id: String) -> Array: return [id, id]), f.get("olha") if f.get("olha") != "camara" else null)
	else:
		_escrita("O que acontece (nota)", str(f.get("momento", "")), ["momento"])
		_numero("Duração", "dura", float(f.get("dura", 0.0)), 0.0, 60.0, -1.0)
	_lista("Plano", "plano", _planos(c, f), f.get("plano"))
	_numero("Demora da câmara a lá chegar", "leva", float(f.get("leva", 0.0)), 0.0, 5.0, 0.0)
	_lista("Transição", "transicao", _simples(Transicoes.nomes()), f.get("transicao"))
	_lista("Som", "som", _simples(_sons()), f.get("som"))
	_numero("Entra antes de a outra acabar", "entra", float(f.get("entra", 0.0)), -10.0, 0.0, 0.0)
	if com_voz:
		_visto("Interrompe quem está a falar", "interrompe", f.get("interrompe", false))
		_numero("Volume, em decibéis", "volume", float(f.get("volume", 0.0)), -30.0, 12.0, 0.0, 0.5)
	_numero("Espera antes", "antes", float(f.get("antes", 0.0)), 0.0, 20.0, 0.0)
	var pausa := 0.15 if com_voz else 0.0
	_numero("Espera depois", "depois", float(f.get("depois", pausa)), 0.0, 20.0, pausa)


static func _simples(nomes: Array) -> Array:
	return [["(nada)", null]] + nomes.filter(func(n: Variant) -> bool: return str(n) not in ["", "adereco"]).map(func(n: Variant) -> Array: return [str(n), n])


func _planos(c: Dictionary, d: Dictionary) -> Array:
	var auto: bool = guiao.partes[parte].get("planos", guiao.get("planos", Serie.dado("planos", ""))) == "auto"
	var saida: Array = [["(o motor escolhe)" if auto else "(o mesmo de antes)", null]]
	for p: String in c.planos:
		saida.append([p, p])
	saida.append(["toda a gente", {"quem": "todos"}])
	var quem := str(d.get("personagem", a_fala().get("personagem", "")))
	var ids: Array = c.actores.duplicate()
	if quem in ids:
		ids.erase(quem)
		ids.push_front(quem)
		if d.get("olha", "") in ids:
			saida.append(["%s e %s" % [quem, d.olha], {"quem": [quem, d.olha], "como": "perto"}])
	for id: String in ids:
		for como: String in Realizador.TAMANHOS if id == quem else ["perto", "meio"]:
			saida.append(["%s: %s" % [como, id], {"quem": [id], "como": como}])
	return saida


func _elenco() -> Array:
	var saida: Array = guiao.get("elenco", {}).keys()
	for nome: String in Serie.nomes("elenco"):
		if not nome in saida:
			saida.append(nome)
	return saida


func _gestos(id: String) -> Array:
	var comuns := Recorte.ler_json((Personagem as Script).resource_path.get_base_dir().path_join("gestos.json"))
	var saida: Array = Serie.ler("elenco", id).get("gestos", {}).keys() if Serie.existe("elenco", id) else []
	for g: String in comuns:
		if not g in saida:
			saida.append(g)
	return ["pose"] + saida


func _sons() -> Array:
	return Serie.nomes("sons")


func _linha_de_campo(nome: String, no: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = nome
	l.custom_minimum_size.x = 150
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	no.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(no)
	_campos.add_child(h)


## opcoes: [[o que se lê, valor]]. Um valor que não esteja na lista aparece à mesma.
func _lista(nome: String, campo: String, opcoes: Array, valor: Variant) -> void:
	var o := OptionButton.new()
	o.clip_text = true
	var qual := -1
	for i in opcoes.size():
		if typeof(opcoes[i][1]) == typeof(valor) and opcoes[i][1] == valor:
			qual = i
	if qual < 0:
		qual = opcoes.size()
		opcoes = opcoes + [[_nome_do_plano(valor) if campo == "plano" else NA_MESMA if valor is Dictionary or valor is Array else str(valor), valor]]
	for par: Array in opcoes:
		o.add_item(par[0])
	o.select(qual)
	o.item_selected.connect(func(i: int) -> void:
		_despachar()
		por(campo, opcoes[i][1])
		if campo == "personagem":
			_fazer_campos())
	_linha_de_campo(nome, o)


## Quando o número é o que já aconteceria sem ele, o campo sai do guião.
func _numero(nome: String, campo: String, valor: float, de: float, ate: float, omissao: float, passo := 0.05) -> void:
	var s := SpinBox.new()
	s.min_value = de
	s.max_value = ate
	s.step = passo
	s.value = valor
	s.value_changed.connect(func(v: float) -> void:
		_mais_logo(por.bind(campo, null if is_equal_approx(v, omissao) and campo != "em" else snappedf(v, 0.001))))
	_linha_de_campo(nome, s)


func _visto(nome: String, campo: String, valor: bool) -> void:
	var c := CheckBox.new()
	c.button_pressed = valor
	c.toggled.connect(func(sim: bool) -> void:
		_despachar()
		por(campo, true if sim else null))
	_linha_de_campo(nome, c)


func _escrita(nome: String, valor: String, onde: Array) -> void:
	var t := TextEdit.new()
	t.text = valor
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.custom_minimum_size.y = 84
	t.text_changed.connect(func() -> void:
		var c := caminho() + onde
		_mais_logo(func() -> void: escrever(c, t.text.replace("\n", " "))))
	_linha_de_campo(nome, t)


## A primeira vez que se escreve uma fala numa língua, fica já o nome do áudio, igual ao das outras.
func escrever(onde: Array, valor: String) -> void:
	var novo := TextoJson.por(texto, onde, valor)
	var outras: Dictionary = a_fala().get("vozes", {})
	if onde.size() > 3 and onde[-3] == "vozes" and not outras.has(onde[-2]) and not outras.is_empty():
		var audio := str(outras.values()[0].get("audio", ""))
		if audio != "":
			novo = TextoJson.por(novo, onde.slice(0, -1) + ["audio"], audio.replace("/%s/" % outras.keys()[0], "/%s/" % onde[-2]))
	mudar(novo, false)


func _nota(nome: String, valor: String) -> void:
	var l := Label.new()
	l.text = valor
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate.a = 0.7
	_linha_de_campo(nome, l)


## Mudar o texto não muda a gravação, e é fácil esquecer.
func _que_audio(f: Dictionary) -> String:
	var ficheiro := str(f.get("vozes", {}).get(lingua, {}).get("audio", ""))
	if ficheiro == "" or not ResourceLoader.exists(pasta.path_join(ficheiro)):
		return "Ainda não há. A boca segue o texto."
	return "%s. Se mudares o texto, tem de se gravar outra vez." % ficheiro.get_file()


## Espera que se acabe de escrever, para não recomeçar a cada letra.
func _mais_logo(coisa: Callable) -> void:
	_pendente = coisa
	_quando = PAUSA


func _despachar() -> void:
	if _pendente.is_valid():
		var coisa := _pendente
		_pendente = Callable()
		coisa.call()


func _aplicar_json() -> void:
	_despachar()
	if not JSON.parse_string(_json.text) is Dictionary:
		_avisar("Este JSON não se consegue ler: falta ou sobra uma vírgula, aspas ou chavetas.")
		return
	mudar(TextoJson.por_texto(texto, caminho(), _json.text.strip_edges().replace("\n", "\n" + _margem())))


## Os espaços antes desta fala no ficheiro. Não se mostram, mas voltam ao guardar.
func _margem() -> String:
	var de := TextoJson.achar(texto, ["partes", parte, "falas", fala]).x
	var linha := texto.substr(texto.rfind("\n", de) + 1, de - texto.rfind("\n", de) - 1)
	return linha if linha.strip_edges() == "" else ""


func _avisar(t: String) -> void:
	_aviso.text = t
	_aviso.visible = t != ""


func _mostrar_estado() -> void:
	%Guardar.disabled = texto == _gravado
	%Frente.disabled = _palco.escolhido == ""
	%Tras.disabled = _palco.escolhido == ""
	%Desfazer.disabled = _antes.is_empty()
	%Refazer.disabled = _depois.is_empty()
	%Tocar.text = "Parar" if _a_tocar != "" and not get_tree().paused else "Continuar" if get_tree().paused else "Ver daqui"
	get_window().title = "%s%s" % ["* " if texto != _gravado else "", pasta.get_file()]
