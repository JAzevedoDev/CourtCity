@tool
class_name Cenario
extends Node3D
## Monta um cenário de cartolina a partir de um JSON: grupos de peças, actores e planos.
##
## As peças dos grupos desenham-se tal como se vêem no plano geral, seja qual for
## a profundidade ("z", em metros). O grupo é aumentado para compensar a perspectiva.
##
## Um cenário pode ter vários lados (por exemplo, os dois sentidos de uma sala). Cada plano
## diz a que lado pertence. No corte, aparecem as peças desse lado e os actores vão para o
## sítio onde ficaram, ou para as suas marcas.

signal pediu_som(nome: String)
signal chegou(id: String)

const PASSO_TEMPO := 1.0 / 12.0
## Quanto sobe quem se levanta, em pontos.
const LEVANTAR := 42.0

@export_file("*.json") var ficheiro := ""
## Em vez de um ficheiro, o nome de um cenário da série. É assim que o episódio os abre.
var nome_na_serie := ""
## Código da língua dos letreiros: "pt-PT", "en"…
@export var lingua := "pt-PT":
	set(v):
		lingua = v
		if is_inside_tree():
			montar()

## Lado que se vê no editor. A correr, quem manda é o plano.
@export var lado := "":
	set(v):
		lado = v
		if is_inside_tree():
			_por_lado()

var actores := {}
## De 0 a 1: com que frequência os figurantes cochicham uns com os outros.
var agitacao := 0.0
var camara: CamaraCena
var _marcas := {}
## Sítio actual de cada actor em cada lado, quando não é a marca.
var _lugares := {}
var _passeios := {}
## Quem está de pé: 0 sentado, 1 de pé. O alvo é para onde vai.
var _de_pe := {}
var _de_pe_alvo := {}
var _de_pe_espera := {}
## Quem se senta. O valor diz se é figurante (levanta-se com os outros e cochicha).
var _senta := {}
var _chuva: Chuva
var _movimentos: Array[Dictionary] = []
var _relogio := 0.0
var _passo := 0
var _acaso := RandomNumberGenerator.new()
var _lado_geral := ""
var _dist := 0.0
var _centro := Vector2.ZERO


func _ready() -> void:
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	if not Engine.is_editor_hint():
		get_viewport().msaa_3d = Viewport.MSAA_4X
	montar()


func montar() -> void:
	var plano := camara.plano if camara else "geral"
	for f in get_children():
		if f.has_meta("recorte"):
			remove_child(f)
			f.queue_free()
	actores.clear()
	_marcas.clear()
	_lugares.clear()
	_passeios.clear()
	_de_pe.clear()
	_de_pe_alvo.clear()
	_de_pe_espera.clear()
	_senta.clear()
	_movimentos.clear()
	_acaso.seed = 12
	var d := Serie.ler("cenarios", nome_na_serie) if nome_na_serie != "" else Recorte.ler_json(ficheiro)
	if d.is_empty():
		return
	var geral: Dictionary = d.planos.geral
	_lado_geral = geral.get("lado", "geral")
	if lado == "":
		lado = _lado_geral
	_dist = CamaraCena.distancia(float(geral.altura))
	_centro = Recorte.v2(geral.centro) * Recorte.ESCALA
	var paleta: Dictionary = d.get("cores", {})
	var textos: Dictionary = _textos(d)
	for g: Dictionary in d.grupos:
		var no := _novo(Node3D.new(), str(g.nome))
		no.set_meta("lado", g.get("lado", _lado_geral))
		var s := _compensar(g.z)
		no.scale = Vector3(s, s, 1)
		# As peças de um grupo com "pivo" medem-se a partir dele, para o grupo poder rodar.
		no.position = _no_ecra(Recorte.v2(g.get("pivo", [0, 0])) * Recorte.ESCALA, g.z)
		var pecas: Array = g.get("pecas", [])
		if g.has("adereco"):
			var ad := Serie.ler("aderecos", g.adereco)
			pecas = ad.frente
			paleta = paleta.merged(ad.get("cores", {}))
			textos = textos.merged(_textos(ad))
		Recorte.montar(pecas.map(func(p: Dictionary) -> Dictionary: return _traduzir(p, textos)), no, paleta)
	_chao(Recorte.ler_cor(d.chao, paleta))
	for a: Dictionary in d.get("actores", []):
		var p := Personagem.new()
		p.id = a.id
		if a.has("expressao"):
			p.expressao = a.expressao
		_novo(p, str(a.id).capitalize())
		actores[a.id] = p
		_marcas[a.id] = a.marcas
		if a.get("senta", false):
			_senta[a.id] = a.get("figurante", true)
		_de_pe[a.id] = 0.0 if a.get("senta", false) else 1.0
		_de_pe_alvo[a.id] = _de_pe[a.id]
		p.pediu_som.connect(func(nome: String) -> void: pediu_som.emit(nome))
		p.pediu_abanao.connect(func(forca: float) -> void: camara.abanar(forca))
	camara = CamaraCena.new()
	camara.planos = d.planos
	_novo(camara, "Camara")
	cortar(plano)
	camara.current = not Engine.is_editor_hint()


## Corte seco para um plano, trocando de lado se for preciso.
func cortar(plano: String) -> void:
	if not camara.planos.has(plano):
		push_error("Plano desconhecido: %s" % plano)
		return
	camara.cortar(plano)
	if not Engine.is_editor_hint():
		lado = camara.planos[plano].get("lado", _lado_geral)
	else:
		_por_lado()
	_seguir(true)


func _por_lado() -> void:
	for f in get_children():
		if f.has_meta("lado"):
			var l: Variant = f.get_meta("lado")
			var lados: Array = l if l is Array else [l]
			f.visible = lado in lados or "todos" in lados
	# "sem": quem sai da frente da câmara só para este plano.
	var ausentes: Array = camara.planos.get(camara.plano, {}).get("sem", []) if camara else []
	for id: String in actores:
		var p: Personagem = actores[id]
		p.visible = _marcas[id].has(lado) and not id in ausentes
		_assentar(id)
	for id: String in actores:
		actores[id].rever_olhar()


func _assentar(id: String) -> void:
	if not _marcas[id].has(lado):
		return
	var m: Dictionary = _marcas[id][lado]
	var p: Personagem = actores[id]
	var onde := onde_esta(id)
	var z := onde.z
	var escala := float(m.get("escala", 1))
	var em := Vector2(onde.x, onde.y)
	# Quem tem "senta" na lista de actores está sentado na marca e sobe ao levantar-se.
	if _senta.has(id):
		em.y += LEVANTAR * escala * float(_de_pe[id])
	p.position = _no_ecra(em * Recorte.ESCALA, z)
	p.scale = Vector3(-1 if p.virado else 1, 1, 1) * escala * _compensar(z)


# --- Movimento --------------------------------------------------------------

## Sítio actual no lado que está à vista: x e y em pontos, z em metros.
func onde_esta(id: String) -> Vector3:
	var m: Dictionary = _marcas[id][lado]
	return _lugares.get(id, {}).get(lado, Vector3(m.em[0], m.em[1], float(m.get("z", 0))))


## Leva um actor a pé até x (e y, z, se vierem). O ritmo é constante, como quem anda.
func andar(id: String, para: Array, segundos: float) -> void:
	var de := onde_esta(id)
	var ate := Vector3(para[0], para[1] if para.size() > 1 else de.y, para[2] if para.size() > 2 else de.z)
	_passeios[id] = {"lado": lado, "de": de, "ate": ate, "dura": maxf(segundos, 0.01), "tempo": 0.0}
	actores[id].a_andar = true


func virar(id: String, sim: bool) -> void:
	actores[id].virado = sim
	_assentar(id)


## Põe um actor num sítio, sem se ver o caminho. Sem sítio, volta à marca.
func por_em(id: String, no_lado: String, em: Variant) -> void:
	_passeios.erase(id)
	actores[id].a_andar = false
	if em == null:
		if _lugares.has(id):
			_lugares[id].erase(no_lado)
	else:
		var m: Dictionary = _marcas[id][no_lado]
		var lugares: Dictionary = _lugares.get_or_add(id, {})
		lugares[no_lado] = Vector3(em[0], em[1] if em.size() > 1 else m.em[1], em[2] if em.size() > 2 else float(m.get("z", 0)))
	_assentar(id)


## Levanta ou senta. Sem nomes, são todos os figurantes, cada um com o seu atraso.
func levantar(sim: bool, ids: Array = []) -> void:
	for id: String in (_senta if ids.is_empty() else ids):
		if ids.is_empty() and _senta[id] != true:
			continue
		_de_pe_alvo[id] = 1.0 if sim else 0.0
		_de_pe_espera[id] = _acaso.randi_range(0, 7) if ids.is_empty() else 0


## Move um grupo de peças: {"grupo", "de": [x, y], "para": [x, y], "dura", "cai": true, "rodar": graus}.
## As medidas são desvios em relação ao sítio onde o grupo foi desenhado.
func mover(m: Dictionary) -> void:
	var no: Node3D = get_node_or_null(NodePath(str(m.grupo)))
	if no == null:
		push_error("Grupo desconhecido: %s" % m.grupo)
		return
	if not no.has_meta("casa"):
		no.set_meta("casa", no.position)
	_movimentos = _movimentos.filter(func(x: Dictionary) -> bool: return x.no != no)
	_movimentos.append({"no": no, "de": Recorte.v2(m.get("de", [0, 0])), "ate": Recorte.v2(m.para),
		"dura": maxf(float(m.get("dura", 1.0)), 0.01), "cai": m.get("cai", false), "rodar": deg_to_rad(float(m.get("rodar", 0))),
		"tempo": 0.0})


## Tempo que faz: por agora, só "chuva", de 0 a 1.
func efeito(nome: String, forca: float, segundos := 1.5) -> void:
	if nome != "chuva":
		push_error("Efeito desconhecido: %s" % nome)
		return
	if _chuva == null:
		_chuva = Chuva.new()
		add_child(_chuva)
		_chuva.preparar(get_node_or_null("Luz"))
	create_tween().tween_property(_chuva, "forca", forca, segundos)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or camara == null:
		return
	_relogio += delta
	while _relogio >= PASSO_TEMPO:
		_relogio -= PASSO_TEMPO
		_passo += 1
		_animar()
	_seguir(false, delta)


func _animar() -> void:
	for id: String in _passeios.keys():
		var q: Dictionary = _passeios[id]
		q.tempo += PASSO_TEMPO
		var t := minf(q.tempo / q.dura, 1.0)
		var lugares: Dictionary = _lugares.get_or_add(id, {})
		var antes: Vector3 = lugares.get(q.lado, q.de)
		lugares[q.lado] = q.de.lerp(q.ate, t)
		var p: Personagem = actores[id]
		p.andado += (lugares[q.lado].x - antes.x) / float(_marcas[id][q.lado].get("escala", 1)) * (-1.0 if p.virado else 1.0)
		if t >= 1.0:
			_passeios.erase(id)
			actores[id].a_andar = false
			chegou.emit(id)
		_assentar(id)
	for id: String in _de_pe:
		if _de_pe[id] == _de_pe_alvo[id]:
			continue
		if _de_pe_espera.get(id, 0) > 0:
			_de_pe_espera[id] -= 1
			continue
		_de_pe[id] = move_toward(_de_pe[id], _de_pe_alvo[id], 0.25)
		_assentar(id)
	for m: Dictionary in _movimentos.duplicate():
		m.tempo += PASSO_TEMPO
		var t := minf(m.tempo / m.dura, 1.0)
		var em: Vector2 = m.de.lerp(m.ate, t * t if m.cai else t)
		m.no.position = m.no.get_meta("casa") + Vector3(em.x, em.y, 0) * Recorte.ESCALA * _compensar(m.no.position.z)
		m.no.rotation.z = m.rodar * t
		if t >= 1.0:
			_movimentos.erase(m)
	if agitacao > 0.0 and _passo % 6 == 0:
		_burburinho()


## De meio em meio segundo, alguém pode segredar ao vizinho, que olha para ele.
func _burburinho() -> void:
	if _acaso.randf() > agitacao:
		return
	var livres: Array = []
	for id: String in _senta:
		var p: Personagem = actores[id]
		if _senta[id] and p.visible and not p.esta_a_falar() and not p.esta_a_cochichar():
			livres.append(p)
	if livres.size() < 2:
		return
	var quem: Personagem = livres[_acaso.randi() % livres.size()]
	var perto: Personagem = null
	for p: Personagem in livres:
		if p != quem and (perto == null or p.position.distance_to(quem.position) < perto.position.distance_to(quem.position)):
			perto = p
	quem.cochichar(perto, _acaso.randi_range(10, 22))
	if _acaso.randf() < 0.4:
		perto.acenar("sim" if _acaso.randf() < 0.6 else "nao")


## Planos com "seguir": a câmara vai atrás do actor, com um pequeno atraso.
func _seguir(ja: bool, delta := 0.0) -> void:
	var quem := str(camara.planos.get(camara.plano, {}).get("seguir", ""))
	if quem == "" or not actores.has(quem) or not _marcas[quem].has(lado):
		return
	var x := onde_esta(quem).x
	if _passeios.has(quem):
		# Deixa espaço à frente de quem anda.
		x += signf(_passeios[quem].ate.x - _passeios[quem].de.x) * 55.0
	camara.seguir_x(x, ja, delta)


## Quanto aumentar uma coisa à profundidade z para se ver como se estivesse em z = 0.
func _compensar(z: float) -> float:
	return (_dist - z) / _dist


func _no_ecra(p: Vector2, z: float) -> Vector3:
	var q := _centro + (p - _centro) * _compensar(z)
	return Vector3(q.x, q.y, z)


func _textos(d: Dictionary) -> Dictionary:
	var t: Variant = Recorte.da_lingua(d.get("textos", {}), lingua)
	return t if t is Dictionary else {}


func _traduzir(p: Dictionary, textos: Dictionary) -> Dictionary:
	if not p.has("texto"):
		return p
	var q := p.duplicate()
	q.texto = textos.get(p.texto, p.texto)
	return q


func _chao(cor: Color) -> void:
	var malha := BoxMesh.new()
	malha.size = Vector3(40, 0.05, 24)
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.material_override = Recorte.material()
	Recorte.pintar(no, cor)
	no.position = Vector3(0, -0.025, 6)
	_novo(no, "Chao")


func _novo(no: Node3D, nome: String) -> Node3D:
	no.name = nome
	no.set_meta("recorte", true)
	add_child(no)
	return no
