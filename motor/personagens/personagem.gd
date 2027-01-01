@tool
class_name Personagem
extends Node3D
## Um boneco de cartolina, montado a partir do <id>.json da pasta do elenco.
## Mexe-se a 12 imagens por segundo, como stop-motion.

const PASSO_TEMPO := 1.0 / 12.0
signal pediu_som(nome: String)
signal pediu_abanao(forca: float)

## Altura à volta da qual o tronco se inclina, em pontos.
const ANCA := 130.0
const Z_CORPO := 8.0
const Z_BRACOS := 30.0
const Z_CABECA := 40.0
## Sítios para onde vai a mão de quem conversa.
const CONVERSA := [Vector2(62, -38), Vector2(84, -14), Vector2(48, -20), Vector2(96, -44)]
const COCHICHO := ["fechada", "mbp", "st", "ei", "u", "st"]

@export var id := "":
	set(v):
		id = v
		if is_inside_tree():
			montar()
@export var expressao := "":
	set(v):
		expressao = v
		_reage_ate = 0
		if cara and v != "":
			cara.mostrar(v)

var dados: Dictionary
var cara: Cara
var cabeca: Node3D

## Quem está sentado ou de pé, e quem anda, é o Cenario que sabe. Aqui só se mexe o corpo.
var a_andar := false
## Quanto avançou desde o último passo da animação, em pontos do boneco. Positivo é para a direita.
var andado := 0.0

## Espelha o boneco: o que tinha na mão direita da imagem passa para a esquerda.
var virado := false

## Para onde está virado: "frente", "costas", "esquerda" ou "direita" (da imagem).
var vista := "frente"

var _pernas: Pernas
var _giro := 0.0
var _giro_passeio := 0.0
## O que falta da volta: ângulos, e a vista a trocar a meio.
var _volta: Array = []
## De lado, no referencial do boneco: 1, -1, ou 0 se não estiver.
var _perfil := 0
var _corpo: Node3D
var _cabelo_tras: Node3D
var _na_cara: Node3D
var _tronco: Node3D
var _bracos := {}
var _alvo_mao := {}
var _mao := {}
var _tempo := 0.0
var _passo := 0
var _acaso := RandomNumberGenerator.new()
var _pisca_em := 20
var _alvo_olhar: Node3D
var _olhar_novo := Vector2.ZERO
var _olhar_em := 0
var _baloico := Vector2.ZERO
var _fala := ""
var _fala_passo := 0
var _fala_aberturas := PackedFloat32Array()
var _fala_bocas: PackedStringArray = []
var _cochicho := 0
var _cochicho_lado := 0.0
var _tombo := 0.0
var _tombo_alvo := 0.0
var _acena := ""
var _marchava := false
var _mao_vel := {}
## Gesto com vários passos: o que falta fazer, por ordem.
var _sequencia: Array = []
var _seq_falta := 0
var _seq_fica := true
## Estica (positivo) e encolhe (negativo) o tronco, como uma mola.
var _mola := 0.0
var _mola_vel := 0.0
## Cabelos, laços e coisas nas mãos que abanam atrás do movimento.
var _moles: Array[Dictionary] = []
var _cabeca_antes := Vector2.ZERO
var _foi_antes := 0.0
var _reage_ate := 0
var _espreita_ate := 0
var _antes_de_reagir := ""
var _mexe_maos_em := 0
var _mao_solta := ""
var _pancada := 0.0
var _baixa := 0.0
var _baixa_alvo := 0.0
## Onde o último gesto pôs cada mão, tal como veio do JSON.
var _pedido := {}
var _mao_guardada := Vector2.ZERO
var _acena_passo := 0


func _ready() -> void:
	montar()


func montar() -> void:
	for f in get_children():
		if f.has_meta("recorte"):
			remove_child(f)
			f.queue_free()
	_bracos.clear()
	cara = null
	if id == "":
		return
	dados = Serie.ler("elenco", id)
	if dados.is_empty():
		return
	_acaso.seed = hash(id)
	_pisca_em = _acaso.randi_range(15, 50)
	var paleta: Dictionary = dados.get("cores", {}).duplicate()
	paleta["pele"] = dados.pele
	if dados.has("traco"):
		paleta["_traco"] = dados.traco

	_pernas = Pernas.new()
	_pernas.set_meta("recorte", true)
	add_child(_pernas)
	_pernas.montar(dados.get("pernas", []), paleta, dados.get("andar", {}))
	_tronco = Node3D.new()
	_tronco.set_meta("recorte", true)
	add_child(_tronco)
	_giro = 0.0
	_giro_passeio = 0.0
	_perfil = 0
	_volta.clear()
	vista = "frente"
	var corpo := _grupo("Corpo", 0)
	_corpo = corpo
	Recorte.montar(dados.get("tras", []), corpo, paleta, -6)
	Recorte.montar(dados.get("corpo", []), corpo, paleta, Z_CORPO)

	cabeca = _grupo("Cabeca", Z_CABECA)
	cabeca.position.y = float(dados.cabeca.y) * Recorte.ESCALA
	_cabelo_tras = Node3D.new()
	cabeca.add_child(_cabelo_tras)
	Recorte.montar(dados.cabeca.get("tras", []), _cabelo_tras, paleta, -Z_CABECA + 2)
	var pecas: Array = dados.cabeca.get("pecas", [])
	Recorte.montar(pecas, cabeca, paleta)
	var z_cara := Recorte.PASSO * pecas.size() + 1.0
	cara = Cara.new()
	cara.name = "Cara"
	cara.position.z = z_cara * Recorte.ESCALA
	cara.expressao = expressao if expressao != "" else str(dados.get("expressao", "neutro"))
	cabeca.add_child(cara)
	cara.montar(dados.cara, Color.html(str(dados.pele)), paleta)
	_na_cara = Node3D.new()
	cabeca.add_child(_na_cara)
	_montar_frente(paleta, z_cara + float(dados.cabeca.get("frente_z", 19)))

	_montar_bracos(paleta)
	gesto("repouso")
	if dados.has("pose"):
		_por_maos(dados.pose)
	_mao = _alvo_mao.duplicate()
	for lado: String in _bracos:
		_mao_vel[lado] = Vector2.ZERO
		_dobrar(lado)
	_moles.clear()
	for no in _tronco.find_children("Mole*", "Node3D", true, false):
		_moles.append({"no": no, "forca": float(no.get_meta("mole")), "ang": 0.0, "vel": 0.0})
	_cabeca_antes = Vector2.ZERO


## Óculos e bigodes andam com a cara quando o boneco se põe de lado; chapéus e franjas não.
func _montar_frente(paleta: Dictionary, z_base: float) -> void:
	var z := 0.0
	var olhos := float(dados.cara.get("olhos_y", 5))
	for d: Dictionary in dados.cabeca.get("frente", []):
		z = float(d.get("z", z))
		var caixa := Rect2()
		for p in Recorte.poligonos(d) if not d.has("texto") and not d.has("efeito") else []:
			for q in p:
				caixa = caixa.expand(q) if caixa.has_area() else Rect2(q, Vector2(0.01, 0.01))
		var na_cara: bool = caixa.end.y < olhos + 46.0 and caixa.position.x > -100.0 and caixa.end.x < 100.0
		na_cara = d.get("na_cara", na_cara)
		var no := Node3D.new()
		(_na_cara if na_cara else cabeca).add_child(no)
		if na_cara:
			no.set_meta("meio", caixa.get_center().x)
		Recorte.peca(d, no, paleta, z_base + z)
		z += Recorte.PASSO


# --- O que o guião pode pedir ----------------------------------------------

func mostrar(nome: String) -> void:
	expressao = nome


## Gestos gerais em motor/personagens/gestos.json; os de cada boneco, em "gestos".
## Um gesto é uma posição das mãos, ou uma lista de "passos" com "dura".
func gesto(nome: String) -> void:
	_sequencia.clear()
	_mao_solta = ""
	_bracos_a_frente(false)
	var todos: Dictionary = dados.get("gestos", {})
	if not todos.has(nome):
		todos = Recorte.ler_json((Personagem as Script).resource_path.get_base_dir().path_join("gestos.json"))
	if todos.has(nome):
		var g: Dictionary = todos[nome]
		if g.has("passos"):
			for i in int(g.get("repete", 1)):
				_sequencia.append_array(g.passos)
			_seq_fica = g.get("fica", false)
			_seq_falta = 0
		else:
			_bracos_a_frente(g.get("frente", false))
			_por_maos(g)
	else:
		push_error("Gesto desconhecido: %s" % nome)


## Volta à pose com que o boneco entra em cena.
func pose_inicial() -> void:
	gesto("repouso")
	_por_maos(dados.get("pose", {}))


func _animar_gesto() -> void:
	if _seq_falta > 0:
		_seq_falta -= 1
		if _seq_falta == 0 and _sequencia.is_empty() and not _seq_fica:
			pose_inicial()
		return
	if _sequencia.is_empty():
		return
	var p: Dictionary = _sequencia.pop_front()
	_seq_falta = maxi(roundi(float(p.get("dura", 0.17)) / PASSO_TEMPO), 1)
	_bracos_a_frente(p.get("frente", false))
	_por_maos(p)
	if p.has("som"):
		pediu_som.emit(p.som)
	if p.has("abana"):
		pediu_abanao.emit(float(p.abana))
	if p.has("mola"):
		impulso(float(p.mola))


## Vira-se para "frente", "costas", "esquerda" ou "direita". De cartão, vê-se dar a volta.
func por_vista(nova: String, ja := false) -> void:
	if nova == vista:
		return
	var destino := PI if nova == "costas" else 0.0
	vista = nova
	_volta.clear()
	if ja:
		_giro = destino
		_por_perfil(nova)
		return
	if absf(destino - _giro) > 1.0:
		for i in 4:
			_volta.append([lerpf(_giro, destino, (i + 1) / 4.0), nova if i == 1 else ""])
	else:
		# De frente para o lado: estreita, troca as peças e abre.
		_volta = [[_giro + 0.7, ""], [_giro + 1.3, nova], [destino - 0.7, ""], [destino, ""]]


func _animar_vista() -> void:
	if not _volta.is_empty():
		var q: Array = _volta.pop_front()
		_giro = q[0]
		if q[1] != "":
			_por_perfil(q[1])
	rotation.y = _giro + _giro_passeio


## Arruma as mesmas peças como se vêem de lado: um olho, nariz de fora, braços sobrepostos.
func _por_perfil(para: String) -> void:
	_perfil = {"direita": 1, "esquerda": -1}.get(para, 0) * (-1 if virado else 1)
	var p := _perfil
	_corpo.scale.x = 0.74 if p else 1.0
	_cabelo_tras.position.x = -p * 14.0 * Recorte.ESCALA
	cara.perfil = p
	_pernas.perfil = p
	for no: Node3D in _na_cara.get_children():
		var meio: float = no.get_meta("meio")
		no.visible = p == 0 or absf(meio) < 12.0 or signf(meio) == p
		no.scale.x = 0.7 if p and absf(meio) < 12.0 else 1.0
		no.position.x = p * (Cara.BOCA_DE_LADO if absf(meio) < 12.0 else Cara.OLHO_DE_LADO - Cara.AFASTAMENTO) * Recorte.ESCALA
	for lado: String in _bracos:
		var k: Dictionary = _bracos[lado]
		var fora := -1.0 if lado == "esq" else 1.0
		k.s = p if p else fora
		k.ombro.position.x = (-p * 4.0 if p else fora * float(dados.bracos.ombro[0])) * Recorte.ESCALA
		# O braço do lado de lá fica atrás do corpo.
		k.z = (Z_BRACOS if fora != p else -14.0) * Recorte.ESCALA if p else k.z_frente
		k.ombro.position.z = k.z
		k.objecto.scale.x = k.s * fora
		if _pedido.has(lado):
			_alvo_mao[lado] = _sitio(lado, _pedido[lado])
			_mao[lado] = _alvo_mao[lado]
		_dobrar(lado)


# --- O que tem nas mãos ------------------------------------------------------

## Põe um adereço numa mão ("esq" ou "dir"). "" esvazia-a.
func segurar(lado: String, nome: String, tamanho := 0.0) -> void:
	if not _bracos.has(lado):
		return
	var k: Dictionary = _bracos[lado]
	var velho := largar(lado)
	if velho:
		velho.queue_free()
	if nome == "":
		return
	var ad := Serie.ler("aderecos", nome)
	k.coisa = montar_adereco(ad, tamanho, dados.get("traco", {}))
	k.objecto.add_child(k.coisa)
	k.nome = nome
	k.tamanho = tamanho
	k.pendura = float(ad.get("pendura", 0.35))
	k.ang = 0.0


## Tira o que está na mão e devolve-o, já fora do boneco. Null se estava vazia.
func largar(lado: String) -> Node3D:
	var k: Dictionary = _bracos.get(lado, {})
	if k.get("coisa") == null:
		return null
	var no: Node3D = k.coisa
	k.objecto.remove_child(no)
	k.coisa = null
	k.nome = ""
	k.pendura = 0.0
	return no


## O "traco" de quem o segura dá o contorno ao adereço.
static func montar_adereco(ad: Dictionary, tamanho := 0.0, traco := {}) -> Node3D:
	var no := Node3D.new()
	var cores: Dictionary = ad.get("cores", {}).duplicate()
	if not traco.is_empty():
		cores["_traco"] = traco
	Recorte.montar(ad.get("tras", []), no, cores, 4)
	Recorte.montar(ad.get("frente", []), no, cores, 10)
	var t := tamanho if tamanho > 0.0 else float(ad.get("na_mao", 1.0))
	no.scale = Vector3(t, t, 1)
	return no


## A mão que tem esse adereço; sem nome, a primeira que tiver alguma coisa. "" se nenhuma.
func mao_com(nome := "") -> String:
	for lado: String in ["dir", "esq"]:
		if _bracos.has(lado) and _bracos[lado].nome != "" and (nome == "" or _bracos[lado].nome == nome):
			return lado
	return ""


## A mão com que apanha uma coisa: a que estiver vazia e mais perto de "de_onde".
func mao_livre(de_onde: Vector3) -> String:
	var melhor := ""
	for lado: String in _bracos:
		if _bracos[lado].nome == "" and (melhor == "" or _bracos[lado].ombro.global_position.distance_to(de_onde) < _bracos[melhor].ombro.global_position.distance_to(de_onde)):
			melhor = lado
	return melhor


func na_mao(lado: String) -> Dictionary:
	var k: Dictionary = _bracos.get(lado, {})
	return {"nome": k.get("nome", ""), "tamanho": k.get("tamanho", 0.0)}


func sitio_da_mao(lado: String) -> Vector3:
	return _bracos[lado].objecto.global_position


## Estica o braço para um ponto do cenário, até onde ele chegar.
func estender(lado: String, para: Vector3) -> void:
	var k: Dictionary = _bracos[lado]
	var v: Vector3 = (_tronco.to_local(para) - k.ombro.position) / Recorte.ESCALA
	_sequencia.clear()
	_seq_falta = 0
	_alvo_mao[lado] = Vector2(v.x * k.s, v.y)


func por_mao(lado: String, em: Vector2) -> void:
	_alvo_mao[lado] = em


## Volta com a mão ao sítio que o último gesto lhe deu.
func recolher(lado: String) -> void:
	if _pedido.has(lado):
		_alvo_mao[lado] = _sitio(lado, _pedido[lado])


## Dobra-se para chegar ao chão.
func baixar(sim: bool) -> void:
	_baixa_alvo = 0.5 if sim else 0.0


## Leva com qualquer coisa na cabeça, vinda de um lado (1: empurra para a direita da imagem).
func levar_pancada(para: float) -> void:
	_pancada = 0.5 * -para * (-1.0 if virado else 1.0)
	impulso(-0.09)
	reagir("espantado", 0.9)


## Um empurrão na mola do tronco: positivo estica, negativo encolhe.
func impulso(forca: float) -> void:
	_mola_vel += forca


## Uma cara que dura um instante. Depois volta à que o guião pediu.
func reagir(cara_nova: String, segundos: float, forca := 0.0) -> void:
	if cara == null or _fala != "" or not Cara.expressoes().has(cara_nova):
		return
	if _reage_ate <= _passo:
		_antes_de_reagir = cara.expressao
	_reage_ate = _passo + roundi(segundos / PASSO_TEMPO)
	cara.mostrar(cara_nova)
	impulso(forca)


## Quanto liga ao que se passa à volta, de 0 a 1. Vem de "reage", no JSON do boneco.
func atencao() -> float:
	return float(dados.get("reage", 1.0))


## Uma sequência do próprio boneco, em "accoes": gestos, sons e abanões, com tempos.
func accao(nome: String) -> void:
	if not dados.get("accoes", {}).has(nome):
		push_error("%s não tem a acção %s" % [id, nome])
		return
	for p: Dictionary in dados.accoes[nome]:
		if p.has("gesto"):
			if p.gesto == "pose":
				pose_inicial()
			else:
				gesto(p.gesto)
		if p.has("expressao"):
			mostrar(p.expressao)
		if p.has("som"):
			pediu_som.emit(p.som)
		if p.has("abana"):
			pediu_abanao.emit(float(p.abana))
		if p.has("dura"):
			await get_tree().create_timer(p.dura, false).timeout


## Põe um adereço na cabeça, por cima do que lá estiver. "" tira-o.
func usar(nome: String) -> void:
	var antigo := cabeca.get_node_or_null("Usa")
	if antigo:
		cabeca.remove_child(antigo)
		antigo.queue_free()
	if nome == "":
		return
	var no := Node3D.new()
	no.name = "Usa"
	cabeca.add_child(no)
	var ad := Serie.ler("aderecos", nome)
	Recorte.montar(ad.get("tras", []), no, ad.get("cores", {}), -60)
	Recorte.montar(ad.get("frente", []), no, ad.get("cores", {}), 46)


func olhar_para(alvo: Node3D) -> void:
	_alvo_olhar = alvo
	_espreita_ate = 0
	_olhar_novo = _direccao(alvo)
	# Cada um reage com o seu atraso.
	_olhar_em = _passo + _acaso.randi_range(1, 5)


## Olha para outro lado por uns instantes e volta a olhar para onde estava.
func espreitar(alvo: Node3D, segundos: float) -> void:
	_olhar_novo = _direccao(alvo)
	_olhar_em = _passo
	_espreita_ate = _passo + roundi(segundos / PASSO_TEMPO)


## Depois de um corte que muda as pessoas de sítio: acerta o olhar sem se ver o movimento.
func rever_olhar() -> void:
	if cara and _alvo_olhar:
		_olhar_novo = _direccao(_alvo_olhar)
		cara.olhar = _olhar_novo
		cara.actualizar()


func _direccao(alvo: Node3D) -> Vector2:
	if alvo and alvo.visible:
		var destino := alvo.global_position
		if alvo is Personagem and alvo.cabeca:
			destino = alvo.cabeca.global_position
		var d := destino - cabeca.global_position
		if virado:
			d.x = -d.x
		return Vector2(d.x, d.y).normalized() * minf(Vector2(d.x, d.y).length() / 2.0, 1.0)
	return Vector2.ZERO


## Abre e fecha a boca a partir do texto. Serve para ensaiar sem áudio.
func falar(texto: String, zangado := false) -> void:
	falar_bocas(bocas_do_texto(texto), zangado)


## Uma boca por passo (12 por segundo). Ver VozDoBoneco para as tirar de um áudio.
## "aberturas" diz quanto abrir cada uma: 1 é o normal.
func falar_bocas(bocas: PackedStringArray, zangado := false, aberturas := PackedFloat32Array()) -> void:
	_fala_aberturas = aberturas
	_fala = "sim"
	_fala_bocas = bocas
	_fala_passo = 0
	_mexe_maos_em = _passo + _acaso.randi_range(4, 10)
	if _reage_ate > _passo:
		_reage_ate = 0
		cara.mostrar(_antes_de_reagir)
	cara.boca_zangada = zangado
	# Quem vai falar encolhe-se um nadinha antes; quem vai berrar, muito mais.
	impulso(-0.075 if zangado else -0.03)


## Cala-se a meio.
func calar() -> void:
	_fala_passo = _fala_bocas.size()


## Segreda qualquer coisa a quem está ao lado, sem som próprio.
func cochichar(com: Personagem, passos := 14) -> void:
	if _fala != "" or com == null:
		return
	_cochicho = passos
	_cochicho_lado = signf(com.global_position.x - global_position.x) * (-1.0 if virado else 1.0)
	_olhar_novo = Vector2(_cochicho_lado, 0)
	_olhar_em = _passo


func esta_a_cochichar() -> bool:
	return _cochicho > 0


## Inclina o boneco inteiro a partir dos pés. Positivo é para a esquerda da imagem.
func tombar(graus: float) -> void:
	_tombo_alvo = deg_to_rad(graus)


## Acena com a cabeça: "sim" ou "nao".
func acenar(resposta: String) -> void:
	_acena = resposta
	_acena_passo = 0


func esta_a_falar() -> bool:
	return _fala != ""


## Para comandar a boca de fora (com áudio). "" devolve-a à expressão.
func por_boca(nome: String) -> void:
	cara.boca = nome


static func bocas_do_texto(texto: String) -> PackedStringArray:
	var saida := PackedStringArray()
	var limpo := texto.to_lower()
	for i in limpo.length():
		var c := limpo[i]
		var b := ""
		if c in "aáàâã": b = "a"
		elif c in "eéêiíy": b = "ei"
		elif c in "oóôõ": b = "o"
		elif c in "uúw": b = "u"
		elif c in "mbp": b = "mbp"
		elif c in "fv": b = "fv"
		elif c in "lr": b = "l"
		elif c in "stxzcçjgqdkn": b = "st"
		elif c in ".,;:!?": b = "fechada"
		if b == "fechada":
			saida.append_array([b, b, b])
		elif b != "" and (saida.is_empty() or saida[-1] != b):
			saida.append(b)
	return saida


# --- Animação --------------------------------------------------------------

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or cara == null:
		return
	_tempo += delta
	while _tempo >= PASSO_TEMPO:
		_tempo -= PASSO_TEMPO
		_passo += 1
		_animar()


func _animar() -> void:
	if _passo >= _pisca_em + 2:
		_pisca_em = _passo + _acaso.randi_range(25, 60)
	cara.olhos_fechados = _passo >= _pisca_em

	if _reage_ate > 0 and _passo >= _reage_ate:
		_reage_ate = 0
		cara.mostrar(_antes_de_reagir)

	if _espreita_ate > 0 and _passo >= _espreita_ate:
		_espreita_ate = 0
		_olhar_novo = _direccao(_alvo_olhar)

	if _passo >= _olhar_em:
		cara.olhar = cara.olhar.lerp(_olhar_novo, 0.6)

	if _fala != "":
		if _fala_passo >= _fala_bocas.size():
			_fala = ""
			cara.boca = ""
			cara.abertura = 1.0
			cara.boca_zangada = false
		else:
			cara.boca = _fala_bocas[_fala_passo]
			cara.abertura = _fala_aberturas[_fala_passo] if _fala_passo < _fala_aberturas.size() else 1.0
			_fala_passo += 1
	# Quem fala dá saltinhos. Quem berra salta o dobro e sacode a cabeça.
	var salto := 9.0 if cara.boca_zangada else 5.0
	var roda := 3.6 if cara.boca_zangada else 2.0
	cabeca.position.y = (float(dados.cabeca.y) + (salto if _fala != "" and _passo % 4 < 2 else 0.0)) * Recorte.ESCALA
	cabeca.rotation.z = deg_to_rad(roda * [0.0, 1.0, 0.0, -1.0][(_passo / 2) % 4]) if _fala != "" else 0.0
	cabeca.position.x = 0.0
	if absf(_pancada) > 0.01:
		cabeca.rotation.z += _pancada
		cabeca.position.x = -_pancada * 40.0 * Recorte.ESCALA
		_pancada *= -0.55
	_animar_cochicho()
	_animar_aceno()
	_animar_gesto()
	_animar_maos_a_falar()
	_animar_andar()
	_animar_vista()
	_animar_tronco()
	_animar_moles()
	if _tombo != _tombo_alvo:
		_tombo = move_toward(_tombo, _tombo_alvo, deg_to_rad(9.0))
		rotation.z = _tombo
	cara.actualizar()

	for lado: String in _bracos:
		if _fala != "" or _baloico != Vector2.ZERO or _marchava:
			_baloico = Vector2(0, [0.0, 7.0, 3.0, -4.0][(_passo / 2) % 4]) * (2.4 if cara.boca_zangada else 1.5) if _fala != "" else Vector2.ZERO
			_dobrar(lado)
		if not _mao[lado].is_equal_approx(_alvo_mao[lado]):
			# Uma mola: passa um bocadinho do sítio e volta.
			_mao_vel[lado] = _mao_vel[lado] * 0.38 + (_alvo_mao[lado] - _mao[lado]) * 0.42
			_mao[lado] += _mao_vel[lado]
			if _mao[lado].distance_to(_alvo_mao[lado]) < 1.0 and _mao_vel[lado].length() < 1.5:
				_mao[lado] = _alvo_mao[lado]
				_mao_vel[lado] = Vector2.ZERO
			_dobrar(lado)


## As pernas dizem em que ponto do passo se vai; o tronco, a cabeça e os braços acompanham.
func _animar_andar() -> void:
	_marchava = _pernas.marcha > 0.0 or a_andar
	if not _marchava:
		_giro_passeio = 0.0
		andado = 0.0
		return
	_pernas.animar(andado, a_andar)
	andado = 0.0
	var e := _pernas.estilo
	var m := _pernas.marcha
	var frente := _pernas.sentido * m
	var roda := deg_to_rad(float(e.ginga) * _pernas.ginga - float(e.inclina) * frente)
	# O boneco é de frente: vira-se um bocado, e a cara chega-se para o lado para onde vai.
	# Conta-se a partir da câmara, senão quem anda na ponta da imagem ficava um risco.
	var cam := get_viewport().get_camera_3d()
	var desvio := atan2(global_position.x - cam.global_position.x, cam.global_position.z - global_position.z) if cam else 0.0
	var de_frente := _perfil == 0
	_giro_passeio = (deg_to_rad(float(e.rodar)) * frente * (-1.0 if virado else 1.0) if de_frente else 0.0) * (-1.0 if vista == "costas" else 1.0) - desvio * m
	cara.position.x = 13.0 * frente * Recorte.ESCALA if de_frente else 0.0
	# A cabeça fica quase direita e chega um nadinha atrasada.
	cabeca.rotation.z -= roda * 0.7


## Junta o balanço do andar, a mola e a respiração.
func _animar_tronco() -> void:
	_mola_vel = _mola_vel * 0.55 - _mola * 0.6
	_mola += _mola_vel
	if absf(_mola) < 0.002 and absf(_mola_vel) < 0.002:
		_mola = 0.0
		_mola_vel = 0.0
	var estica := clampf(_mola, -0.14, 0.14) + 0.006 * sin(_passo * 0.33 + _acaso.seed % 7)
	var e := _pernas.estilo
	var roda := deg_to_rad(float(e.ginga) * _pernas.ginga - float(e.inclina) * _pernas.sentido * _pernas.marcha)
	_baixa = move_toward(_baixa, _baixa_alvo, 0.17)
	estica -= _baixa * 0.42
	roda -= _baixa * 0.5 * (_perfil if _perfil else 0)
	var anca := Vector3(0, ANCA * Recorte.ESCALA, 0)
	_tronco.basis = Basis(Vector3.BACK, roda) * Basis.from_scale(Vector3(1.0 - estica * 0.6, 1.0 + estica, 1.0))
	_tronco.position = anca - Basis(Vector3.BACK, roda) * anca + Vector3(0, _pernas.altura * Recorte.ESCALA, 0)


## As pontas soltas vão atrás da cabeça e das mãos, e passam do sítio antes de parar.
func _animar_moles() -> void:
	var agora := Vector2(cabeca.global_position.x, cabeca.global_position.y) / Recorte.ESCALA
	var foi := agora - _cabeca_antes if _cabeca_antes != Vector2.ZERO else Vector2.ZERO
	_cabeca_antes = agora
	if foi.length() > 90.0:
		foi = Vector2.ZERO  # mudou de sítio num corte
	if virado:
		foi.x = -foi.x
	# Conta mais o arrancar e o parar do que ir a direito.
	var puxa := foi.x * 0.25 + (foi.x - _foi_antes) * 0.75
	_foi_antes = foi.x
	for m in _moles:
		m.vel = m.vel * 0.68 - m.ang * 0.34 + (puxa * 0.011 - foi.y * 0.009 - cabeca.rotation.z * 0.25) * m.forca
		m.ang = clampf(m.ang + m.vel, -0.6, 0.6)
		m.no.rotation.z = m.ang
	for lado: String in _bracos:
		var k: Dictionary = _bracos[lado]
		k.solto_vel = k.solto_vel * 0.7 - k.solto * 0.3 - (_mao_vel[lado].x * k.s * 0.006 + foi.x * 0.008) * k.pendura
		k.solto = clampf(k.solto + k.solto_vel, -0.7, 0.7)
		if absf(k.solto) > 0.001:
			_dobrar(lado)


## Quem fala mexe as mãos, se o guião não lhes der outra coisa para fazer.
func _animar_maos_a_falar() -> void:
	if _bracos.is_empty() or not _sequencia.is_empty() or _seq_falta > 0:
		return
	if _mao_solta != "" and (_fala == "" or _passo >= _mexe_maos_em):
		_alvo_mao[_mao_solta] = _mao_guardada
		_mao_solta = ""
		_mexe_maos_em = _passo + _acaso.randi_range(5, 14)
	elif _fala != "" and _passo >= _mexe_maos_em:
		# Só a mão que está caída e sem fazer falta.
		var livres := _bracos.keys().filter(func(l: String) -> bool: return _alvo_mao[l].y < -70.0 and _alvo_mao[l].x > 0.0)
		if livres.is_empty():
			return
		_mao_solta = livres[_acaso.randi() % livres.size()]
		_mao_guardada = _alvo_mao[_mao_solta]
		_alvo_mao[_mao_solta] = CONVERSA[_acaso.randi() % CONVERSA.size()]
		_mexe_maos_em = _passo + _acaso.randi_range(6, 13)


func _animar_cochicho() -> void:
	if _cochicho <= 0:
		return
	_cochicho -= 1
	cabeca.rotation.z -= deg_to_rad(6.0) * _cochicho_lado
	cabeca.position.x = 9.0 * _cochicho_lado * Recorte.ESCALA
	if _fala == "":
		cara.boca = COCHICHO[_acaso.randi() % COCHICHO.size()] if _cochicho > 0 else ""
	if _cochicho == 0:
		_olhar_novo = _direccao(_alvo_olhar)


func _animar_aceno() -> void:
	if _acena == "":
		return
	var onda: float = [0.0, 1.0, 1.0, 0.0, -0.4, 0.0, 1.0, 1.0, 0.0, 0.0][_acena_passo]
	if _acena == "sim":
		cabeca.position.y -= 11.0 * onda * Recorte.ESCALA
	else:
		cabeca.position.x += [0.0, -9.0, -9.0, 0.0, 9.0, 9.0, 0.0, -9.0, -5.0, 0.0][_acena_passo] * Recorte.ESCALA
	_acena_passo += 1
	if _acena_passo >= 10:
		_acena = ""


# --- Braços ----------------------------------------------------------------

func _montar_bracos(paleta: Dictionary) -> void:
	var b: Dictionary = dados.get("bracos", {})
	if b.is_empty():
		return
	var comp: Array = b.get("comprimento", [85, 68])
	var larg: float = b.get("largura", 44)
	# Braços soltos: só se vêem as mãos, no ar.
	var soltos: bool = b.get("soltos", false)
	var m: Dictionary = b.get("mao", {})
	var raio: float = m.get("raio", 20)
	# Há quem só tenha uma mão: "lados": ["dir"].
	for lado: String in b.get("lados", ["esq", "dir"]):
		var s := -1.0 if lado == "esq" else 1.0
		var frente: float = b.get("z_" + lado, 0)
		var ombro := _grupo("Braco_" + lado, Z_BRACOS + frente)
		ombro.position += Vector3(s * float(b.ombro[0]), b.ombro[1], 0) * Recorte.ESCALA
		if not soltos:
			Recorte.peca({"linha": [[0, 0], [comp[0], 0]], "largura": larg, "cor": b.cor}, ombro, paleta, 0)
		var cotovelo := Node3D.new()
		cotovelo.position = Vector3(comp[0], 0, 0) * Recorte.ESCALA
		ombro.add_child(cotovelo)
		if not soltos:
			Recorte.peca({"linha": [[0, 0], [float(comp[1]) - 14.0, 0]], "largura": larg * 0.92, "cor": b.cor}, cotovelo, paleta, 1.5)
		var mao := Node3D.new()
		mao.position = Vector3(comp[1], 0, 0) * Recorte.ESCALA
		cotovelo.add_child(mao)
		if m.has("pecas"):
			var forma := Node3D.new()
			forma.scale.x = s
			mao.add_child(forma)
			Recorte.montar(m.pecas, forma, paleta, 7)
		else:
			Recorte.peca({"elipse": [0, 0, raio, raio], "lados": 11 if m.is_empty() else 24, "cor": m.get("cor", "pele")}, mao, paleta, 7)
		var objecto := Node3D.new()
		mao.add_child(objecto)
		if b.get("dedo", "") == lado:
			Recorte.peca({"linha": [[s * 10, 0], [s * 68, 0]], "largura": 17, "cor": "pele"}, objecto, paleta, 9)
		_bracos[lado] = {"s": s, "a": float(comp[0]), "b": float(comp[1]), "ombro": ombro, "cotovelo": cotovelo, "objecto": objecto,
			"ang": 0.0, "z": ombro.position.z, "z_frente": ombro.position.z, "solto": 0.0, "solto_vel": 0.0, "pendura": 0.0,
			"nome": "", "tamanho": 0.0, "coisa": null}
		if b.has("segura_" + lado):
			segurar(lado, b["segura_" + lado])
		_bracos[lado].ang = deg_to_rad(float(b.get("angulo_" + lado, 0)))


func _por_maos(g: Dictionary) -> void:
	for lado: String in _bracos:
		if g.has(lado):
			_pedido[lado] = g[lado]
			_alvo_mao[lado] = _sitio(lado, g[lado])


## [para fora, para cima] a partir do ombro, ou {"na": "cabeca", "em": [para fora, para cima]}
## a partir do meio da cabeça ou do peito, que ficam em sítios diferentes em cada boneco.
func _sitio(lado: String, d: Variant) -> Vector2:
	if d is Array:
		# De lado não há "para dentro": os dois braços vão para a frente.
		return Vector2(absf(d[0]), d[1]) if _perfil else Recorte.v2(d)
	var ombro: Array = dados.bracos.ombro
	if _perfil:
		ombro = [-4.0, ombro[1]]
	var meio := float(dados.cabeca.y) if d.na == "cabeca" else float(ombro[1]) - 60.0
	return Recorte.v2(d.em) + Vector2(-float(ombro[0]), meio - float(ombro[1]))


## Para as mãos chegarem à cara têm de passar à frente da cabeça.
func _bracos_a_frente(sim: bool) -> void:
	for lado: String in _bracos:
		_bracos[lado].ombro.position.z = _bracos[lado].z + (0.55 if sim else 0.0)


## Dada a mão, encontra o cotovelo. Dos dois sítios possíveis, fica o que está
## mais para fora e para baixo.
func _dobrar(lado: String) -> void:
	var k: Dictionary = _bracos[lado]
	var t: Vector2 = _mao[lado] + _baloico
	if _pernas.marcha > 0.0:
		# Braço caído balança ao contrário da perna do mesmo lado; braço ocupado mexe-se pouco.
		var solto := smoothstep(-40.0, -95.0, _mao[lado].y)
		t = t.rotated(deg_to_rad(float(_pernas.estilo.bracos)) * _pernas.balanco * lerpf(0.12, 1.0, solto))
	var d := clampf(t.length(), absf(k.a - k.b) + 1.0, k.a + k.b - 1.0)
	var base := t.angle()
	var abre := acos(clampf((k.a * k.a + d * d - k.b * k.b) / (2.0 * k.a * d), -1.0, 1.0))
	var c1 := Vector2.from_angle(base + abre) * float(k.a)
	var c2 := Vector2.from_angle(base - abre) * float(k.a)
	var fora := -1.0 if _perfil else 1.0
	var cot := c1 if c1.x * fora - c1.y > c2.x * fora - c2.y else c2
	var mao := t.normalized() * d
	var espelho := Vector2(k.s, 1)
	var ang_a := (cot * espelho).angle()
	var ang_b := ((mao - cot) * espelho).angle()
	k.ombro.rotation.z = ang_a
	k.cotovelo.rotation.z = ang_b - ang_a
	k.objecto.rotation.z = float(k.ang) - ang_b + k.solto


func _grupo(nome: String, z: float) -> Node3D:
	var no := Node3D.new()
	no.name = nome
	no.set_meta("recorte", true)
	no.position.z = z * Recorte.ESCALA
	_tronco.add_child(no)
	return no


## Para um retrato: com as mãos soltas, apareciam sozinhas no fundo da imagem.
func esconder_bracos() -> void:
	for lado: String in _bracos:
		_bracos[lado].ombro.hide()
