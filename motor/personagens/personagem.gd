@tool
class_name Personagem
extends Node3D
## Um boneco de cartolina, montado a partir de elenco/<id>.json.
## Mexe-se a 12 imagens por segundo, como stop-motion.

const PASSO_TEMPO := 1.0 / 12.0
const Z_CORPO := 8.0
const Z_BRACOS := 30.0
const Z_CABECA := 40.0

@export var id := "graca":
	set(v):
		id = v
		if is_inside_tree():
			montar()
@export var expressao := "":
	set(v):
		expressao = v
		if cara and v != "":
			cara.mostrar(v)

var dados: Dictionary
var cara: Cara
var cabeca: Node3D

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
var _fala := ""
var _fala_passo := 0
var _fala_bocas: PackedStringArray = []


func _ready() -> void:
	montar()


func montar() -> void:
	for f in get_children():
		if f.has_meta("recorte"):
			remove_child(f)
			f.queue_free()
	_bracos.clear()
	cara = null
	dados = Recorte.ler_json("res://elenco/%s.json" % id)
	if dados.is_empty():
		return
	_acaso.seed = hash(id)
	_pisca_em = _acaso.randi_range(15, 50)
	var paleta: Dictionary = dados.get("cores", {}).duplicate()
	paleta["pele"] = dados.pele

	var corpo := _grupo("Corpo", 0)
	Recorte.montar(dados.get("tras", []), corpo, paleta, -6)
	Recorte.montar(dados.get("pernas", []), corpo, paleta, 0)
	Recorte.montar(dados.get("corpo", []), corpo, paleta, Z_CORPO)

	cabeca = _grupo("Cabeca", Z_CABECA)
	cabeca.position.y = float(dados.cabeca.y) * Recorte.ESCALA
	Recorte.montar(dados.cabeca.get("tras", []), cabeca, paleta, -Z_CABECA + 2)
	var pecas: Array = dados.cabeca.get("pecas", [])
	Recorte.montar(pecas, cabeca, paleta)
	var z_cara := Recorte.PASSO * pecas.size() + 1.0
	cara = Cara.new()
	cara.name = "Cara"
	cara.position.z = z_cara * Recorte.ESCALA
	cara.expressao = expressao if expressao != "" else str(dados.get("expressao", "neutro"))
	cabeca.add_child(cara)
	cara.montar(dados.cara, Color.html(str(dados.pele)), paleta)
	Recorte.montar(dados.cabeca.get("frente", []), cabeca, paleta, z_cara + float(dados.cabeca.get("frente_z", 19)))

	_montar_bracos(paleta)
	gesto("repouso")
	if dados.has("pose"):
		_por_maos(dados.pose)
	_mao = _alvo_mao.duplicate()
	for lado: String in _bracos:
		_dobrar(lado)


# --- O que o guião pode pedir ----------------------------------------------

func mostrar(nome: String) -> void:
	expressao = nome


## Gestos gerais em motor/personagens/gestos.json; os de cada boneco, em "gestos".
func gesto(nome: String) -> void:
	var todos: Dictionary = dados.get("gestos", {})
	if not todos.has(nome):
		todos = Recorte.ler_json("res://motor/personagens/gestos.json")
	if todos.has(nome):
		_por_maos(todos[nome])
	else:
		push_error("Gesto desconhecido: %s" % nome)


## Volta à pose com que o boneco entra em cena.
func pose_inicial() -> void:
	gesto("repouso")
	_por_maos(dados.get("pose", {}))


func olhar_para(alvo: Node3D) -> void:
	_alvo_olhar = alvo
	_olhar_novo = Vector2.ZERO
	if alvo:
		var destino := alvo.global_position
		if alvo is Personagem and alvo.cabeca:
			destino = alvo.cabeca.global_position
		var d := destino - cabeca.global_position
		_olhar_novo = Vector2(d.x, d.y).normalized() * minf(Vector2(d.x, d.y).length() / 2.0, 1.0)
	# Cada um reage com o seu atraso.
	_olhar_em = _passo + _acaso.randi_range(1, 5)


## Abre e fecha a boca a partir do texto. Serve para ensaiar sem áudio.
func falar(texto: String, zangado := false) -> void:
	_fala = texto
	_fala_bocas = bocas_do_texto(texto)
	_fala_passo = 0
	cara.boca_zangada = zangado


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

	if _passo >= _olhar_em:
		cara.olhar = cara.olhar.lerp(_olhar_novo, 0.6)

	if _fala != "":
		if _fala_passo >= _fala_bocas.size():
			_fala = ""
			cara.boca = ""
			cara.boca_zangada = false
		else:
			cara.boca = _fala_bocas[_fala_passo]
			_fala_passo += 1
	# Quem fala dá saltinhos.
	cabeca.position.y = (float(dados.cabeca.y) + (3.0 if _fala != "" and _passo % 4 < 2 else 0.0)) * Recorte.ESCALA
	cara.actualizar()

	for lado: String in _bracos:
		if not _mao[lado].is_equal_approx(_alvo_mao[lado]):
			_mao[lado] = _mao[lado].lerp(_alvo_mao[lado], 0.5)
			if _mao[lado].distance_to(_alvo_mao[lado]) < 1.0:
				_mao[lado] = _alvo_mao[lado]
			_dobrar(lado)


# --- Braços ----------------------------------------------------------------

func _montar_bracos(paleta: Dictionary) -> void:
	var b: Dictionary = dados.get("bracos", {})
	if b.is_empty():
		return
	var comp: Array = b.get("comprimento", [85, 68])
	var larg: float = b.get("largura", 44)
	for lado: String in ["esq", "dir"]:
		var s := -1.0 if lado == "esq" else 1.0
		var frente: float = b.get("z_" + lado, 0)
		var ombro := _grupo("Braco_" + lado, Z_BRACOS + frente)
		ombro.position += Vector3(s * float(b.ombro[0]), b.ombro[1], 0) * Recorte.ESCALA
		Recorte.peca({"linha": [[0, 0], [comp[0], 0]], "largura": larg, "cor": b.cor}, ombro, paleta, 0)
		var cotovelo := Node3D.new()
		cotovelo.position = Vector3(comp[0], 0, 0) * Recorte.ESCALA
		ombro.add_child(cotovelo)
		Recorte.peca({"linha": [[0, 0], [float(comp[1]) - 14.0, 0]], "largura": larg * 0.92, "cor": b.cor}, cotovelo, paleta, 1.5)
		var mao := Node3D.new()
		mao.position = Vector3(comp[1], 0, 0) * Recorte.ESCALA
		cotovelo.add_child(mao)
		Recorte.peca({"elipse": [0, 0, 20, 20], "lados": 11, "cor": "pele"}, mao, paleta, 7)
		var objecto := Node3D.new()
		mao.add_child(objecto)
		if b.get("dedo", "") == lado:
			Recorte.peca({"linha": [[s * 10, 0], [s * 68, 0]], "largura": 17, "cor": "pele"}, objecto, paleta, 9)
		if b.has("segura_" + lado):
			var nome: String = b["segura_" + lado]
			var ad := Recorte.ler_json("res://aderecos/%s.json" % nome)
			Recorte.montar(ad.get("tras", []), objecto, ad.get("cores", {}), 4)
			Recorte.montar(ad.get("frente", []), objecto, ad.get("cores", {}), 10)
		_bracos[lado] = {"s": s, "a": float(comp[0]), "b": float(comp[1]), "ombro": ombro, "cotovelo": cotovelo, "objecto": objecto,
			"ang": deg_to_rad(float(b.get("angulo_" + lado, 0)))}


func _por_maos(g: Dictionary) -> void:
	for lado: String in ["esq", "dir"]:
		if g.has(lado):
			_alvo_mao[lado] = Recorte.v2(g[lado])


## Dada a mão, encontra o cotovelo. Dos dois sítios possíveis, fica o que está
## mais para fora e para baixo.
func _dobrar(lado: String) -> void:
	var k: Dictionary = _bracos[lado]
	var t: Vector2 = _mao[lado]
	var d := clampf(t.length(), absf(k.a - k.b) + 1.0, k.a + k.b - 1.0)
	var base := t.angle()
	var abre := acos(clampf((k.a * k.a + d * d - k.b * k.b) / (2.0 * k.a * d), -1.0, 1.0))
	var c1 := Vector2.from_angle(base + abre) * float(k.a)
	var c2 := Vector2.from_angle(base - abre) * float(k.a)
	var cot := c1 if c1.x - c1.y > c2.x - c2.y else c2
	var mao := t.normalized() * d
	var espelho := Vector2(k.s, 1)
	var ang_a := (cot * espelho).angle()
	var ang_b := ((mao - cot) * espelho).angle()
	k.ombro.rotation.z = ang_a
	k.cotovelo.rotation.z = ang_b - ang_a
	k.objecto.rotation.z = float(k.ang) - ang_b


func _grupo(nome: String, z: float) -> Node3D:
	var no := Node3D.new()
	no.name = nome
	no.set_meta("recorte", true)
	no.position.z = z * Recorte.ESCALA
	add_child(no)
	return no
