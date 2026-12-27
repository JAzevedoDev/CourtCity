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

# Num ecrã ao alto cabe menos de um terço da largura. Os planos escritos servem para dizer quem
# entra, e o enquadramento faz-se à volta dessas pessoas.
## Quanto um plano de pessoas se abre, para caberem chapéus e mãos.
const ABRE_PESSOAS := 1.22
## O mais que se pode afastar a câmara, em pontos de alto a baixo.
const ALTO_MAXIMO := 1350.0
## Do meio da cabeça até onde chegam as mãos.
const MEIA_PESSOA := 140.0
## Um plano sem ninguém abre-se, para não se perderem os lados todos.
const ABRE_VAZIO := 1.6
## Quanto a cabeça fica acima do meio, e o chão que há por baixo dos pés, em partes da altura.
## É aí que vão as legendas, acima dos botões das aplicações.
const CABECA_ACIMA := 0.13
const CHAO_POR_BAIXO := 0.36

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
## Quem está a falar. Num ecrã ao alto, se não couberem todos, fica quem fala.
var principal := ""
var camara: CamaraCena
var objectos: Objectos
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
var _neve: Neve
var _movimentos: Array[Dictionary] = []
var _relogio := 0.0
var _passo := 0
var _acaso := RandomNumberGenerator.new()
var _lado_geral := ""
var _dist := 0.0
var _centro := Vector2.ZERO
## Quem está enquadrado num ecrã ao alto.
var _grupo: Array = []

func _ready() -> void:
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	var sol: DirectionalLight3D = get_node_or_null("Luz")
	if sol:
		# Com o valor de origem, o Godot achata o que está mais perto da luz e às vezes não dá pela
		# peça que faz a sombra: apareciam pontinhos claros na cara, por baixo do cabelo e dos chapéus.
		sol.directional_shadow_pancake_size = 0.0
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
		pecas = pecas.map(func(p: Dictionary) -> Dictionary: return _traduzir(p, textos))
		Recorte.montar(_caber_textos(pecas, geral), no, paleta)
		if not g.get("sombra", true):
			for f: GeometryInstance3D in no.find_children("*", "GeometryInstance3D", true, false):
				f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chao(Recorte.ler_cor(d.chao, paleta))
	if d.has("luz"):
		_iluminar(d.luz)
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
	objectos = Objectos.new()
	_novo(objectos, "Objectos")
	camara = CamaraCena.new()
	camara.planos = d.planos.duplicate()
	_novo(camara, "Camara")
	cortar(plano)
	camara.current = not Engine.is_editor_hint()


## Muda de plano: um nome, ou {"quem": ["graca"], "como": "perto"} para enquadrar pessoas.
## Com "leva" (segundos), a câmara vai de um ao outro sem cortar, se forem do mesmo lado.
func cortar(pedido: Variant, leva := 0.0) -> void:
	var plano := enquadrar(pedido) if pedido is Dictionary else str(pedido)
	if not camara.planos.has(plano):
		push_error("Plano desconhecido: %s" % plano)
		return
	if leva > 0.0 and camara.planos[plano].get("lado", _lado_geral) == lado:
		camara.levar(plano, leva)
		return
	camara.cortar(plano)
	if not Engine.is_editor_hint():
		lado = camara.planos[plano].get("lado", _lado_geral)
	else:
		_por_lado()
	_grupo = []
	_seguir(true)


## Faz um plano para as pessoas pedidas, onde quer que estejam, e devolve o nome dele.
func enquadrar(d: Dictionary) -> String:
	var no_lado := str(d.get("lado", lado if d.quem is String else lado_para(d.quem)))
	d = _caber(d)
	var largo := _plano_largo(no_lado)
	if d.quem is String and d.quem == "todos":
		return largo
	var ids: Array = d.quem if d.quem is Array else [d.quem]
	ids = ids.filter(func(id: String) -> bool: return tem_marca(id, no_lado))
	if ids.is_empty():
		return largo
	var tamanho := Realizador.tamanho(str(d.get("como", "perto")))
	var nome := "%s, %s" % [" e ".join(PackedStringArray(ids)), d.get("como", "perto")]
	if _ao_alto():
		if d.get("seguir", false):
			ids = [ids[0]]
		camara.planos[nome] = {"lado": no_lado, "centro": camara.planos[largo].centro, "altura": tamanho[0], "quem": ids,
			"sem": _sem_estes(largo, ids[0], no_lado, d.get("limpo", false)), "feito": true}
		return nome
	var forma := _forma()
	var r := _a_volta_de(ids, no_lado, 150.0)
	var de: Vector2 = r.de
	var ate: Vector2 = r.ate
	var fundo: float = r.fundo
	# Uma coisa mais ao fundo precisa de a câmara se chegar.
	var altura: float = maxf(tamanho[0], maxf((ate.x - de.x) / forma, (ate.y - de.y) + tamanho[0] * 0.8))
	var centro := Vector2((de.x + ate.x) * 0.5, (de.y + ate.y) * 0.5 + tamanho[1] * altura / tamanho[0])
	altura += fundo * 2.0 * tan(deg_to_rad(CamaraCena.ANGULO * 0.5)) / Recorte.ESCALA
	# Nunca se mostra mais do que os planos escritos mostram: para lá disso não há cenário.
	var ha := _ha_cenario(no_lado)
	altura = minf(altura, ha.size.y)
	var folga := Vector2(maxf(ha.size.x - altura * forma, 0.0), ha.size.y - altura) * 0.5
	var meio := ha.get_center()
	centro = centro.clamp(meio - folga, meio + folga)
	var sem := _sem_estes(largo, ids[0], no_lado, d.get("limpo", false))
	camara.planos[nome] = {"lado": no_lado, "centro": [centro.x, centro.y], "altura": altura, "desfoque": altura < 700.0, "sem": sem, "feito": true}
	if d.get("seguir", false):
		camara.planos[nome].merge({"seguir": ids[0], "limites": [meio.x - folga.x, meio.x + folga.x]})
	return nome


func _sem_estes(largo: String, id: String, no_lado: String, limpo: bool) -> Array:
	var sem: Array = camara.planos[largo].get("sem", []).duplicate()
	if limpo:
		sem.append_array(_a_frente_de(id, no_lado))
	return sem


## O espaço que estas pessoas ocupam: {"de", "ate"} à volta das cabeças, {"pes"} e {"fundo"} (z médio).
func _a_volta_de(ids: Array, no_lado: String, margem: float) -> Dictionary:
	var de := Vector2(INF, INF)
	var ate := -de
	var fundo := 0.0
	var pes := INF
	var meio := _centro_em_pontos()
	for id: String in ids:
		var em := onde_esta(id, no_lado)
		var tamanho := float(_marcas[id][no_lado].get("escala", 1))
		var escala := tamanho * _compensar(em.z)
		var cabeca := Vector2(em.x, em.y + float(actores[id].dados.cabeca.y) * tamanho)
		if _senta.has(id):
			cabeca.y += LEVANTAR * float(_de_pe[id])
		cabeca = meio + (cabeca - meio) * _compensar(em.z)
		de = de.min(cabeca - Vector2(margem, 0) * escala)
		ate = ate.max(cabeca + Vector2(margem, 0) * escala)
		pes = minf(pes, meio.y + (em.y - meio.y) * _compensar(em.z))
		fundo += em.z / ids.size()
	return {"de": de, "ate": ate, "pes": pes, "fundo": fundo}


func _forma() -> float:
	var ecra := get_viewport().get_visible_rect().size
	return ecra.x / maxf(ecra.y, 1.0)


func _ao_alto() -> bool:
	return not Engine.is_editor_hint() and _forma() < 1.0


## O centro e a altura de um plano num ecrã ao alto. Um plano pode trazer os seus:
## "ao_alto": {"centro": [x, y], "altura": pontos}.
func _enquadrar_ao_alto(p: Dictionary) -> Array:
	if p.has("ao_alto"):
		return [Recorte.v2(p.ao_alto.centro), float(p.ao_alto.altura)]
	var no_lado := str(p.get("lado", _lado_geral))
	var ids := _quem_cabe(p, no_lado)
	_grupo = ids
	if ids.is_empty():
		return [Recorte.v2(p.centro), altura_vazia(p)]
	var r := _a_volta_de(ids, no_lado, MEIA_PESSOA)
	var altura := minf(maxf((r.ate.x - r.de.x) / _forma(), float(p.altura) * (ABRE_PESSOAS if p.has("quem") else 0.85)), maxf(ALTO_MAXIMO, float(p.altura)))
	var centro := Vector2((r.de.x + r.ate.x) * 0.5, maxf((r.de.y + r.ate.y) * 0.5 - CABECA_ACIMA * altura, r.pes + (0.5 - CHAO_POR_BAIXO) * altura))
	var ha := _ha_cenario(no_lado)
	var folga := maxf(ha.size.x - altura * _forma(), 0.0) * 0.5
	centro.x = clampf(centro.x, ha.get_center().x - folga, ha.get_center().x + folga)
	return [centro, altura + r.fundo * 2.0 * tan(deg_to_rad(CamaraCena.ANGULO * 0.5)) / Recorte.ESCALA]


static func altura_vazia(p: Dictionary) -> float:
	return minf(float(p.altura) * ABRE_VAZIO, maxf(ALTO_MAXIMO, float(p.altura)))


## De quem o plano mostra deitado, os que cabem juntos ao alto: o maior grupo, com quem fala.
func _quem_cabe(p: Dictionary, no_lado: String) -> Array:
	var ids: Array = p.quem if p.has("quem") else [p.seguir] if p.has("seguir") else []
	var meia := float(p.altura) * 8.0 / 9.0
	if ids.is_empty():
		ids = actores.keys().filter(func(id: String) -> bool:
			return tem_marca(id, no_lado) and not id in p.get("sem", []) and absf(onde_esta(id, no_lado).x - float(p.centro[0])) < meia)
	ids = ids.filter(func(id: String) -> bool: return tem_marca(id, no_lado))
	ids.sort_custom(func(a: String, b: String) -> bool: return onde_esta(a, no_lado).x < onde_esta(b, no_lado).x)
	var melhor: Array = []
	var pontos := -INF
	for i in ids.size():
		for j in range(i, ids.size()):
			var grupo := ids.slice(i, j + 1)
			var r := _a_volta_de(grupo, no_lado, MEIA_PESSOA)
			if j > i and (r.ate.x - r.de.x) / _forma() > ALTO_MAXIMO:
				break
			var valor := grupo.size() - absf((r.de.x + r.ate.x) * 0.5 - float(p.centro[0])) / 2000.0
			if principal in grupo:
				valor += 1.5
			# Quem já lá estava pesa um pouco, para a câmara não andar de um lado para o outro.
			for id: String in grupo:
				valor += 0.2 if id in _grupo else 0.0
			if valor > pontos:
				pontos = valor
				melhor = grupo
	return melhor


## Num ecrã ao alto, um plano de toda a gente passa a ser de quem fala.
func _caber(d: Dictionary) -> Dictionary:
	if not _ao_alto() or not d.has("principal") or not (d.quem is String and d.quem == "todos"):
		return d
	return d.merged({"quem": [d.principal], "como": "meio"}, true)


## Quem tapa a cara desta pessoa. Num plano só dela, sai da frente.
func _a_frente_de(id: String, no_lado: String) -> Array:
	var em := onde_esta(id, no_lado)
	return actores.keys().filter(func(o: String) -> bool:
		if o == id or not tem_marca(o, no_lado):
			return false
		var onde := onde_esta(o, no_lado)
		return onde.z > em.z + 0.2 and absf(onde.x - em.x) < 190.0)


func lado_do_plano(plano: String) -> String:
	return camara.planos[plano].get("lado", _lado_geral)


## O lado em que se vêem estas pessoas. Fica no que está, se servir.
func lado_para(ids: Array) -> String:
	var lados := [lado]
	for p: Dictionary in camara.planos.values():
		if not p.get("lado", _lado_geral) in lados:
			lados.append(p.get("lado", _lado_geral))
	var melhor := lado
	var quantos := -1
	for l: String in lados:
		var n := 0
		for i in ids.size():
			if actores.has(ids[i]) and tem_marca(ids[i], l):
				n += 10 if i == 0 else 1
		if n > quantos:
			quantos = n
			melhor = l
	return melhor


func tem_marca(id: String, no_lado: String) -> bool:
	return _marcas.has(id) and _marcas[id].has(no_lado)


func _plano_largo(no_lado: String) -> String:
	var melhor := ""
	for nome: String in camara.planos:
		var p: Dictionary = camara.planos[nome]
		if p.get("lado", _lado_geral) == no_lado and not p.has("seguir") and not p.has("feito") and (melhor == "" or float(p.altura) > float(camara.planos[melhor].altura)):
			melhor = nome
	return melhor if melhor != "" else "geral"


## Tudo o que algum plano escrito deste lado chega a mostrar.
func _ha_cenario(no_lado: String) -> Rect2:
	var r := Rect2()
	for p: Dictionary in camara.planos.values():
		if p.get("lado", _lado_geral) != no_lado or p.has("feito"):
			continue
		var tamanho := Vector2(float(p.altura) * 16.0 / 9.0, float(p.altura))
		for x: float in p.get("limites", [p.centro[0]]):
			var q := Rect2(Vector2(x, p.centro[1]) - tamanho * 0.5, tamanho)
			r = r.merge(q) if r.has_area() else q
	return r


func _centro_em_pontos() -> Vector2:
	return _centro / Recorte.ESCALA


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
func onde_esta(id: String, no_lado := lado) -> Vector3:
	return _lugares.get(id, {}).get(no_lado, marca(id, no_lado))


## Leva um actor a pé até x (e y, z, se vierem). O ritmo é constante, como quem anda.
func andar(id: String, para: Array, segundos: float) -> void:
	if not tem_marca(id, lado):
		push_error("%s não pode andar: não está no lado \"%s\"" % [id, lado])
		return
	var de := onde_esta(id)
	var ate := sitio(para, de)
	_passeios[id] = {"lado": lado, "de": de, "ate": ate, "dura": maxf(segundos, 0.01), "tempo": 0.0}
	actores[id].a_andar = true


## Um ponto do cenário, dado em pontos, no espaço 3D.
func ponto(em: Array, z := 0.0) -> Vector3:
	return to_global(_no_ecra(Recorte.v2(em) * Recorte.ESCALA, z))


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
		var lugares: Dictionary = _lugares.get_or_add(id, {})
		lugares[no_lado] = sitio(em, marca(id, no_lado))
	_assentar(id)


## O sítio de um actor antes de alguém o mudar.
func marca(id: String, no_lado: String) -> Vector3:
	var m: Dictionary = _marcas[id][no_lado]
	return Vector3(m.em[0], m.em[1], float(m.get("z", 0)))


## [x], [x, y] ou [x, y, z]. O que faltar é como em "base".
static func sitio(em: Array, base: Vector3) -> Vector3:
	return Vector3(em[0], em[1] if em.size() > 1 else base.y, em[2] if em.size() > 2 else base.z)


## Onde se vê no ecrã um sítio do cenário.
func para_o_ecra(onde: Vector3) -> Vector2:
	return camara.unproject_position(ponto([onde.x, onde.y], onde.z))


## O contrário: que ponto do cenário, à profundidade z, está neste ponto do ecrã.
func do_ecra(no_ecra: Vector2, z: float) -> Vector2:
	var onde: Variant = Plane(Vector3.BACK, z).intersects_ray(to_local(camara.project_ray_origin(no_ecra)), camara.project_ray_normal(no_ecra))
	if onde == null:
		return _centro_em_pontos()
	return (_centro + (Vector2(onde.x, onde.y) - _centro) / _compensar(z)) / Recorte.ESCALA


## Levanta ou senta. Sem nomes, são todos os figurantes, cada um com o seu atraso.
func levantar(sim: bool, ids: Array = []) -> void:
	for id: String in (_senta if ids.is_empty() else ids):
		if ids.is_empty() and _senta[id] != true:
			continue
		_de_pe_alvo[id] = 1.0 if sim else 0.0
		_de_pe_espera[id] = _acaso.randi_range(0, 7) if ids.is_empty() else 0


## Move um grupo de peças: {"grupo", "de": [x, y], "para": [x, y], "dura", "cai": true, "rodar": graus}.
## "espera" são os segundos antes de começar, para várias peças não caírem todas ao mesmo tempo.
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
		"tempo": -float(m.get("espera", 0))})


## A hora do dia: {"cor", "forca", "ambiente", "ambiente_forca"}. O que faltar fica como na cena.
func _iluminar(d: Dictionary) -> void:
	var sol: DirectionalLight3D = get_node_or_null("Luz")
	if sol:
		sol.light_color = Color.html(str(d.get("cor", sol.light_color.to_html(false))))
		sol.light_energy = float(d.get("forca", sol.light_energy))
	var ar: WorldEnvironment = get_node_or_null("Ambiente")
	if ar:
		# Cópia, que todos os cenários partilham o mesmo ambiente.
		ar.environment = ar.environment.duplicate()
		ar.environment.ambient_light_color = Color.html(str(d.get("ambiente", ar.environment.ambient_light_color.to_html(false))))
		ar.environment.ambient_light_energy = float(d.get("ambiente_forca", ar.environment.ambient_light_energy))


## Tempo que faz: "chuva" e "neve", de 0 a 1.
func efeito(nome: String, forca: float, segundos := 1.5) -> void:
	if nome == "neve":
		if _neve == null:
			_neve = Neve.new()
			add_child(_neve)
			# Quando a cena começa já está a nevar.
			segundos = 0.01
		create_tween().tween_property(_neve, "forca", forca, segundos)
		return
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
		var t := clampf(m.tempo / m.dura, 0.0, 1.0)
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
	if _ao_alto() and camara.planos.has(camara.plano):
		var q := _enquadrar_ao_alto(camara.planos[camara.plano])
		camara.acompanhar(q[0], q[1], ja, delta)
		return
	var quem := str(camara.planos.get(camara.plano, {}).get("seguir", ""))
	if quem == "" or not actores.has(quem) or not _marcas[quem].has(lado):
		return
	var x := onde_esta(quem).x
	if _passeios.has(quem):
		# Deixa espaço à frente de quem anda.
		x += signf(_passeios[quem].ate.x - _passeios[quem].de.x) * 55.0
	camara.seguir(x, onde_esta(quem).y - float(_marcas[quem][lado].em[1]), ja, delta)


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


## Um texto com "cabe": true cabe sempre no plano geral, em qualquer ecrã: parte-se em linhas e, se
## for preciso, a letra diminui. Os que estiverem por baixo dele, no mesmo grupo, descem.
func _caber_textos(pecas: Array, geral: Dictionary) -> Array:
	var textos := pecas.filter(func(p: Dictionary) -> bool: return p.get("cabe", false))
	if textos.is_empty():
		return pecas
	var largura := (altura_vazia(geral) if _ao_alto() else float(geral.altura)) * _forma() * 0.76
	textos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.em[1] > b.em[1])
	var saida := pecas.filter(func(p: Dictionary) -> bool: return not p.get("cabe", false))
	var desce := 0.0
	for p: Dictionary in textos:
		var antes := float(p.get("tamanho", 26))
		var c := Recorte.caber(str(p.texto), Recorte.TIPO, antes, largura, 3 if _ao_alto() else 2, 1.5 if _ao_alto() else 1.0)
		# A primeira linha fica encostada ao cimo da que lá estava.
		var y: float = p.em[1] - desce + (antes - c.tamanho) * 0.5
		for linha: String in c.linhas:
			saida.append(p.merged({"texto": linha, "em": [p.em[0], y], "tamanho": c.tamanho}, true))
			y -= c.tamanho * 1.15
		desce += c.linhas.size() * c.tamanho * 1.15 - antes * 1.15 + (c.tamanho * 0.25 if c.linhas.size() > 1 else 0.0)
	if desce > 0.0:
		# O que cresceu para baixo reparte-se para cima, sem chegar ao cimo do ecrã.
		var letra := float(textos[0].get("tamanho", 26))
		var livre: float = geral.centro[1] + (altura_vazia(geral) if _ao_alto() else float(geral.altura)) * 0.36 - textos[0].em[1] - letra * 0.5
		var sobe := clampf(livre, 0.0, desce * 0.7)
		for i in range(pecas.size() - textos.size(), saida.size()):
			saida[i].em = [saida[i].em[0], saida[i].em[1] + sobe]
	return saida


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
