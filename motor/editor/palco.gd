class_name Palco
extends Control
## Por cima da imagem do editor: escolher um boneco, arrastá-lo e ver de onde e para onde anda.
## Só mostra e diz o que o rato fez; quem muda o guião é o editor.

## Vai-se mexer num boneco: é a altura de parar o que estiver a correr.
signal pegou
signal escolheu
## [[caminho dentro da fala, valor]]
signal mexeu(mudancas: Array)

const COR := Color("#ffd24a")
const RAIO := 9.0
const MARGEM := 16.0
## Abaixo disto, em pontos do ecrã, um clique não é um arrasto.
const TREME := 4.0
## Em pontos do cenário: quanto se tem de subir ou descer para alguém sair do chão.
const IMAN := 40.0
## Em metros: quanto separa dois bonecos para nenhum atravessar o outro, e um passo sem ninguém ao pé.
const FOLGA := 0.5
const PASSO_FUNDO := 0.25
## Até onde se pode ir, para não sair do cenário nem passar pela câmara.
const FUNDO := Vector2(-4.0, 3.0)

var episodio: Episodio
## O corte escolhido no editor, ou -1.
var corte := -1
var escolhido := ""

## O que se está a arrastar: {"alvo", "de" (rato), "era" (sítio), "sitio", "mexeu", "ja_era"}
var _arrasta := {}


func _process(_delta: float) -> void:
	queue_redraw()


func _cenario() -> Cenario:
	return episodio.cenario if is_instance_valid(episodio) and is_instance_valid(episodio.cenario) and episodio.cenario.camara else null


# --- Onde está escrito o sítio de cada um -------------------------------------------

## O que já aconteceu na fala que se vê: [{"caminho", "passo" (0 é a fala, 1 o primeiro corte…), "d"}]
func _passos() -> Array:
	var saida: Array = []
	var f := episodio.em_cena
	_juntar_passo(saida, [], 0, f)
	for k: int in f.get("cortes", []).size():
		_juntar_passo(saida, ["cortes", k], k + 1, f.cortes[k])
	return saida


func _juntar_passo(saida: Array, caminho: Array, passo: int, d: Dictionary) -> void:
	if not d.has("_visto"):
		return
	if d._visto.cenario == _cenario():
		saida.append({"caminho": caminho, "passo": passo, "d": d})
	for id: String in d.get("actores", {}):
		var chega: Variant = d.actores[id].get("ao_chegar")
		if chega is Dictionary:
			_juntar_passo(saida, caminho + ["actores", id, "ao_chegar"], passo, chega)


## Os sítios que esta fala dá a um boneco, por ordem: {"caminho", "passo", "que": "em" ou "anda", "sitio", "base"}.
## "base" é o que vale quando não se escreve a altura nem a profundidade.
func pontos(id: String) -> Array:
	var c := _cenario()
	var saida: Array = []
	if c == null or not c.tem_marca(id, c.lado):
		return saida
	for p: Dictionary in _passos():
		var a: Dictionary = p.d.get("actores", {}).get(id, {})
		var em: Variant = a.get("em", {}).get(c.lado)
		var anda: bool = a.has("anda") and p.d._visto.lado == c.lado
		var comum := {"caminho": p.caminho + ["actores", id], "passo": p.passo}
		if em != null:
			saida.append(comum.merged({"que": "em", "sitio": Cenario.sitio(em, c.marca(id, c.lado)), "base": c.marca(id, c.lado)}))
		elif anda and saida.is_empty():
			# Parte de onde ficou na fala anterior. Mudá-lo escreve-o aqui.
			saida.append(comum.merged({"que": "em", "sitio": p.d._visto.sitios[id], "base": c.marca(id, c.lado)}))
		if anda:
			var de: Vector3 = p.d._visto.sitios[id]
			saida.append(comum.merged({"que": "anda", "sitio": Cenario.sitio(a.anda, de), "base": de}))
	return saida


## O que muda quando se arrasta o próprio boneco: o último sítio que a fala lhe deu, ou um novo.
func alvo(id: String) -> Dictionary:
	var c := _cenario()
	var ps := pontos(id)
	if not ps.is_empty() and (ps[-1].passo > corte or c.actores[id].a_andar):
		return ps[-1]
	var passos := _passos().filter(func(p: Dictionary) -> bool: return not "ao_chegar" in p.caminho)
	if passos.is_empty() or not c.tem_marca(id, c.lado):
		return {}
	var onde: Dictionary = passos[0]
	for p: Dictionary in passos:
		if p.passo == corte + 1:
			onde = p
	return {"caminho": onde.caminho + ["actores", id], "passo": onde.passo, "que": "em", "sitio": c.onde_esta(id), "base": c.marca(id, c.lado)}


func _mudanca(p: Dictionary, sitio: Vector3, base: Vector3) -> Array:
	var caminho: Array = p.caminho + (["em", _cenario().lado] if p.que == "em" else ["anda"])
	return [caminho, escrito(sitio, base)]


## Só o que for preciso: sem altura nem profundidade quando são as de sempre.
static func escrito(sitio: Vector3, base: Vector3) -> Array:
	var saida := [roundi(sitio.x), roundi(sitio.y), snappedf(sitio.z, 0.01)]
	if absf(sitio.z - base.z) < 0.005:
		saida.pop_back()
		if roundi(sitio.y) == roundi(base.y):
			saida.pop_back()
	return saida


## Leva um ponto para outro sítio, e diz ao editor.
func levar(p: Dictionary, sitio: Vector3) -> void:
	mexeu.emit([_mudanca(p, sitio, p.base)])


## Põe o escolhido à frente (1) ou atrás (-1) de quem estiver ao pé dele. Quem anda vai todo.
func mudar_fundo(para: int) -> void:
	var p := alvo(escolhido) if _cenario() and _cenario().actores.has(escolhido) else {}
	if p.is_empty():
		return
	var z := fundo_novo(escolhido, p.sitio, para)
	if is_equal_approx(z, p.sitio.z):
		return
	var novo := Vector3(p.sitio.x, p.sitio.y, z)
	var mudancas: Array = []
	var base: Vector3 = p.base
	if p.que == "anda":
		for de: Dictionary in pontos(escolhido):
			if de.que == "em" and de.caminho == p.caminho:
				base = Vector3(de.sitio.x, de.sitio.y, clampf(de.sitio.z + z - p.sitio.z, FUNDO.x, FUNDO.y))
				mudancas.append(_mudanca(de, base, de.base))
	mudancas.append(_mudanca(p, novo, base))
	mexeu.emit(mudancas)


func fundo_novo(id: String, sitio: Vector3, para: int) -> float:
	var c := _cenario()
	var perto: Array = []
	var meu := _caixa(c.actores[id])
	for o: String in c.actores:
		if o != id and c.actores[o].visible and c.tem_marca(o, c.lado) and _caixa(c.actores[o]).intersects(meu):
			perto.append(c.onde_esta(o).z)
	perto.sort()
	if para < 0:
		perto.reverse()
	var z := sitio.z
	# Passa o primeiro que ainda não esteja bem separado, e os que ficarem encostados a esse.
	for o: float in perto:
		var falta := (o - sitio.z) * para
		var encosta := absf(o - z) < FOLGA - 0.005
		if (is_equal_approx(z, sitio.z) and falta > -FOLGA + 0.005) or (not is_equal_approx(z, sitio.z) and encosta):
			z = o + FOLGA * para
	if is_equal_approx(z, sitio.z):
		z += PASSO_FUNDO * para
	return snappedf(clampf(z, FUNDO.x, FUNDO.y), 0.01)


# --- Rato --------------------------------------------------------------------------------

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if e.pressed:
			# As teclas voltam ao editor, se se estava a escrever num campo.
			get_viewport().gui_release_focus()
			_carregou(e.position)
		else:
			_largou(e.position)
	elif e is InputEventMouseMotion:
		if _arrasta.is_empty():
			var c := _cenario()
			mouse_default_cursor_shape = CURSOR_MOVE if c and (not _pega_debaixo(e.position).is_empty() or not debaixo(e.position).is_empty()) else CURSOR_ARROW
		else:
			_arrastar(e.position)


func _carregou(rato: Vector2) -> void:
	if _cenario() == null:
		return
	pegou.emit()
	if _cenario() == null:
		return
	var p := _pega_debaixo(rato)
	var ja_era := false
	if p.is_empty():
		var quais := debaixo(rato)
		ja_era = escolhido in quais
		if not ja_era:
			escolhido = quais[0] if not quais.is_empty() else ""
			escolheu.emit()
		if escolhido == "":
			return
		p = alvo(escolhido)
		if p.is_empty():
			return
	var pega := p.has("no_ecra")
	_arrasta = {"alvo": p, "de": rato, "era": p.sitio if pega else _cenario().onde_esta(escolhido), "pega": pega, "mexeu": false, "ja_era": ja_era, "parado": get_tree().paused}


func _arrastar(rato: Vector2) -> void:
	var c := _cenario()
	if c == null:
		_arrasta = {}
		return
	if not _arrasta.mexeu and rato.distance_to(_arrasta.de) < TREME:
		return
	_arrasta.mexeu = true
	# Tudo quieto, senão a câmara ia atrás do boneco e ele fugia do rato.
	get_tree().paused = true
	var era: Vector3 = _arrasta.era
	var agora := c.do_ecra(_no_viewport(rato), era.z)
	var foi := agora - c.do_ecra(_no_viewport(_arrasta.de), era.z)
	var chao := c.marca(escolhido, c.lado).y
	# As pegas de início e fim podem estar à beira do ecrã por não caberem: vão para onde está o rato.
	var x := agora.x if _arrasta.pega else era.x + foi.x
	var y := era.y if absf(foi.y) < IMAN else chao if absf(era.y + foi.y - chao) < IMAN else era.y + foi.y
	_arrasta.sitio = Vector3(roundf(x), roundf(y), _arrasta.alvo.sitio.z)
	c.por_em(escolhido, c.lado, [x, y, _arrasta.sitio.z])


func _largou(rato: Vector2) -> void:
	if _arrasta.is_empty():
		return
	_arrastar(rato)
	var a := _arrasta
	_arrasta = {}
	if a.is_empty():
		return
	if a.mexeu:
		get_tree().paused = a.parado
		levar(a.alvo, a.sitio)
	elif a.ja_era:
		# Outro clique no mesmo sítio escolhe quem está atrás.
		var quais := debaixo(rato)
		if not quais.is_empty():
			escolhido = quais[(quais.find(escolhido) + 1) % quais.size()]
			escolheu.emit()


func _no_viewport(em: Vector2) -> Vector2:
	return em / size * _cenario().get_viewport().get_visible_rect().size


func _no_palco(em: Vector2) -> Vector2:
	return em * size / _cenario().get_viewport().get_visible_rect().size


## Quem está debaixo do rato, do mais à frente para o mais atrás.
func debaixo(rato: Vector2) -> Array:
	var c := _cenario()
	var saida := c.actores.keys().filter(func(id: String) -> bool:
		return c.actores[id].visible and _rectangulos(c.actores[id]).any(func(r: Rect2) -> bool: return r.has_point(rato)))
	saida.sort_custom(func(a: String, b: String) -> bool: return c.actores[a].position.z > c.actores[b].position.z)
	return saida


## O rectângulo de cada peça do boneco, no ecrã.
func _rectangulos(p: Personagem) -> Array:
	var camara := _cenario().camara
	var saida: Array = []
	for no: GeometryInstance3D in p.find_children("*", "GeometryInstance3D", true, false):
		if not no.is_visible_in_tree():
			continue
		var caixa := no.global_transform * no.get_aabb()
		if caixa.size.x > 0.0 and caixa.size.y > 0.0:
			var a := _no_palco(camara.unproject_position(caixa.position))
			saida.append(Rect2(a, Vector2.ZERO).expand(_no_palco(camara.unproject_position(caixa.end))))
	return saida


## O boneco todo, com o que tem nas mãos.
func _caixa(p: Personagem) -> Rect2:
	var r := Rect2()
	for q: Rect2 in _rectangulos(p):
		r = r.merge(q) if r.has_area() else q
	return r


# --- Início e fim -------------------------------------------------------------------------

## As pegas de quem anda nesta fala: os pontos dele, com o sítio no ecrã. Sem andar, não há.
func _pegas() -> Array:
	var c := _cenario()
	if c == null or not c.actores.has(escolhido):
		return []
	var ps := pontos(escolhido)
	if not ps.any(func(p: Dictionary) -> bool: return p.que == "anda"):
		return []
	var limites := Rect2(Vector2.ZERO, size).grow(-MARGEM)
	for p: Dictionary in ps:
		p["no_ecra"] = _no_palco(c.para_o_ecra(p.sitio)).clamp(limites.position, limites.end)
	return ps


func _pega_debaixo(rato: Vector2) -> Dictionary:
	var ps := _pegas()
	ps.reverse()
	for p: Dictionary in ps:
		if p.no_ecra.distance_to(rato) < RAIO + 4.0:
			return p
	return {}


func _draw() -> void:
	var c := _cenario()
	if c == null or not c.actores.has(escolhido) or not c.actores[escolhido].visible:
		return
	var tipo := get_theme_default_font()
	var r := _caixa(c.actores[escolhido]).intersection(Rect2(Vector2.ZERO, size).grow(-2.0))
	if r.has_area():
		draw_rect(r, COR, false, 2.0)
		_letras(tipo, r.position + Vector2(4.0, -6.0 if r.position.y > 22.0 else 16.0), str(c.actores[escolhido].dados.get("nome", escolhido)))
	var ps := _pegas()
	for i in ps.size():
		var em: Vector2 = ps[i].no_ecra
		if _arrasta.get("mexeu", false) and _arrasta.alvo.caminho == ps[i].caminho and _arrasta.alvo.que == ps[i].que:
			em = _no_palco(c.para_o_ecra(_arrasta.sitio)).clamp(Vector2.ONE * MARGEM, size - Vector2.ONE * MARGEM)
			ps[i].no_ecra = em
		if i > 0 and ps[i].que == "anda":
			draw_dashed_line(ps[i - 1].no_ecra, em, COR, 2.0, 8.0)
	for p: Dictionary in ps:
		draw_circle(p.no_ecra, RAIO, Color.BLACK)
		draw_circle(p.no_ecra, RAIO - 2.0, COR if p.que == "anda" else Color.WHITE)
		_letras(tipo, p.no_ecra + Vector2(-14.0, -RAIO - 5.0), "fim" if p.que == "anda" else "início")


func _letras(tipo: Font, em: Vector2, texto: String) -> void:
	draw_string_outline(tipo, em, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color.BLACK)
	draw_string(tipo, em, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
