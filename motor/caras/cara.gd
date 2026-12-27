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
const SANGUE := Color("#d3262b")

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
## Centro, medida (1 é o olho normal) e lado (-1, 0 ou 1) de cada olho.
var _olhos: Array[Dictionary] = []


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
	var traco: Dictionary = _paleta.get("_traco", {})
	# O traço é para as peças do corpo. Na cara só os olhos levam contorno.
	_paleta.erase("_traco")
	_ler_olhos()
	var olhos := _grupo(0)
	var lados := 16 if traco.is_empty() else 32
	for o in _olhos:
		var branco: Node3D = null
		if _com_branco():
			var raio: Vector2 = o.medida * RAIO
			branco = Recorte.folha([_forma(raio, o.lado, lados)], BRANCO)
			branco.position = _em(o.em.x, o.em.y)
			olhos.add_child(branco)
			if traco.get("contorno", 0) > 0:
				var grossura := float(_cfg.get("aro", 9))
				var fora: Array[PackedVector2Array] = [Recorte.elipse(Vector2.ZERO, raio + Vector2.ONE * grossura, lados)]
				if _amendoados():
					fora = Recorte.engrossar([_forma(raio, o.lado, lados)], grossura)
				var aro := Recorte.folha(fora,
					Recorte.ler_cor(traco.get("cor_contorno", TINTA.to_html(false)), _paleta))
				aro.position = _em(0, 0, -0.3)
				branco.add_child(aro)
			if _cfg.get("veias", false):
				_por_veias(branco, raio)
		_brancos.append(branco)
		var grande: float = 10.5 * float(_cfg.get("pupila", 1.0)) * maxf(1.0, o.medida.x)
		var pupila := Recorte.folha([Recorte.elipse(Vector2.ZERO, Vector2(grande, grande), 8 if traco.is_empty() else 20)], TINTA, 1.6)
		olhos.add_child(pupila)
		_pupilas.append(pupila)
	_palpebras = _grupo(5.5)
	_sobrancelhas = _grupo(6)
	_boca = _grupo(3)
	_extras = _grupo(9)
	if cfg.get("nariz", true):
		_nariz = _grupo(8)
		var n: Array = cfg.get("nariz", [13, 12])
		Recorte.peca({"elipse": [cfg.get("nariz_x", 0), _olhos_y() - 31, n[0], n[1]], "lados": 10, "cor": "sombra_pele"}, _nariz, _paleta, 0)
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


func _olho_x(i: int) -> float:
	return _olhos[i].em.x if perfil == 0 else perfil * OLHO_DE_LADO


## De lado só se vê um olho: o que estiver mais para esse lado.
func _ve_se(i: int) -> bool:
	if perfil == 0:
		return true
	for o in _olhos:
		if o.em.x * perfil > _olhos[i].em.x * perfil:
			return false
	return true


## De lado, o nariz sai da cara.
func _por_nariz() -> void:
	if _nariz:
		_nariz.position.x = perfil * float(_cfg.get("perfil_x", 94)) * Recorte.ESCALA
		_nariz.scale = Vector3.ONE * (1.3 if perfil else 1.0)


func _por_pupilas(r: Dictionary) -> void:
	var o := (olhar + Recorte.v2(r.get("olhar", [0, 0]))).limit_length(1.0)
	if perfil:
		o.x = (0.35 + 0.65 * absf(o.x)) * perfil
	for i in _pupilas.size():
		var olho := _olhos[i]
		var curso: Vector2 = CURSO_PUPILA * olho.medida * (1.0 if _com_branco() else 0.35)
		_pupilas[i].visible = _ve_se(i) and (_com_branco() or not _de_olhos_fechados(r, i))
		if _brancos[i]:
			_brancos[i].visible = _ve_se(i)
			_brancos[i].position.x = _olho_x(i) * Recorte.ESCALA
		_pupilas[i].position = _em(_olho_x(i) + o.x * curso.x, olho.em.y + o.y * curso.y, 3)
		_pupilas[i].scale = Vector3.ONE * float(r.get("pupila", 1.0))
		if _amendoados():
			_cortar_pupila(i, o * curso, float(r.get("pupila", 1.0)))


func _por_palpebras(r: Dictionary) -> void:
	var chave := "%s %s %d" % [expressao, olhos_fechados, perfil]
	if _palpebras.get_meta("chave", "") == chave:
		return
	_palpebras.set_meta("chave", chave)
	_limpar(_palpebras)
	var cima := _par(r.get("palpebras", 0))
	var baixo := _par(r.get("baixo", 0))
	if _amendoados():
		# Um olho destes já é baixo: com as pálpebras inteiras, um desconfiado ficava sem olho.
		cima = cima.map(func(v: float) -> float: return v if v <= 0.2 or v >= 0.97 else 0.2 + (v - 0.2) * 0.5)
		baixo = baixo.map(func(v: float) -> float: return minf(v, 0.12))
	var inclina := _par(r.get("inclina", 0))
	var cor := _pele.darkened(0.12)
	for i in _olhos.size():
		if not _ve_se(i):
			continue
		var olho := _olhos[i]
		var par := i % 2
		var x := _olho_x(i)
		var fechado := _de_olhos_fechados(r, i)
		if not _com_branco():
			if fechado:
				Recorte.peca({"linha": [[x - 15, olho.em.y], [x + 15, olho.em.y]], "largura": 7, "cor": TINTA.to_html(false)}, _palpebras, {}, 0)
			continue
		# A pálpebra faz-se para o olho normal e estica-se até à medida deste.
		var no := Node3D.new()
		no.position = _em(x, olho.em.y)
		no.scale = Vector3(olho.medida.x, olho.medida.y, 1)
		_palpebras.add_child(no)
		if fechado:
			no.add_child(Recorte.folha([_forma(Vector2.ONE * (RAIO + 2), olho.lado, 16)], cor))
			Recorte.peca({"linha": [[-27, -4], [-12, -14], [12, -14], [27, -4]],
				"largura": 6, "cor": TINTA.to_html(false)}, no, {}, 3)
			continue
		# Inclinação positiva = zangado: a pálpebra desce para o nariz.
		_palpebra(no, cima[par], deg_to_rad(inclina[par]) * olho.lado, true, cor, olho.lado)
		_palpebra(no, baixo[par], 0.0, false, cor, olho.lado)


func _palpebra(pai: Node3D, tapa: float, ang: float, de_cima: bool, cor: Color, lado: float) -> void:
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
	var olho := _forma(Vector2(r, r), lado, 16)
	for p in Geometry2D.intersect_polygons(olho, corte):
		polis.append(p)
	if polis.is_empty():
		return
	var no := Recorte.folha(polis, cor)
	no.position = _em(0, 0, 0.0 if de_cima else 0.4)
	pai.add_child(no)
	if de_cima:
		var meia := maxf(sqrt(maxf(r * r - altura * altura, 0.0)), 14.0) + 2.0
		var borda := PackedVector2Array([meio - dir * meia, meio + dir * meia])
		if _amendoados():
			# O amendoado não é redondo: o traço vai de um lado ao outro do próprio olho.
			var dentro := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([meio - dir * 100, meio + dir * 100]), olho)
			if dentro.is_empty():
				return
			borda = dentro[0]
		var traco := Recorte.folha(Recorte.linha(borda, 5.0, false), TINTA)
		traco.position = _em(0, 0, 1.5)
		pai.add_child(traco)


func _por_sobrancelhas(r: Dictionary) -> void:
	if not _cfg.has("sobrancelha"):
		return
	var cor := Recorte.ler_cor(_cfg.sobrancelha, _paleta)
	if _sobrancelhas.get_child_count() == 0:
		var g: float = _cfg.get("grossura", 11)
		for o in _olhos:
			var meia: float = 24.0 * o.medida.x
			_sobrancelhas.add_child(Recorte.folha(Recorte.linha(PackedVector2Array([Vector2(-meia, 0), Vector2(meia, 0)]), g), cor))
	var sobe := _par(r.get("sobe", 0))
	var ang := _par(r.get("sobrancelhas", 0))
	for i in _olhos.size():
		var olho := _olhos[i]
		var no: Node3D = _sobrancelhas.get_child(i)
		no.visible = _ve_se(i)
		no.position = _em(_olho_x(i) + olho.lado, olho.em.y + float(_cfg.get("sobrancelha_y", 50)) + sobe[i % 2] + (olho.medida.y - 1.0) * RAIO)
		no.rotation.z = deg_to_rad(ang[i % 2]) * olho.lado


func _por_boca(nome: String) -> void:
	var medida := Recorte.v2(_cfg.get("boca_medida", [1, 1]))
	_boca.scale = Vector3(medida.x * (0.62 if perfil else 1.0), medida.y * (abertura if boca != "" and not nome in ["fechada", "mbp"] else 1.0), 1)
	var chave := nome + ("!" if boca_zangada else "")
	if chave == _boca_actual:
		return
	if not bocas().has(nome):
		push_error("Boca desconhecida: %s" % nome)
		return
	_boca_actual = chave
	_limpar(_boca)
	_boca.position = _em(float(_cfg.get("boca_x", 0)) * (0.0 if perfil else 1.0) + perfil * BOCA_DE_LADO, float(_cfg.get("boca_y", _olhos_y() - 70)), 3)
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


## "olhos": [[x, y, raio_x, raio_y], …], tantos quantos forem. Sem isso, os dois olhos do costume.
func _ler_olhos() -> void:
	_olhos.clear()
	var lista: Array = _cfg.get("olhos", [[-AFASTAMENTO, _olhos_y(), RAIO, RAIO], [AFASTAMENTO, _olhos_y(), RAIO, RAIO]])
	for i in lista.size():
		var o: Array = lista[i]
		_olhos.append({"em": Vector2(o[0], o[1]), "medida": Vector2(o[2], o[3]) / RAIO,
			"lado": 0.0 if lista.size() == 1 else (-1.0 if i % 2 == 0 else 1.0)})


## Um olho amendoado pode ser mais baixo do que a pupila: corta-se o que saía para fora dele.
func _cortar_pupila(i: int, desvio: Vector2, medida: float) -> void:
	var olho := _olhos[i]
	var no: MeshInstance3D = _pupilas[i]
	no.position = _em(_olho_x(i), olho.em.y, 3)
	no.scale = Vector3.ONE
	var chave := "%.1f %.1f %.2f" % [desvio.x, desvio.y, medida]
	if no.get_meta("corte", "") == chave:
		return
	no.set_meta("corte", chave)
	var grande: float = 10.5 * float(_cfg.get("pupila", 1.0)) * maxf(1.0, olho.medida.x) * medida
	var polis: Array[PackedVector2Array] = []
	var dentro: Array[PackedVector2Array] = [_forma(olho.medida * RAIO, olho.lado, 32)]
	if _brancos[i] != null and _brancos[i].get_child_count() > 0:
		# Entra um pouco no contorno do olho. Cortada à justa, via-se uma linha de pontinhos brancos.
		dentro = Recorte.engrossar(dentro, 1.0)
	for forma in dentro:
		polis.append_array(Geometry2D.intersect_polygons(Recorte.elipse(desvio, Vector2(grande, grande), 24), forma))
	no.mesh = Recorte.malha(polis, 1.6) if not polis.is_empty() else null


func _amendoados() -> bool:
	return _cfg.get("amendoados", false)


## O feitio do olho: elipse ou, com "amendoados": true, em bico dos dois lados, com o canto de fora
## um pouco mais alto. "lado" é -1 no olho esquerdo e 1 no direito.
func _forma(raio: Vector2, lado: float, lados: int) -> PackedVector2Array:
	if not _amendoados():
		return Recorte.elipse(Vector2.ZERO, raio, lados)
	var p := PackedVector2Array()
	var s := -1.0 if lado < 0.0 else 1.0
	var dentro := Vector2(-1.0, -0.34)
	var fora := Vector2(1.0, 0.34)
	for i in 12:
		p.append(dentro.bezier_interpolate(Vector2(-0.62, 1.0), Vector2(0.42, 1.36), fora, i / 12.0))
	for i in 12:
		p.append(fora.bezier_interpolate(Vector2(0.6, -0.98), Vector2(-0.42, -1.3), dentro, i / 12.0))
	for i in p.size():
		p[i] *= raio * Vector2(s, 1.0)
	return p


## Olhos raiados de sangue: veias que vêm da borda para o meio, cada uma com um ramo.
func _por_veias(branco: Node3D, raio: Vector2) -> void:
	var acaso := RandomNumberGenerator.new()
	acaso.seed = 7 + _brancos.size()
	var quantas := 9
	for i in quantas:
		var ang := TAU * (i + acaso.randf_range(-0.25, 0.25)) / quantas
		var ate := acaso.randf_range(0.42, 0.62)
		var veia := PackedVector2Array()
		for k in 5:
			var desvio := 0.0 if k == 0 else acaso.randf_range(-0.16, 0.16)
			veia.append(Vector2.from_angle(ang + desvio) * lerpf(0.98, ate, k / 4.0) * raio)
		var ramo := PackedVector2Array([veia[2], Vector2.from_angle(ang + (0.34 if i % 2 else -0.34)) * lerpf(0.98, ate, 0.8) * raio])
		for traco: Array in [[veia, 3.0], [ramo, 2.0]]:
			var no := Recorte.folha(Recorte.linha(traco[0], traco[1]), SANGUE, 0.6)
			no.position = _em(0, 0, 2.2)
			branco.add_child(no)


func _de_olhos_fechados(r: Dictionary, i: int) -> bool:
	return olhos_fechados or _par(r.get("palpebras", 0))[i % 2] >= 0.97


## Com "branco": false, os olhos são só dois pontos.
func _com_branco() -> bool:
	return _cfg.get("branco", true)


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
