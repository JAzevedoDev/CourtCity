class_name LinhaDoTempo
extends Control
## A linha do tempo de uma parte: uma faixa para os planos, uma para cada pessoa, uma para os
## momentos e outra para os sons. Só desenha e diz o que o rato fez; quem muda o guião é o editor.
##   roda: andar para os lados     Ctrl + roda: aproximar     dois cliques: ver a partir dali

signal escolheu(fala: int, corte: int)
signal abriu(fala: int)
## O princípio de uma fala, a duração de um momento ou o sítio de um corte: o valor novo, em segundos.
signal mexeu(fala: int, corte: int, que: String, valor: float)

const NOMES := 118.0
const REGUA := 22.0
const FAIXA := 26.0
const BORDA := 6.0

## [{"nome": "Artur", "cor": Color}]
var faixas: Array = []
## Cada fala: {"faixa", "de", "dura", "texto", "plano", "sons": [segundos], "cortes": [{"em", "plano", "preso"}], "momento"}
var falas: Array = []
var escala := 70.0
var cursor := 0.0
var escolhida := -1
var corte := -1

var _desvio := 0.0
## O que o rato está a arrastar: {"fala", "corte", "que", "valor", "pega"}
var _arrasta := {}
var _mexeu_se := false


func _init() -> void:
	focus_mode = FOCUS_CLICK
	clip_contents = true


func mostrar(novas: Array, das_faixas: Array) -> void:
	falas = novas
	faixas = das_faixas
	custom_minimum_size.y = REGUA + FAIXA * (faixas.size() + 1)
	queue_redraw()


func fim() -> float:
	return 0.0 if falas.is_empty() else falas[-1].de + falas[-1].dura


## Põe um instante à vista. Se já estiver, não mexe.
func ver(t: float) -> void:
	var x := t * escala - _desvio
	if x < 0.0 or x > size.x - NOMES - 60.0:
		_andar_para(t * escala - 80.0)


func _andar_para(x: float) -> void:
	_desvio = clampf(x, 0.0, maxf(fim() * escala - size.x + NOMES + 80.0, 0.0))
	queue_redraw()


func _x(t: float) -> float:
	return NOMES + t * escala - _desvio


func _t(x: float) -> float:
	return (x - NOMES + _desvio) / escala


func _bloco(i: int) -> Rect2:
	var f: Dictionary = falas[i]
	return Rect2(_x(f.de), REGUA + FAIXA * (f.faixa + 1) + 2.0, maxf(f.dura * escala, 4.0), FAIXA - 4.0)


func _draw() -> void:
	var tipo := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1d1f24"))
	for i in faixas.size() + 1:
		if i % 2 == 0:
			draw_rect(Rect2(0, REGUA + FAIXA * i, size.x, FAIXA), Color(1, 1, 1, 0.03))
	var passo := 1.0 if escala > 45.0 else 5.0 if escala > 9.0 else 30.0
	var t := floorf(_desvio / escala / passo) * passo
	while _x(t) < size.x:
		draw_line(Vector2(_x(t), REGUA - 5.0), Vector2(_x(t), size.y), Color(1, 1, 1, 0.07))
		draw_string(tipo, Vector2(_x(t) + 3.0, 14.0), "%d:%02d" % [int(t) / 60, int(t) % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.45))
		t += passo
	_desenhar_planos(tipo)
	for i in falas.size():
		_desenhar_fala(i, tipo)
	draw_line(Vector2(_x(cursor), 0), Vector2(_x(cursor), size.y), Color("#ff5a4d"), 2.0)
	draw_rect(Rect2(0, 0, NOMES, size.y), Color("#26292f"))
	for i in faixas.size() + 1:
		var nome: String = "Planos" if i == 0 else faixas[i - 1].nome
		var cor: Color = Color(1, 1, 1, 0.6) if i == 0 else faixas[i - 1].cor
		draw_rect(Rect2(0, REGUA + FAIXA * i + 3.0, 4.0, FAIXA - 6.0), cor)
		draw_string(tipo, Vector2(12.0, REGUA + FAIXA * i + 18.0), nome, HORIZONTAL_ALIGNMENT_LEFT, NOMES - 16.0, 13, Color(1, 1, 1, 0.85))


func _desenhar_fala(i: int, tipo: Font) -> void:
	var f: Dictionary = falas[i]
	var r := _bloco(i)
	if _arrasta.get("fala", -1) == i and _arrasta.que == "inicio":
		r.position.x = _x(_arrasta.valor)
	elif _arrasta.get("fala", -1) == i and _arrasta.que == "dura":
		r.size.x = maxf(_arrasta.valor * escala, 4.0)
	if r.end.x < NOMES or r.position.x > size.x:
		return
	var cor: Color = faixas[f.faixa].cor
	draw_rect(r, cor if i == escolhida else cor.darkened(0.3))
	if i == escolhida:
		draw_rect(r, Color.WHITE, false, 2.0)
	var letras := Color.BLACK if cor.get_luminance() > 0.45 and i == escolhida else Color(1, 1, 1, 0.92)
	draw_string(tipo, r.position + Vector2(5.0, 15.0), f.texto, HORIZONTAL_ALIGNMENT_LEFT, maxf(r.size.x - 8.0, 1.0), 12, letras)
	for s: float in f.sons:
		var em := Vector2(_x(s), REGUA + FAIXA * (faixas.size() + 0.5))
		draw_colored_polygon([em + Vector2(-5, 7), em + Vector2(-5, -7), em + Vector2(6, 0)], Color("#e8c14a"))


## Cada plano vai do sítio onde entra até ao seguinte. O losango é um corte a meio de uma fala.
func _desenhar_planos(tipo: Font) -> void:
	var marcas: Array = []
	for i in falas.size():
		if falas[i].plano != "":
			marcas.append([falas[i].entra_em, falas[i].plano, i, -1])
		for k: int in falas[i].cortes.size():
			var c: Dictionary = falas[i].cortes[k]
			if c.plano != "":
				marcas.append([_em_do_corte(i, k), c.plano, i, k])
	marcas.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for n in marcas.size():
		var m: Array = marcas[n]
		var ate: float = marcas[n + 1][0] if n + 1 < marcas.size() else fim()
		var r := Rect2(_x(m[0]), REGUA + 2.0, maxf((ate - m[0]) * escala - 1.0, 2.0), FAIXA - 4.0)
		if r.end.x < NOMES or r.position.x > size.x:
			continue
		var aceso: bool = m[2] == escolhida and m[3] == corte
		draw_rect(r, Color("#5b6472") if aceso else Color("#3a404a"))
		draw_string(tipo, r.position + Vector2(9.0 if m[3] >= 0 else 5.0, 15.0), m[1], HORIZONTAL_ALIGNMENT_LEFT, maxf(r.size.x - 10.0, 1.0), 12, Color(1, 1, 1, 0.8))
	for i in falas.size():
		for k: int in falas[i].cortes.size():
			var c := Vector2(_x(_em_do_corte(i, k)), REGUA + FAIXA * 0.5)
			draw_colored_polygon([c + Vector2(0, -7), c + Vector2(6, 0), c + Vector2(0, 7), c + Vector2(-6, 0)],
				Color.WHITE if i == escolhida and k == corte else Color("#9fb4d0"))


func _em_do_corte(i: int, k: int) -> float:
	return _arrasta.valor if _arrasta.get("fala", -1) == i and _arrasta.get("corte", -1) == k else falas[i].cortes[k].em


## O que está debaixo do rato: {"fala", "corte", "que"}
func _debaixo(em: Vector2) -> Dictionary:
	if em.x < NOMES:
		return {}
	if em.y > REGUA and em.y < REGUA + FAIXA:
		for i in falas.size():
			for k: int in falas[i].cortes.size():
				if absf(_x(falas[i].cortes[k].em) - em.x) < 8.0:
					return {"fala": i, "corte": k, "que": "" if falas[i].cortes[k].preso else "corte"}
		for i in range(falas.size() - 1, -1, -1):
			if falas[i].entra_em <= _t(em.x):
				return {"fala": i, "corte": -1, "que": ""}
		return {}
	for i in range(falas.size() - 1, -1, -1):
		var r := _bloco(i)
		if r.grow_individual(0, 0, 3, 0).has_point(em):
			if falas[i].momento:
				return {"fala": i, "corte": -1, "que": "dura" if em.x > r.end.x - BORDA else ""}
			return {"fala": i, "corte": -1, "que": "inicio" if i > 0 else ""}
	return {}


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var para := -1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
		if e.ctrl_pressed:
			var t := _t(e.position.x)
			escala = clampf(escala * (0.85 if para > 0.0 else 1.18), 4.0, 400.0)
			_andar_para(t * escala - e.position.x + NOMES)
		else:
			_andar_para(_desvio + para * 90.0)
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_carregou(e)
		elif not _arrasta.is_empty():
			var a := _arrasta
			_arrasta = {}
			if _mexeu_se:
				mexeu.emit(a.fala, a.corte, a.que, a.valor)
			queue_redraw()
	elif e is InputEventMouseMotion:
		if _arrasta.is_empty():
			var que: String = _debaixo(e.position).get("que", "")
			mouse_default_cursor_shape = CURSOR_HSIZE if que in ["dura", "corte"] else CURSOR_MOVE if que == "inicio" else CURSOR_ARROW
		else:
			_arrastar(e.position.x)


func _carregou(e: InputEventMouseButton) -> void:
	var em := _debaixo(e.position)
	if em.is_empty():
		return
	escolhida = em.fala
	corte = em.corte
	escolheu.emit(em.fala, em.corte)
	if e.double_click:
		abriu.emit(em.fala)
		return
	if em.que != "":
		var f: Dictionary = falas[em.fala]
		var valor: float = {"inicio": f.de, "dura": f.dura, "corte": f.cortes[em.corte].em if em.corte >= 0 else 0.0}[em.que]
		_arrasta = {"fala": em.fala, "corte": em.corte, "que": em.que, "valor": valor, "pega": _t(e.position.x) - valor}
		_mexeu_se = false
	queue_redraw()


func _arrastar(x: float) -> void:
	var f: Dictionary = falas[_arrasta.fala]
	var valor: float = snappedf(_t(x) - _arrasta.pega, 0.05)
	match _arrasta.que:
		"inicio":
			# Nunca antes da fala anterior ter começado.
			valor = maxf(valor, falas[_arrasta.fala - 1].de + 0.1)
		"dura":
			valor = maxf(valor, 0.1)
		"corte":
			valor = clampf(valor, f.de, f.de + f.dura)
	if absf(valor - _arrasta.valor) > 0.001:
		_mexeu_se = true
		_arrasta.valor = valor
		queue_redraw()
