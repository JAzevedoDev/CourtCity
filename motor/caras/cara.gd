@tool
class_name Cara
extends Node3D
## Olhos, pálpebras, sobrancelhas, nariz e boca. Iguais em todos os personagens.
## As receitas estão em expressoes.json e bocas.json.

const RAIO := 33.0
const AFASTAMENTO := 37.0
const OLHO_DE_LADO := 48.0
const BOCA_DE_LADO := 50.0
const CURSO_PUPILA := Vector2(17, 13)
const TINTA := Color("#241d33")
const BRANCO := Color("#f7f4ea")

static var _expressoes: Dictionary
static var _bocas: Dictionary

var expressao := "neutro"
var boca := ""
## Bocas com os cantos para baixo, para falar zangado.
var boca_zangada := false
var olhos_fechados := false
## Quanto abre a boca de quem fala. As bocas de expressão ficam sempre iguais.
var abertura := 1.0
## De -1 a 1 em cada eixo.
var olhar := Vector2.ZERO

## De lado: 1 virado para a direita, -1 para a esquerda, 0 de frente. Vê-se um olho só.
var perfil := 0:
	set(v):
		if perfil != v:
			perfil = v
			_boca_actual = ""
			_por_nariz()
			actualizar()

var _cfg: Dictionary
var _paleta: Dictionary
var _pele: Color
var _pupilas: Array[Node3D] = []
var _brancos: Array[Node3D] = []
var _nariz: Node3D
var _palpebras: Node3D
var _sobrancelhas: Node3D
var _boca: Node3D
var _extras: Node3D
var _boca_actual := ""


static func _pasta() -> String:
	return (Cara as Script).resource_path.get_base_dir()


static func expressoes() -> Dictionary:
	if _expressoes.is_empty():
		_expressoes = Recorte.ler_json(_pasta().path_join("expressoes.json"))
	return _expressoes


static func bocas() -> Dictionary:
	if _bocas.is_empty():
		_bocas = Recorte.ler_json(_pasta().path_join("bocas.json"))
	return _bocas


func montar(cfg: Dictionary, pele: Color, paleta: Dictionary) -> void:
	_cfg = cfg
	_pele = pele
	_paleta = paleta.duplicate()
	_paleta.merge({"labio": "#4a1a22", "dente": "#f7f4ea", "lingua": "#d2605a",
		"sombra_pele": pele.darkened(0.14).to_html(false), "labio_claro": "#a5574f"})
	var olhos := _grupo(0)
	for lado in [-1, 1]:
		var branco := Recorte.folha([Recorte.elipse(Vector2.ZERO, Vector2(RAIO, RAIO))], BRANCO)
		branco.position = _em(lado * AFASTAMENTO, _olhos_y())
		olhos.add_child(branco)
		_brancos.append(branco)
		var pupila := Recorte.folha([Recorte.elipse(Vector2.ZERO, Vector2(10.5, 10.5), 8)], TINTA, 1.6)
		olhos.add_child(pupila)
		_pupilas.append(pupila)
	_palpebras = _grupo(5.5)
	_sobrancelhas = _grupo(6)
	_boca = _grupo(3)
	_extras = _grupo(9)
	_nariz = _grupo(8)
	var n: Array = cfg.get("nariz", [13, 12])
	Recorte.peca({"elipse": [0, _olhos_y() - 31, n[0], n[1]], "lados": 10, "cor": "sombra_pele"}, _nariz, _paleta, 0)
	mostrar(expressao)


func mostrar(nome: String) -> void:
	if not expressoes().has(nome):
		push_error("Expressão desconhecida: %s" % nome)
		return
	expressao = nome
	actualizar()


## Volta a pôr as peças no sítio. É chamada a cada passo da animação.
func actualizar() -> void:
	if _palpebras == null:
		return
	var r: Dictionary = expressoes()[expressao]
	_por_pupilas(r)
	_por_palpebras(r)
	_por_sobrancelhas(r)
	_por_boca(boca if boca != "" else str(r.boca))
	_por_extras(r)


func _olho_x(lado: int) -> float:
	return lado * AFASTAMENTO if perfil == 0 else perfil * OLHO_DE_LADO


func _ve_se(lado: int) -> bool:
	return perfil == 0 or lado == perfil


## De lado, o nariz sai da cara.
func _por_nariz() -> void:
	if _nariz:
		_nariz.position.x = perfil * float(_cfg.get("perfil_x", 94)) * Recorte.ESCALA
		_nariz.scale = Vector3.ONE * (1.3 if perfil else 1.0)


func _por_pupilas(r: Dictionary) -> void:
	var o := (olhar + Recorte.v2(r.get("olhar", [0, 0]))).limit_length(1.0)
	if perfil:
		o.x = (0.35 + 0.65 * absf(o.x)) * perfil
	for i in 2:
		var lado := -1 if i == 0 else 1
		_pupilas[i].visible = _ve_se(lado)
		_brancos[i].visible = _ve_se(lado)
		_brancos[i].position.x = _olho_x(lado) * Recorte.ESCALA
		_pupilas[i].position = _em(_olho_x(lado) + o.x * CURSO_PUPILA.x, _olhos_y() + o.y * CURSO_PUPILA.y, 3)
		_pupilas[i].scale = Vector3.ONE * float(r.get("pupila", 1.0))


func _por_palpebras(r: Dictionary) -> void:
	var chave := "%s %s %d" % [expressao, olhos_fechados, perfil]
	if _palpebras.get_meta("chave", "") == chave:
		return
	_palpebras.set_meta("chave", chave)
	_limpar(_palpebras)
	var cima := _par(r.get("palpebras", 0))
	var baixo := _par(r.get("baixo", 0))
	var inclina := _par(r.get("inclina", 0))
	var cor := _pele.darkened(0.12)
	for i in 2:
		var lado := -1 if i == 0 else 1
		if not _ve_se(lado):
			continue
		var c := Vector2(_olho_x(lado), _olhos_y())
		if olhos_fechados or cima[i] >= 0.97:
			Recorte.peca({"elipse": [c.x, c.y, RAIO + 2, RAIO + 2], "cor": cor.to_html(false)}, _palpebras, {}, 0)
			Recorte.peca({"linha": [[c.x - 27, c.y - 4], [c.x - 12, c.y - 14], [c.x + 12, c.y - 14], [c.x + 27, c.y - 4]],
				"largura": 6, "cor": TINTA.to_html(false)}, _palpebras, {}, 3)
			continue
		# Inclinação positiva = zangado: a pálpebra desce para o nariz.
		_palpebra(c, cima[i], deg_to_rad(inclina[i]) * lado, true, cor)
		_palpebra(c, baixo[i], 0.0, false, cor)


func _palpebra(c: Vector2, tapa: float, ang: float, de_cima: bool, cor: Color) -> void:
	if tapa <= 0.0:
		return
	var r := RAIO + 2.0
	var s := 1.0 if de_cima else -1.0
	var altura := s * (r - 2.0 * r * tapa)
	var dir := Vector2.RIGHT.rotated(ang)
	var meio := Vector2(0, altura)
	var corte := PackedVector2Array([meio - dir * 100, meio + dir * 100,
		meio + dir * 100 + Vector2(0, 100 * s), meio - dir * 100 + Vector2(0, 100 * s)])
	var polis: Array[PackedVector2Array] = []
	for p in Geometry2D.intersect_polygons(Recorte.elipse(Vector2.ZERO, Vector2(r, r)), corte):
		polis.append(p)
	if polis.is_empty():
		return
	var no := Recorte.folha(polis, cor)
	no.position = _em(c.x, c.y, 0.0 if de_cima else 0.4)
	_palpebras.add_child(no)
	if de_cima:
		var meia := maxf(sqrt(maxf(r * r - altura * altura, 0.0)), 14.0) + 2.0
		var traco := Recorte.folha(Recorte.linha(PackedVector2Array([meio - dir * meia, meio + dir * meia]), 5.0, false), TINTA)
		traco.position = _em(c.x, c.y, 1.5)
		_palpebras.add_child(traco)


func _por_sobrancelhas(r: Dictionary) -> void:
	if not _cfg.has("sobrancelha"):
		return
	var cor := Recorte.ler_cor(_cfg.sobrancelha, _paleta)
	if _sobrancelhas.get_child_count() == 0:
		var g: float = _cfg.get("grossura", 11)
		for i in 2:
			_sobrancelhas.add_child(Recorte.folha(Recorte.linha(PackedVector2Array([Vector2(-24, 0), Vector2(24, 0)]), g), cor))
	var sobe := _par(r.get("sobe", 0))
	var ang := _par(r.get("sobrancelhas", 0))
	for i in 2:
		var lado := -1 if i == 0 else 1
		var no: Node3D = _sobrancelhas.get_child(i)
		no.visible = _ve_se(lado)
		no.position = _em(_olho_x(lado) + lado, _olhos_y() + float(_cfg.get("sobrancelha_y", 50)) + sobe[i])
		no.rotation.z = deg_to_rad(ang[i]) * lado


func _por_boca(nome: String) -> void:
	_boca.scale.y = abertura if boca != "" and not nome in ["fechada", "mbp"] else 1.0
	var chave := nome + ("!" if boca_zangada else "")
	if chave == _boca_actual:
		return
	if not bocas().has(nome):
		push_error("Boca desconhecida: %s" % nome)
		return
	_boca_actual = chave
	_limpar(_boca)
	_boca.scale.x = 0.62 if perfil else 1.0
	_boca.position = _em(float(_cfg.get("boca_x", 0)) + perfil * BOCA_DE_LADO, float(_cfg.get("boca_y", _olhos_y() - 70)), 3)
	var z := 0.0
	for d: Dictionary in bocas()[nome]:
		var polis := Recorte.poligonos(d)
		if boca_zangada:
			for p in polis.size():
				for q in polis[p].size():
					var v := polis[p][q]
					polis[p][q].y = v.y + 7.0 - v.x * v.x * 0.013
		for desvio: Array in d.get("vezes", [[0, 0]]):
			var no := Recorte.folha(polis, Recorte.ler_cor(d.cor, _paleta), 1.5)
			no.position = _em(desvio[0], desvio[1], z)
			_boca.add_child(no)
		z += 1.6


func _por_extras(r: Dictionary) -> void:
	if _extras.get_meta("chave", "") == expressao:
		return
	_extras.set_meta("chave", expressao)
	_limpar(_extras)
	Recorte.montar(r.get("extras", []), _extras, _paleta)
	_extras.position.y = _olhos_y() * Recorte.ESCALA


func _olhos_y() -> float:
	return float(_cfg.get("olhos_y", 5))


func _em(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x, y, z) * Recorte.ESCALA


func _grupo(z: float) -> Node3D:
	var no := Node3D.new()
	no.position.z = z * Recorte.ESCALA
	add_child(no)
	return no


## Um valor serve para os dois olhos; dois valores são [esquerdo, direito].
func _par(v: Variant) -> Array:
	return v if v is Array else [v, v]


func _limpar(no: Node) -> void:
	for f in no.get_children():
		no.remove_child(f)
		f.queue_free()
